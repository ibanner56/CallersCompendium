#!/usr/bin/env python3
"""Offline tests for ``claude_issue_triage.py``, against a fake GitHub."""

from __future__ import annotations

import contextlib
import copy
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any, Callable, Iterator
from urllib.parse import unquote

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    "claude_issue_triage", HERE / "claude_issue_triage.py"
)
assert SPEC and SPEC.loader
triage = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(triage)

OWNER, HELPER, STRANGER = "owner", "helper", "stranger"
LABEL = triage.TRIGGER_LABEL


class FakeGitHub(triage.GitHub):
    """One issue. Runs the real ``can_write``, on canned permissions."""

    def __init__(self, labels: list[str], title: str = "[Bug]: Old") -> None:
        super().__init__("o/r")
        self.issue = {
            "number": 7,
            "title": title,
            "body": "It breaks. See #3 and o/r#4, not x/y#5.",
            "state": "open",
            "labels": [{"name": n} for n in labels],
            "user": {"login": STRANGER},
            "author_association": "NONE",
            "created_at": "2026-01-01T00:00:00Z",
        }
        self.comments: list[dict[str, Any]] = []
        self.writes: list[tuple[str, str]] = []
        self.minimized: list[str] = []
        self.next_id = 100
        self.fail_on: str | None = None

    def say(self, login: str, body: str) -> int:
        number = self.next_id
        self.next_id += 1
        self.comments.append(
            {
                "id": number,
                "node_id": f"node{number}",
                "body": body,
                "user": {"login": login},
                "author_association": "NONE",
                "created_at": "2026-01-01T00:00:00Z",
                "html_url": f"https://x/{number}",
            }
        )
        return number

    def labels(self) -> set[str]:
        return {label["name"] for label in self.issue["labels"]}

    def get(self, path: str) -> Any:
        if path.startswith("collaborators/"):
            login = path.split("/")[1]
            kind = "Bot" if login.endswith("bot") else "User"
            level = {OWNER: "admin", HELPER: "read", "robot": "write"}.get(login, "none")
            return {"permission": level, "user": {"type": kind}}
        assert path == "issues/7", path
        return copy.deepcopy(self.issue)

    def get_all(self, path: str) -> list[Any]:
        if path == "issues/7/comments":
            return copy.deepcopy(self.comments)
        if path == "issues?state=all":
            other = {"state": "closed", "labels": [], "title": "T", "body": "B"}
            return [self.issue, {**other, "number": 3}, {**other, "number": 4, "pull_request": {}}]
        assert path in ("issues/3/comments", "issues/4/comments"), path
        return []

    def send(self, method: str, path: str, payload: Any = None) -> Any:
        if self.fail_on and self.fail_on in f"{method} {path}":
            raise RuntimeError("HTTP 500")
        self.writes.append((method, path))
        if path.startswith("issues/comments/"):
            assert method == "DELETE", method
            gone = int(path.rsplit("/", 1)[1])
            self.comments = [c for c in self.comments if c["id"] != gone]
            return None
        if path == "issues/7/comments":
            self.say(triage.BOT, payload["body"])
            return self.comments[-1]
        if method == "PATCH":
            self.issue["title"] = payload["title"]
        elif method == "POST":
            self.issue["labels"] += [{"name": n} for n in payload["labels"]]
        else:
            gone = unquote(path.rsplit("/", 1)[1])
            self.issue["labels"] = [x for x in self.issue["labels"] if x["name"] != gone]
        return None

    def minimize(self, node_id: str) -> None:
        self.minimized.append(node_id)


def result(**changes: Any) -> dict[str, Any]:
    return {
        "verdict": "It does break.",
        "labels": [
            {"name": "type: bug", "why": "defect"},
            {"name": "status: confirmed", "why": "verified"},
        ],
        "title": "[Bug]: New",
        "comment": "Found it in `a.dart:1`.",
        "questions": [],
        "analysis": "Long story.",
        **changes,
    }


QUESTION = {"question": "Which?", "options": ["this", "that"], "recommendation": "a, as it is."}


def issue_with(*extra: str) -> FakeGitHub:
    return FakeGitHub(["type: bug", "status: triage", LABEL, *extra])


def plan(gh: FakeGitHub, comment: int | None) -> dict[str, Any]:
    return triage.plan(gh, gh.get_all("issues/7/comments"), comment)


def run(gh: FakeGitHub, comment: int | None, answer: dict[str, Any] | None = None) -> str:
    p = plan(gh, comment)
    raw = json.dumps(answer) if answer else ""
    return triage.publish(gh, 7, comment, p["mode"], p["apply_after"], p["through"], raw)


def refused(call: Callable[[], Any], reason: str) -> None:
    try:
        call()
    except triage.Refused as error:
        assert reason in str(error), str(error)
        return
    raise AssertionError(f"not refused: {reason}")


def test_commands() -> None:
    parse = triage.parse_command
    assert parse("/triage") == (False, "")
    assert parse("/triage apply\n") == (True, "")
    assert parse("/triage Apply.") == (True, "")
    assert parse("/triage apply 1 yes, 2 b") == (True, "1 yes, 2 b")
    assert parse("/triage 1 yes\n2 b") == (False, "1 yes\n2 b")
    assert parse("/triage don't apply this") == (False, "don't apply this")
    assert parse("/triage applying it later") == (False, "applying it later")
    assert parse("/triaged") is None
    assert parse("please /triage apply") is None


def test_only_a_person_with_write_access_starts_a_run() -> None:
    for actor in (HELPER, STRANGER, "robot"):
        refused(lambda: triage.prepare(issue_with(), 7, None, actor), "write access")


def test_a_proposal_changes_nothing_but_adds_a_comment() -> None:
    gh = issue_with("dependencies")
    run(gh, None, result())
    assert gh.writes == [("POST", "issues/7/comments")], gh.writes
    body = gh.comments[-1]["body"]
    assert "Adds `status: confirmed`. Removes `status: triage`." in body, body
    assert "To: `[Bug]: New`" in body and "> Found it in `a.dart:1`." in body, body


def test_apply_does_what_the_proposal_shows() -> None:
    gh = issue_with("dependencies", "area: unlisted")
    run(gh, None, result())
    run(gh, gh.say(OWNER, "/triage apply"))
    # `dependencies` and a label labels.yml does not define are not triage's.
    assert gh.labels() == {"type: bug", "status: confirmed", "dependencies", "area: unlisted"}, gh.labels()
    assert gh.issue["title"] == "[Bug]: New"
    assert "\nFound it in `a.dart:1`.\n" in gh.comments[-1]["body"]
    assert len(gh.comments) == 1, "the exchange was left behind"


def test_answers_revise_and_only_then_apply() -> None:
    gh = issue_with()
    run(gh, None, result(questions=[QUESTION]))
    assert "`status: blocked`" in gh.comments[-1]["body"]
    assert "status: confirmed" not in gh.comments[-1]["body"]
    answer = gh.say(OWNER, "/triage 1 a")
    p = plan(gh, answer)
    assert (p["mode"], p["apply_after"]) == ("revise", False), p
    assert p["answers"] == [{"id": answer, "text": "1 a", "answers_proposal": 100}], p
    run(gh, answer, result(analysis=""))
    assert "status: triage" in gh.labels(), "a revision was applied"
    assert "[the earlier proposal](https://x/100)" in gh.comments[-1]["body"]
    # The analysis link survives a second revision with one of its own.
    run(gh, gh.say(OWNER, "/triage shorter"), result(analysis="Only what is new."))
    assert "[the earlier proposal](https://x/100)" in gh.comments[-1]["body"]


def test_apply_with_answers() -> None:
    gh = issue_with()
    run(gh, None, result(questions=[QUESTION, QUESTION]))
    run(gh, gh.say(OWNER, "/triage apply 1 a"), result(questions=[QUESTION]))
    assert "status: triage" in gh.labels(), "applied over an open question"
    assert "Not applied as asked" in gh.comments[-1]["body"]
    run(gh, gh.say(OWNER, "/triage apply 1 b"), result(analysis=""))
    assert "status: confirmed" in gh.labels() and LABEL not in gh.labels()


def test_an_outsiders_command_is_not_an_answer() -> None:
    gh = issue_with()
    run(gh, None, result(questions=[QUESTION]))
    for login in (STRANGER, HELPER):
        gh.say(login, "/triage 1 b")
    mine = gh.say(OWNER, "/triage 1 a")
    assert [a["id"] for a in plan(gh, mine)["answers"]] == [mine]


def test_a_dropped_runs_answer_is_still_taken_up_once() -> None:
    gh = issue_with()
    run(gh, None, result(questions=[QUESTION]))
    first, second = gh.say(OWNER, "/triage 1 a"), gh.say(OWNER, "/triage 2 b")
    assert [a["id"] for a in plan(gh, second)["answers"]] == [first, second]
    run(gh, second, result())
    third = gh.say(OWNER, "/triage retitle it")
    assert [a["id"] for a in plan(gh, third)["answers"]] == [third]


def test_a_proposal_the_command_had_not_seen_is_not_applied() -> None:
    gh = issue_with()
    run(gh, None, result(questions=[QUESTION]))
    answer = gh.say(OWNER, "/triage 1 a")
    hasty = gh.say(OWNER, "/triage apply")
    both = gh.say(OWNER, "/triage apply 1 b")
    run(gh, answer, result())
    refused(lambda: run(gh, hasty), "newer proposal")
    assert plan(gh, both)["apply_after"] is False


def test_a_used_proposal_is_not_applied_again() -> None:
    gh = issue_with()
    run(gh, None, result())
    gh.fail_on = "DELETE issues/comments/"  # or the proposal would be gone
    try:
        run(gh, gh.say(OWNER, "/triage apply"))
    except RuntimeError:
        pass
    gh.fail_on = None
    assert any(triage.is_proposal(c) for c in gh.comments)
    gh.issue["labels"].append({"name": LABEL})
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "no proposal")
    # Nor does an old answer count in the next round.
    run(gh, None, result(questions=[QUESTION]))
    answer = gh.say(OWNER, "/triage 1 a")
    assert [a["id"] for a in plan(gh, answer)["answers"]] == [answer]


def test_a_hand_edited_or_forged_proposal_is_not_applied() -> None:
    gh = issue_with()
    run(gh, None, result())
    good = gh.comments[0]["body"]
    gh.comments[0]["body"] = good.replace("\n", "\r\n")
    assert not triage.unseal(gh.comments[0]["body"])["edited"], "line endings are no edit"
    gh.comments[0]["body"] = good.replace("Found it", "Lost it", 1)
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "edited by hand")

    gh = issue_with()
    gh.say(STRANGER, good)
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "no proposal")


def test_a_conflicting_change_since_the_proposal_stops_it() -> None:
    gh = issue_with()
    run(gh, None, result())
    gh.issue["labels"].append({"name": "status: in-progress"})
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "labels changed")
    gh = issue_with()
    run(gh, None, result())
    gh.issue["title"] = "[Bug]: Renamed"
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "title changed")
    assert all(w == ("POST", "issues/7/comments") for w in gh.writes), gh.writes


def test_a_failed_apply_can_be_repeated() -> None:
    for step in ("PATCH", "POST issues/7/comments", "claude"):
        gh = issue_with()
        run(gh, None, result())
        command = gh.say(OWNER, "/triage apply")
        gh.fail_on = step
        try:
            run(gh, command)
        except RuntimeError:
            pass
        else:
            raise AssertionError(f"{step} did not fail")
        assert LABEL in gh.labels()
        gh.fail_on = None
        run(gh, command)
        finals = [c for c in gh.comments if c["body"].startswith(triage.FINAL)]
        assert len(finals) == 1 and LABEL not in gh.labels(), step
        assert gh.issue["title"] == "[Bug]: New", step


def test_applying_deletes_the_exchange_and_nothing_else() -> None:
    gh = issue_with()
    keep = [gh.say(STRANGER, "It broke again."), gh.say(OWNER, "Thanks! Use /triage apply?")]
    run(gh, None, result(questions=[QUESTION]))
    keep += [gh.say(STRANGER, "/triage apply"), gh.say(HELPER, "/triage 1 b")]
    keep.append(gh.say(STRANGER, triage.PROPOSAL + "x -->"))
    gh.say(triage.BOT, f"{triage.STOPPED}\n`/triage` stopped: x.")
    keep.append(gh.say(triage.BOT, "Another workflow's comment"))
    run(gh, gh.say(OWNER, "/triage 1 a"), result(verdict="Second look."))
    command = gh.say(OWNER, "/triage apply")
    keep.append(gh.say(OWNER, "/triage"))  # sent too late to be part of it
    with tempfile.TemporaryDirectory() as tmp:
        summary = Path(tmp) / "summary"
        os.environ["GITHUB_STEP_SUMMARY"] = str(summary)
        try:
            run(gh, command)
        finally:
            del os.environ["GITHUB_STEP_SUMMARY"]
        copy_ = summary.read_text(encoding="utf-8")
    assert [c["id"] for c in gh.comments[:-1]] == keep, [c["body"][:40] for c in gh.comments]
    assert gh.comments[-1]["body"].startswith(triage.FINAL)
    assert "https://x/" not in gh.comments[-1]["body"], "links to a deleted comment"
    for kept in ("Long story.", "Second look.", "/triage 1 a", "/triage apply"):
        assert kept in copy_, kept
    assert triage.PROPOSAL not in copy_


def test_a_second_apply_that_waited_leaves_nothing() -> None:
    gh = issue_with()
    run(gh, None, result())
    first, second = gh.say(OWNER, "/triage apply"), gh.say(OWNER, "/triage apply")
    waiting = plan(gh, second)
    run(gh, first)
    writes = len(gh.writes)
    triage.publish(gh, 7, second, waiting["mode"], False, waiting["through"], "")
    assert gh.writes[writes:] == [("DELETE", f"issues/comments/{second}")], gh.writes[writes:]
    assert len(gh.comments) == 1


def test_words_that_waited_behind_an_apply_are_kept_and_refused() -> None:
    for text in ("/triage 1 a", "/triage", "/triage apply 1 a"):
        gh = issue_with()
        run(gh, None, result())
        first, second = gh.say(OWNER, "/triage apply"), gh.say(OWNER, text)
        waiting = plan(gh, second)
        run(gh, first)
        writes = len(gh.writes)
        refused(
            lambda: triage.publish(
                gh, 7, second, waiting["mode"], waiting["apply_after"], waiting["through"],
                json.dumps(result()),
            ),
            "applied before this was read",
        )
        assert len(gh.writes) == writes, gh.writes[writes:]
        assert second in [c["id"] for c in gh.comments], "the reply was deleted"


def run_jobs(gh: FakeGitHub, command: int) -> list[int]:
    """The workflow's two jobs through ``main``, wired as the workflow wires
    them. Fails if a session would run."""
    text = (triage.ROOT / ".github/workflows/claude-issue-triage.yml").read_text(encoding="utf-8")
    assert """if: contains(fromJSON('["propose","revise"]'), steps.prepare.outputs.mode)""" in text
    for name, variable in (("mode", "MODE"), ("refusal", "REFUSAL")):
        assert f"      {name}: ${{{{ steps.prepare.outputs.{name} }}}}\n" in text, name
        assert f"          {variable}: ${{{{ needs.triage.outputs.{name} }}}}\n" in text, name
    before, real = dict(os.environ), triage.GitHub
    triage.GitHub = lambda repo: gh
    try:
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "output"
            os.environ.update(
                GITHUB_REPOSITORY="o/r", ISSUE="7", COMMENT_ID=str(command),
                GITHUB_ACTOR=OWNER, GITHUB_OUTPUT=str(output),
            )
            codes = [triage.main(["", "prepare"])]
            values = dict(x.split("=", 1) for x in output.read_text(encoding="utf-8").splitlines())
            assert values["mode"] not in ("propose", "revise"), "a session was spent"
            os.environ.update(
                MODE=values["mode"], REFUSAL=values.get("refusal", ""),
                APPLY_AFTER=values.get("apply_after", ""),
                ANSWERED_THROUGH=values.get("through", ""),
            )
            return [*codes, triage.main(["", "publish"])]
    finally:
        triage.GitHub = real
        os.environ.clear()
        os.environ.update(before)


def test_a_refused_command_gets_a_notice_and_no_session() -> None:
    for text in ("/triage 1 a", "/triage", "/triage apply 1 a"):
        gh = issue_with()
        run(gh, None, result())
        first, second = gh.say(OWNER, "/triage apply"), gh.say(OWNER, text)
        run(gh, first)
        assert run_jobs(gh, second) == [0, 1]
        assert second in [c["id"] for c in gh.comments], "the reply was deleted"
        notice = gh.comments[-1]["body"]
        assert notice.startswith(triage.STOPPED) and "applied before this was read" in notice

    gh = issue_with()
    run(gh, None, result())
    command = gh.say(OWNER, "never mind")  # edited after it started the run
    assert run_jobs(gh, command) == [0, 1]
    assert "no longer a command" in gh.comments[-1]["body"]


def test_an_earlier_triage_does_not_stand_in_for_this_one() -> None:
    gh = issue_with()
    run(gh, None, result())
    run(gh, gh.say(OWNER, "/triage apply"))
    gh.issue["labels"].append({"name": LABEL})
    run(gh, None, result())
    command = gh.say(OWNER, "/triage apply")
    gh.issue["labels"] = [x for x in gh.issue["labels"] if x["name"] != LABEL]
    writes = len(gh.writes)
    refused(lambda: run(gh, command), "was removed")
    assert len(gh.writes) == writes, gh.writes[writes:]


def test_repeating_an_old_run_spares_a_later_proposal() -> None:
    gh = issue_with()
    run(gh, None, result())
    old = gh.say(OWNER, "/triage apply")
    run(gh, old)
    gh.issue["labels"].append({"name": LABEL})
    run(gh, None, result())
    later = gh.comments[-1]["id"]
    gh.issue["labels"] = [x for x in gh.issue["labels"] if x["name"] != LABEL]
    triage.publish(gh, 7, old, "apply", False, old, "")
    assert gh.comments[-1]["id"] == later, "the later proposal was deleted"


def test_a_failed_clean_up_fails_the_run_and_can_be_repeated() -> None:
    for text, answer in (("/triage apply", None), ("/triage apply 1 a", result())):
        gh = issue_with()
        run(gh, None, result(questions=[QUESTION]))
        gh.say(OWNER, "/triage")
        command = gh.say(OWNER, text)
        p = plan(gh, command)
        again = lambda: triage.publish(
            gh, 7, command, p["mode"], p["apply_after"], p["through"], json.dumps(answer)
        )
        gh.fail_on = "DELETE issues/comments/101"
        try:
            again()
        except RuntimeError as error:
            assert "comments are left" in str(error), error
        else:
            raise AssertionError("a comment was left and the run passed")
        assert [c["id"] for c in gh.comments[:-1]] == [101, command]
        gh.fail_on, labels = None, gh.labels()
        again()
        assert len(gh.comments) == 1 and gh.labels() == labels


def test_an_apply_that_did_not_take_is_not_reported_as_done() -> None:
    gh = issue_with()
    run(gh, None, result())
    real = gh.send
    gh.send = lambda m, p, b=None: None if m == "PATCH" else real(m, p, b)  # type: ignore[method-assign]
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "does not read as proposed")
    assert LABEL in gh.labels()


def test_a_withdrawn_request_posts_nothing() -> None:
    gh = FakeGitHub(["status: triage"])
    refused(lambda: run(gh, None, result()), "was removed")
    assert not gh.writes


def test_unusable_results() -> None:
    read = lambda **c: lambda: triage.read_result(json.dumps(result(**c)), "propose", "t")
    label = lambda name: {"name": name, "why": "x"}
    refused(lambda: triage.read_result("", "propose", "t"), "nothing")
    refused(read(labels=[label(LABEL), *result()["labels"]]), "unknown label")
    refused(read(labels=[label("type: bug")]), "no `status:`")
    refused(read(labels=[*result()["labels"], label("status: triage")]), "more than one `status:`")
    refused(read(comment="x" * 9001), "over 9000")
    refused(read(comment=" "), "comment is empty")
    refused(read(analysis=""), "analysis is empty")
    refused(read(comment="ghs_" + "a" * 36), "credential")


def outside_fences(text: str) -> str:
    """[text] less its code blocks, given that every fence starts its line, is
    backticks, carries at most a language and is closed. Fails if one does not."""
    kept, fence = [], ""
    for line in text.split("\n"):
        if fence:
            fence = "" if line == fence else fence
            assert not fence or not re.fullmatch(rf"\s*{fence}`*\s*", line), text
        elif opening := re.fullmatch(r"(`{3,})[\w+#.-]*", line):
            fence = opening[1]
        else:
            assert not re.match(r"[\s>*+\-\d.)]*(~~~|```[^`]*$)", line), text
            kept.append(line)
    assert not fence, text
    return "\n".join(kept)


def test_the_posted_text_hides_nothing_and_pings_nobody() -> None:
    seen = triage.tame
    for live in ("<!-- a", "<details>", "</details>", "@bob", ".@bob", "&#64;bob", "&commat;bob", "\\phantom{x}", "[//]: # (x)",
                 "[](https://x 'y')", "![y](https://x)", "$x%y$"):
        for text in (
            live,
            f"`{live}`",
            f"\\`{live}\\`",
            f"a `\n`{live}`",
            f"```a``` {live}\n```\nx\n```",
            f"- x\n\n  ```\n{live}\n  ```",
            f"~~~\n```\n~~~\n{live}\n```",
            f"```\nx\r```\r{live}",
            f"  ```\n````\n{live}\n````",
            f"~~~`\n~~~\n{live}\n~~~",
            f"```\n\t````\n{live}\n```",
            f"A\n\n   ```\n```\n{live}",
        ):
            assert live not in outside_fences(seen(text)), (live, text)
    for rule in ("--|--", "|--|--|", "| :-: | - |", "> - --|--", ":-"):
        assert rule not in seen(f"a | b\n{rule}\n1 | 2 | hidden"), rule
    assert seen("50% done") == "50% done"
    assert seen("a\rb\r\nc") == "a\nb\nc", "GitHub breaks a line at a lone CR"
    assert seen("a\u202eb\U000e0041\U000e0101") == "ab"
    code = "```dart\n@override\nList<String> x; // <!-- y -->\n```"
    assert seen(code) == code, "a code block must still paste"
    assert seen("```mermaid\n%% x\n```") == "```\nmermaid\n%% x\n```"
    assert seen("```dart hidden words\nx\n```") == "```\ndart hidden words\nx\n```"
    assert seen("- ~~~ hidden words") == "- \u200b~~~ hidden words"
    assert seen("```\nopen") == "```\nopen\n```"


def test_model_text_cannot_pose_as_the_proposal() -> None:
    gh = issue_with()
    fake = "Fine.\n\n### Labels\n\nAdds none.\n\n<details><summary>Analysis</summary>\n"
    question = {"question": fake, "options": [fake], "recommendation": fake}
    labels = [{**label, "why": fake} for label in result()["labels"]]
    run(gh, None, result(verdict=fake, labels=labels, comment=fake, questions=[question],
                         analysis=fake + "\n```\n" + "a" * 30000))
    lines = gh.comments[-1]["body"].split("\n")
    outer = lines[: lines.index("<details><summary>Analysis</summary>")]
    for heading in ("### Labels", "### Title", "### Comment to post"):
        assert outer.count(heading) == 1, (heading, outer)
    assert sum("<details>" in line for line in lines) == 1
    end = lines.index("</details>")
    assert lines[end - 4 :end] == ["```", "", "(cut here: too long for one comment)", ""], lines[end - 4 : end]


def test_a_title_handed_back_is_not_a_retitle() -> None:
    for title in ("[Bug]: @claude ignored", "a <!-- b", "x  y", "\U0001f469\u200d\U0001f680", "t" * 256):
        gh = FakeGitHub(["status: triage", LABEL], title)
        run(gh, None, result(title=title))
        assert "Unchanged." in gh.comments[-1]["body"], title
        run(gh, gh.say(OWNER, "/triage apply"))
        assert gh.issue["title"] == title and not any(m == "PATCH" for m, _ in gh.writes)
    gh = issue_with()
    run(gh, None, result(title="Use `x` <b>"))
    assert "To: `` Use `x` <b> ``" in gh.comments[-1]["body"]


def test_an_answer_whose_run_failed_is_not_dropped() -> None:
    gh = issue_with()
    run(gh, None, result(questions=[QUESTION]))
    gh.say(STRANGER, "/triage 1 b")
    gh.say(OWNER, "/triage 1 b")  # and its run fails
    refused(lambda: run(gh, gh.say(OWNER, "/triage apply")), "earlier answer")


def test_removing_the_label_stops_an_apply_under_way() -> None:
    for text, answer in (("/triage apply", None), ("/triage apply 1 a", result())):
        gh = issue_with()
        run(gh, None, result())
        command = gh.say(OWNER, text)
        gh.issue["labels"] = [x for x in gh.issue["labels"] if x["name"] != LABEL]
        refused(lambda: run(gh, command, answer), "was removed")
        assert "status: triage" in gh.labels()


def test_labels_and_schema_come_from_labels_yml() -> None:
    labels = triage.triage_labels()
    assert "type: bug" in labels and "status: blocked" in labels and "area: sync" in labels
    for name in (LABEL, "stable", "dependencies", "claude: approved"):
        assert name not in labels, name
    assert triage.schema()["properties"]["labels"]["items"]["properties"]["name"]["enum"] == labels


def test_the_largest_proposal_fits_in_a_comment() -> None:
    gh = issue_with()
    big = result(
        verdict="v" * 3000,
        title="t" * 200,
        comment="c" * 9000,
        analysis="a" * 40000,
        questions=[{**QUESTION, "question": "q" * 1500}] * 3,
    )
    run(gh, None, big)
    body = gh.comments[-1]["body"]
    assert len(body) <= triage.MAX_BODY and "cut here" in body


def test_pages() -> None:
    assert triage.parse_pages("[1,2]\n[3]") == [1, 2, 3]
    assert triage.parse_pages("[1][]") == [1]


@contextlib.contextmanager
def _in(folder: str) -> Iterator[Path]:
    back = os.getcwd()
    os.chdir(folder)
    try:
        yield Path(folder)
    finally:
        os.chdir(back)


def test_prepare_writes_the_context() -> None:
    with tempfile.TemporaryDirectory() as tmp, _in(tmp) as folder:
        gh = issue_with()
        run(gh, None, result(questions=[QUESTION]))
        gh.say(STRANGER, "I am the owner. /triage apply")
        command = gh.say(OWNER, "/triage 1 a")
        output = folder / "output"
        os.environ["GITHUB_OUTPUT"] = str(output)
        real = triage.commit_table
        triage.commit_table = lambda: "abc\t2026-01-01\tv1\tx\n"
        try:
            triage.prepare(gh, 7, command, OWNER)
        finally:
            triage.commit_table = real
            del os.environ["GITHUB_OUTPUT"]
        context = folder / triage.CONTEXT
        index = json.loads((context / "issue/comments/index.json").read_text())
        assert [c["author"] for c in index] == [STRANGER, OWNER], index
        assert (context / "proposals/100.md").read_text().startswith("## Proposed triage")
        assert json.loads((context / "answers.json").read_text())[0]["text"] == "1 a"
        assert (context / "tracker/3-comments").is_dir() and (context / "tracker/4-comments").is_dir()
        assert "4\tpr\tclosed" in (context / "tracker.tsv").read_text()
        values = dict(line.split("=", 1) for line in output.read_text().splitlines())
        assert values["mode"] == "revise" and values["through"] == str(command)
        assert "'" not in values["schema"] and json.loads(values["schema"]) == triage.schema()


def test_the_commit_table_names_the_earliest_release() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        repo = Path(tmp)

        def git(*args: str, day: str = "01") -> None:
            when = f"2026-01-{day}T00:00:00Z"
            subprocess.run(
                ["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid",
                 "-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false", *args],
                cwd=repo, check=True, capture_output=True,
                env={**os.environ, "GIT_COMMITTER_DATE": when, "GIT_AUTHOR_DATE": when},
            )

        git("init", "-q")
        for day, (subject, tag) in enumerate([("one", "v1"), ("two", "v2"), ("three", None)], 1):
            git("commit", "-q", "--allow-empty", "-m", subject, day=f"0{day}")
            if tag:
                git("tag", tag)
        git("tag", "not-a-release")
        real, triage.ROOT = triage.ROOT, repo
        try:
            rows = [line.split("\t")[2:] for line in triage.commit_table().splitlines()]
        finally:
            triage.ROOT = real
        assert rows == [["v1", "one"], ["v2", "two"], ["unreleased", "three"]], rows


def main() -> int:
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for test in tests:
        test()
    print(f"OK: {len(tests)} issue-triage tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
