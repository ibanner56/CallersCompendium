#!/usr/bin/env python3
"""The parts of the label-requested issue triage that no model runs.

``.github/workflows/claude-issue-triage.yml`` runs this around a read-only
Claude session: ``prepare`` checks who asked and gathers what the session may
read, ``publish`` posts the session's proposal, or applies one the maintainer
approved. The session has no write access and runs no commands. It returns
JSON, and everything that reaches the issue goes through here.

What a maintainer types, as an issue comment, while ``review: claude`` is on:

    /triage                      a fresh proposal
    /triage 1 yes, 2 b           answer the questions (or correct the proposal);
                                 posts a revised proposal
    /triage apply                apply the latest proposal exactly as it reads
    /triage apply 1 yes, 2 b     revise, then apply without another look, unless
                                 a question is still open

Applying deletes the proposals and these replies, leaving the comment that was
approved. The run's summary keeps a copy.

Usage (both read GITHUB_REPOSITORY, GITHUB_ACTOR and the environment noted):
    claude_issue_triage.py prepare   ISSUE, COMMENT_ID (empty for the label)
    claude_issue_triage.py publish   the same, plus MODE, APPLY_AFTER,
                                     ANSWERED_THROUGH and RESULT (the JSON)

Exit codes: 0 = done, 1 = refused or failed. Needs only the standard library
and ``gh``.
"""

from __future__ import annotations

import base64
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Any
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[2]
CONTEXT = Path("triage-context")
TRIGGER_LABEL = "review: claude"
BOT = "github-actions[bot]"
PROPOSAL = "<!-- claude-triage-proposal "
FINAL = "<!-- claude-triage-final "
STOPPED = "<!-- claude-triage-stopped -->"

# Labels a triage may add or remove. Anything else on an issue (`review: *`,
# `dependencies`, a label this file does not know) is left as it is.
TRIAGE_GROUPS = ("type: ", "severity: ", "area: ", "status: ", "platform: ", "priority: ")
TRIAGE_MARKERS = ("beta", "good first issue", "help wanted")
SINGLE_GROUPS = ("severity: ", "status: ", "priority: ")

# GitHub caps a comment at 65536 characters, and a proposal holds the comment
# twice: once to read and once, base64-encoded, to apply.
LIMITS = {"title": 256, "verdict": 3000, "comment": 9000, "analysis": 22000}
MAX_BODY = 65000
MAX_REFERENCED = 20

_TOKEN = re.compile(r"sk-ant-[\w-]+|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_\w{20,}")


class Refused(Exception):
    """The request cannot be carried out; the message says why."""


# --- GitHub ------------------------------------------------------------------


class GitHub:
    def __init__(self, repo: str) -> None:
        self.repo = repo

    def _run(self, args: list[str], payload: Any = None) -> str:
        res = subprocess.run(
            ["gh", "api", *args],
            input=None if payload is None else json.dumps(payload),
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        if res.returncode != 0:
            raise RuntimeError(f"gh api {' '.join(args)[:200]}: {res.stderr.strip()}")
        return res.stdout

    def get(self, path: str) -> Any:
        return json.loads(self._run([f"repos/{self.repo}/{path}"]))

    def get_all(self, path: str) -> list[Any]:
        sep = "&" if "?" in path else "?"
        out = self._run(["--paginate", f"repos/{self.repo}/{path}{sep}per_page=100"])
        return parse_pages(out)

    def send(self, method: str, path: str, payload: Any = None) -> Any:
        args = ["--method", method, f"repos/{self.repo}/{path}"]
        if payload is not None:
            args += ["--input", "-"]
        out = self._run(args, payload)
        return json.loads(out) if out.strip() else None

    def minimize(self, node_id: str) -> None:
        self._run(
            [
                "graphql",
                "-f",
                "query=mutation($id: ID!) { minimizeComment(input: "
                "{subjectId: $id, classifier: OUTDATED}) { clientMutationId } }",
                "-f",
                f"id={node_id}",
            ]
        )

    def can_write(self, login: str) -> bool:
        """A person with write or admin access: who may start a PR review too."""
        data = self.get(f"collaborators/{quote(login, safe='')}/permission")
        return (
            data.get("permission") in ("write", "admin")
            and (data.get("user") or {}).get("type") == "User"
        )


def parse_pages(out: str) -> list[Any]:
    """The items of every JSON array in [out] (one per page)."""
    items: list[Any] = []
    decoder, pos, out = json.JSONDecoder(), 0, out.strip()
    while pos < len(out):
        page, pos = decoder.raw_decode(out, pos)
        items += page
        while pos < len(out) and out[pos].isspace():
            pos += 1
    return items


# --- the command and the proposal --------------------------------------------


def parse_command(body: str) -> tuple[bool, str] | None:
    """(apply, answers) for a ``/triage`` comment, or None if it is not one."""
    match = re.match(r"/triage(?=\s|$)(.*)", body.strip(), re.I | re.S)
    if not match:
        return None
    rest = match.group(1).strip()
    apply = re.match(r"apply(?![\w-])[.!,:;]*", rest, re.I)
    if apply:
        return True, rest[apply.end() :].strip()
    return False, rest


def _digest(text: str) -> str:
    lines = [line.rstrip() for line in text.replace("\r\n", "\n").strip().split("\n")]
    return hashlib.sha256("\n".join(lines).encode()).hexdigest()


def seal(payload: dict[str, Any], visible: str) -> str:
    """[visible] under a hidden line holding what applying it would do."""
    payload = {**payload, "sha256": _digest(visible)}
    packed = base64.b64encode(json.dumps(payload).encode()).decode()
    return f"{PROPOSAL}{packed} -->\n{visible}"


def is_proposal(comment: dict[str, Any]) -> bool:
    return comment["user"]["login"] == BOT and (comment["body"] or "").startswith(PROPOSAL)


def live_proposals(
    comments: list[dict[str, Any]], command_id: int | None
) -> list[dict[str, Any]]:
    """The proposals nothing has been applied since.

    What [command_id] itself applied does not count, so its run can be repeated
    after a failure.
    """
    own = f"{FINAL}{command_id} -->"
    applied = [
        c["id"]
        for c in comments
        if c["user"]["login"] == BOT
        and (c["body"] or "").startswith(FINAL)
        and not c["body"].startswith(own)
    ]
    return [c for c in comments if is_proposal(c) and c["id"] > max(applied, default=0)]


def unseal(body: str) -> dict[str, Any]:
    first, _, visible = body.replace("\r\n", "\n").partition("\n")
    payload = json.loads(base64.b64decode(first[len(PROPOSAL) :].removesuffix("-->").strip()))
    payload["edited"] = _digest(visible) != payload["sha256"]
    return payload


# --- labels ------------------------------------------------------------------


def triage_labels(text: str | None = None) -> list[str]:
    """The labels of ``.github/labels.yml`` that a triage may set."""
    if text is None:
        text = (ROOT / ".github/labels.yml").read_text(encoding="utf-8")
    names = re.findall(r'^- name: "([^"]+)"', text, re.M)
    return [n for n in names if n.startswith(TRIAGE_GROUPS) or n in TRIAGE_MARKERS]


def label_problems(labels: list[str], *, complete: bool = True) -> list[str]:
    problems = []
    for group in SINGLE_GROUPS:
        found = [name for name in labels if name.startswith(group)]
        if len(found) > 1:
            problems.append(f"more than one `{group.strip()}` label: {', '.join(found)}")
    if complete:
        for group in ("type: ", "status: "):
            if not any(name.startswith(group) for name in labels):
                problems.append(f"no `{group.strip()}` label")
    return problems


def schema() -> dict[str, Any]:
    """What the session must return. The CLI holds it to this, labels included."""
    text = {"type": "string"}

    def obj(**props: Any) -> dict[str, Any]:
        return {
            "type": "object",
            "properties": props,
            "required": list(props),
            "additionalProperties": False,
        }

    return obj(
        verdict=text,
        labels={
            "type": "array",
            "items": obj(name={"type": "string", "enum": triage_labels()}, why=text),
        },
        title=text,
        comment=text,
        questions={
            "type": "array",
            "items": obj(
                question=text,
                options={"type": "array", "items": text},
                recommendation=text,
            ),
        },
        analysis=text,
    )


# --- prepare -----------------------------------------------------------------


def names(issue: dict[str, Any]) -> list[str]:
    return [label["name"] for label in issue["labels"]]


def answers_between(
    gh: GitHub, comments: list[dict[str, Any]], after: int, upto: int
) -> list[dict[str, Any]]:
    """The ``/triage`` answers with an ID over [after], up to [upto], by people
    with write access."""
    writers: dict[str, bool] = {}
    found = []
    for item in comments:
        parsed = parse_command(item["body"] or "")
        if not (after < item["id"] <= upto) or not parsed or not parsed[1]:
            continue
        login = item["user"]["login"]
        if login not in writers:
            writers[login] = gh.can_write(login)
        if writers[login]:
            before = [p["id"] for p in comments if is_proposal(p) and p["id"] < item["id"]]
            found.append(
                {
                    "id": item["id"],
                    "text": parsed[1],
                    "answers_proposal": before[-1] if before else None,
                }
            )
    return found


def applied_since(
    issue: dict[str, Any], comments: list[dict[str, Any]], comment_id: int
) -> dict[str, Any] | None:
    """The comment of a triage applied after the command [comment_id] was sent,
    if all that is left of that command is to delete it: its own run applied the
    triage and then failed to clean up, or it is a bare ``/triage apply`` that
    waited for the run that did.

    Any other command that waited said something nobody has read, so it is
    refused, which leaves it on the issue with a notice.
    """
    done = [
        c
        for c in comments
        if c["id"] > comment_id
        and c["user"]["login"] == BOT
        and (c["body"] or "").startswith(FINAL)
    ]
    if not done or TRIGGER_LABEL in names(issue):
        return None
    if own := [c for c in done if c["body"].startswith(f"{FINAL}{comment_id} -->")]:
        return own[0]
    command = next((c for c in comments if c["id"] == comment_id), None)
    if command and parse_command(command["body"] or "") == (True, ""):
        return done[0]
    raise Refused(
        "a triage was applied before this was read, so it changed nothing; to use it, "
        f"add `{TRIGGER_LABEL}` again and repeat it once there is a new proposal"
    )


def plan(
    gh: GitHub, comments: list[dict[str, Any]], comment_id: int | None
) -> dict[str, Any]:
    """What this run does, and the maintainer's words it does it with."""
    proposals = live_proposals(comments, comment_id)
    latest = proposals[-1] if proposals else None
    if comment_id is None:
        through = max((c["id"] for c in comments), default=0)
        return {"mode": "propose", "apply_after": False, "answers": [], "through": through}
    trigger = comment_id

    comment = next((c for c in comments if c["id"] == comment_id), None)
    command = parse_command(comment["body"] or "") if comment else None
    if command is None:
        raise Refused("the comment that started this run is gone, or no longer a command")
    apply, answers = command
    if not answers:
        return {
            "mode": "apply" if apply else "propose",
            "apply_after": False,
            "answers": [],
            "through": trigger,
        }

    # Every command not yet taken up, not only the one that started this run:
    # GitHub keeps one waiting run per issue, so a newer command drops an older
    # one's run.
    seen = unseal(latest["body"])["through"] if latest else trigger - 1
    return {
        "mode": "revise" if latest else "propose",
        # Never apply over a proposal the command's author had not seen.
        "apply_after": apply and latest is not None and latest["id"] < trigger,
        "answers": answers_between(gh, comments, seen, trigger),
        "through": trigger,
    }


def referenced(text: str, repo: str) -> list[int]:
    pattern = rf"(?:{re.escape(repo)}(?:/(?:issues|pull)/|#)|(?<![\w/&])#)(\d+)\b"
    return sorted({int(n) for n in re.findall(pattern, text, re.I)})


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _write_comments(folder: Path, comments: list[dict[str, Any]]) -> None:
    # One file per comment, with authors in an index: in one file, a comment
    # could contain text shaped like the maintainer's.
    index = []
    for c in comments:
        _write(folder / f"{c['id']}.md", c["body"] or "")
        index.append(
            {
                "file": f"{c['id']}.md",
                "author": c["user"]["login"],
                "association": c["author_association"],
                "created_at": c["created_at"],
            }
        )
    _write(folder / "index.json", json.dumps(index, indent=1))


def commit_table() -> str:
    """``sha date release subject`` for every commit, newest release last.

    ``release`` is the earliest version tag holding the commit, or
    ``unreleased``. A cherry-pick to a release line is a row of its own.
    """

    def git(*args: str) -> str:
        return subprocess.run(
            ["git", *args], cwd=ROOT, check=True, capture_output=True, text=True, encoding="utf-8"
        ).stdout

    tags = git("tag", "--list", "v*", "--sort=creatordate").split()
    if not tags or git("rev-parse", "--is-shallow-repository").strip() == "true":
        raise Refused("the checkout has no version tags or no full history")
    rows, earlier = [], []
    for ref, release in [*((tag, tag) for tag in tags), ("HEAD", "unreleased")]:
        out = git("log", "--format=%h%x09%cs%x09" + release + "%x09%s", ref, "--not", *earlier, "--")
        rows.append(out)
        earlier.append(ref)
    return "".join(rows)


def gather(gh: GitHub, issue: dict[str, Any], comments: list[dict[str, Any]], run: dict[str, Any]) -> None:
    out = CONTEXT
    number = issue["number"]
    others = [c for c in comments if not is_proposal(c)]
    _write(out / "issue/body.md", issue["body"] or "")
    meta = {
        "number": number,
        "title": issue["title"],
        "state": issue["state"],
        "labels": names(issue),
        "author": issue["user"]["login"],
        "association": issue["author_association"],
        "created_at": issue["created_at"],
    }
    _write(out / "issue/meta.json", json.dumps(meta, indent=1))
    _write_comments(out / "issue/comments", others)
    for c in comments:
        if is_proposal(c):
            _write(out / f"proposals/{c['id']}.md", c["body"].partition("\n")[2])
    _write(out / "answers.json", json.dumps(run["answers"], indent=1, ensure_ascii=False))

    everything = gh.get_all("issues?state=all")
    rows = []
    for item in sorted(everything, key=lambda i: i["number"]):
        kind = "pr" if "pull_request" in item else "issue"
        state = item["state"]
        if item.get("state_reason"):
            state += f" ({item['state_reason']})"
        rows.append(f"{item['number']}\t{kind}\t{state}\t{'; '.join(names(item))}\t{item['title']}")
        if item["number"] != number:
            _write(out / f"tracker/{item['number']}.md", item["body"] or "")
    _write(out / "tracker.tsv", "\n".join(rows) + "\n")

    known = {item["number"] for item in everything} - {number}
    text = "\n".join([issue["body"] or "", *(c["body"] or "" for c in others)])
    wanted = [n for n in referenced(text, gh.repo) if n in known]
    for n in wanted[:MAX_REFERENCED]:
        _write_comments(out / f"tracker/{n}-comments", gh.get_all(f"issues/{n}/comments"))
    if len(wanted) > MAX_REFERENCED:
        print(f"::warning::comments fetched for {MAX_REFERENCED} of {len(wanted)} referenced issues")
    _write(out / "commits.tsv", commit_table())


def set_output(**values: str) -> None:
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as handle:
        for key, value in values.items():
            if "\n" in value:
                raise ValueError(f"output {key} has a line break")
            handle.write(f"{key}={value}\n")


def prepare(gh: GitHub, number: int, comment_id: int | None, actor: str) -> None:
    if not gh.can_write(actor):
        raise Refused(f"{actor} is not a person with write access to this repository")
    issue = gh.get(f"issues/{number}")
    if "pull_request" in issue:
        raise Refused(f"#{number} is a pull request")
    comments = gh.get_all(f"issues/{number}/comments")
    try:
        if comment_id is not None:
            applied_since(issue, comments, comment_id)
        run = plan(gh, comments, comment_id)
    except Refused as refusal:
        # This job cannot write, so the next one says it. No session runs.
        set_output(mode="refused", refusal=str(refusal))
        return
    if run["mode"] != "apply":
        gather(gh, issue, comments, run)
    set_output(
        mode=run["mode"],
        apply_after=str(run["apply_after"]).lower(),
        through=str(run["through"]),
        # Quoted with ' in claude_args, so it must hold none.
        schema=json.dumps(schema(), separators=(",", ":")).replace("'", "\\u0027"),
    )


# --- publish -----------------------------------------------------------------


# Invisible characters that could carry text past the reader: zero-width space,
# direction overrides, and the "tag" and extra variation-selector blocks. Joiners stay, for emoji and scripts.
_INVISIBLE = re.compile("[\u200b\u200e\u200f\u202a-\u202e\u2060-\u2069\ufeff\U000e0000-\U000e01ef]")
_FENCE = re.compile(r"(`{3,})([^`]*)$")
# The row that makes a table: GitHub drops cells beyond the header's count.
_TABLE_RULE = re.compile(r"(?=.*-)([\s>*+\-\d.)]*[|:])([\s>*+\-\d.)|:]*)")
# What may follow a fence's opening marks: one language name, because GitHub
# shows none of it, and not one it draws instead of showing the source.
_LANGUAGE = re.compile(r"(?!(?:mermaid|math|geojson|topojson|stl)\b)[\w+#.-]{1,20}", re.I)
_OTHER_FENCE = re.compile(r"^(?:[\s>*+\-\d.)]+(?=`{3}|~{3})|(?=~{3}))")


def _inert(line: str, math: bool) -> str:
    """[line] with no tag, comment, entity, mention, fence, table or named link in
    it. (A link's title and an image's description do not show; a bare URL still links.)

    Each is broken up with a zero-width space, which reads the same and needs no
    guess about where GitHub sees inline code: a wrong guess is a way through.
    The cost is that inline code with `<` or `@` in it does not paste cleanly.
    """
    line = _OTHER_FENCE.sub(lambda m: f"{m[0]}\u200b", line)
    if rule := _TABLE_RULE.fullmatch(line):
        line = f"{rule[1]}\u200b{rule[2]}"
    line = re.sub(r"<(?=[A-Za-z/!?])", "<\u200b", line)
    line = re.sub(r"&(?=[A-Za-z#])", "&\u200b", line)
    line = re.sub(r"\\(?=[A-Za-z])", "\\\\\u200b", line)  # TeX in $...$, \phantom say
    line = re.sub(r"@(?=[A-Za-z0-9])", "@\u200b", line)
    if math:
        # Between dollar signs, a % would hide the rest of the line.
        line = line.replace("%", "\uff05")
    return re.sub(r"\](?=[:(])", "]\u200b", line)


def tame(text: str) -> str:
    """[text] with nothing hidden from the reader and nobody pinged.

    Only a backtick fence at the very start of a line stays one, with what is in
    it as written. An indented one can belong to a list item, which a later line may
    end before the fence closes, and then what follows is not code.
    """
    lines, fence = [], ""
    text = _INVISIBLE.sub("", text.replace("\r\n", "\n").replace("\r", "\n")).strip()
    for line in text.split("\n"):
        if fence:
            # However far in: a tab's width depends on what the line sits in,
            # so where GitHub would close it is not decided here but written.
            if re.fullmatch(rf"\s*`{{{len(fence)},}}\s*", line):
                line, fence = fence, ""
            lines.append(line)
        elif opening := _FENCE.match(line):
            fence = opening[1]
            info = opening[2].strip()
            if not info or _LANGUAGE.fullmatch(info):
                lines.append(line)
            else:
                lines += [fence, info]
        else:
            lines.append(_inert(line, "$" in text))
    return "\n".join(lines + ([fence] if fence else []))


def one_line(text: str) -> str:
    """[text] tamed, with no line break: no heading, list or fence of its own."""
    return _inert(" ".join(_INVISIBLE.sub("", text).split()), "$" in text)


def code_span(text: str) -> str:
    ticks = "`" * (max((len(r) for r in re.findall("`+", text)), default=0) + 1)
    return f"{ticks} {text} {ticks}" if "`" in text else f"`{text}`"


def read_result(raw: str, mode: str, title: str) -> dict[str, Any]:
    if not raw.strip():
        raise Refused("the session returned nothing")
    if _TOKEN.search(raw):
        raise Refused("the session's output holds something shaped like a credential")
    result = json.loads(raw)
    result["labels"] = [{**l, "why": one_line(l["why"])} for l in result["labels"]]
    result["verdict"] = one_line(result["verdict"])
    result["comment"] = tame(result["comment"])
    # Cut before taming, which closes a fence the cut left open.
    if len(result["analysis"]) > LIMITS["analysis"]:
        result["analysis"] = result["analysis"][: LIMITS["analysis"]]
        result["cut"] = True
    result["analysis"] = tame(result["analysis"])
    # A title handed back as it was stays as it was, whatever is in it.
    if result["title"].strip() != title.strip():
        result["title"] = " ".join(_INVISIBLE.sub("", result["title"]).split())
    else:
        result["title"] = title
    for q in result["questions"]:
        q["question"], q["recommendation"] = one_line(q["question"]), one_line(q["recommendation"])
        q["options"] = [one_line(o) for o in q["options"]]

    chosen = list(dict.fromkeys(l["name"] for l in result["labels"]))
    if result["questions"]:
        # An open question is what the issue is blocked on (triage-rubric.md).
        chosen = [n for n in chosen if not n.startswith("status: ")] + ["status: blocked"]
        result["labels"] = [l for l in result["labels"] if l["name"] in chosen]
        if not any(l["name"] == "status: blocked" for l in result["labels"]):
            result["labels"].append({"name": "status: blocked", "why": "questions are open"})
    result["chosen"] = chosen
    problems = [f"unknown label {n!r}" for n in chosen if n not in triage_labels()]
    problems += label_problems(chosen)
    problems += [
        f"{key} is {len(result[key])} characters, over {limit}"
        for key, limit in LIMITS.items()
        if key != "analysis" and len(result[key]) > limit
    ]
    problems += [f"{key} is empty" for key in ("title", "comment") if not result[key]]
    if mode == "propose" and not result["analysis"]:
        problems.append("analysis is empty")
    if problems:
        raise Refused("the session's proposal is unusable: " + "; ".join(problems))
    return result


def build_payload(
    result: dict[str, Any], issue: dict[str, Any], through: int, analysis_url: str | None
) -> dict[str, Any]:
    allowed = set(triage_labels())
    current = names(issue)
    return {
        "add": [n for n in result["chosen"] if n not in current],
        "remove": [n for n in current if n in allowed and n not in result["chosen"]],
        "title_from": issue["title"],
        "title": result["title"],
        "comment": result["comment"],
        "through": through,
        "analysis_url": analysis_url,
    }


def _quote(text: str) -> str:
    return "\n".join(f"> {line}".rstrip() for line in text.split("\n"))


def _code(items: list[str]) -> str:
    return ", ".join(f"`{i}`" for i in items) or "none"


def render(result: dict[str, Any], payload: dict[str, Any], held: bool) -> str:
    out = ["## Proposed triage", "", "Nothing on this issue has changed yet.", ""]
    if held:
        out += ["Not applied as asked, because a question below is still open.", ""]
    out += [f"**Verdict:** {result['verdict']}", ""]
    if result["questions"]:
        out += ["### Questions for the maintainer", ""]
        for i, q in enumerate(result["questions"], 1):
            out += [f"**{i}.** {q['question']}", ""]
            out += [f"- **{chr(96 + j)}.** {o}" for j, o in enumerate(q["options"], 1)]
            out += ["", f"Recommended: {q['recommendation']}", ""]
    out += ["### Labels", ""]
    out += [f"- `{l['name']}`: {l['why']}" for l in result["labels"]]
    out += ["", f"Adds {_code(payload['add'])}. Removes {_code(payload['remove'])}.", ""]
    out += ["### Title", ""]
    if payload["title"] == payload["title_from"]:
        out += ["Unchanged.", ""]
    else:
        old, new = code_span(payload["title_from"]), code_span(payload["title"])
        out += [f"From: {old}", "", f"To: {new}", ""]
    out += ["### Comment to post", "", _quote(payload["comment"]), ""]
    if result["analysis"]:
        out += ["<details><summary>Analysis</summary>", "", result["analysis"], ""]
        if result.get("cut"):
            out += ["(cut here: too long for one comment)", ""]
        out += ["</details>", ""]
    if payload["analysis_url"]:
        out += [f"The full analysis is in [the earlier proposal]({payload['analysis_url']}).", ""]
    out += [
        "---",
        "For someone with write access, as a new comment:",
        "- `/triage apply` applies exactly what this comment shows, then deletes it and the replies",
    ]
    if result["questions"]:
        out += [
            "- `/triage 1 a, 2 b` answers the questions and gets a revised proposal",
            "- `/triage apply 1 a, 2 b` answers them and applies the result without another look",
        ]
    else:
        out.append("- `/triage` and what to change gets a revised proposal")
    out += [f"- removing the `{TRIGGER_LABEL}` label drops it", "", "_Generated by Claude Code_"]
    return "\n".join(out)


def apply(gh: GitHub, number: int, payload: dict[str, Any], command: dict[str, Any]) -> str:
    """Carry out [payload], and confirm it. Safe to run again after a failure."""
    issue = gh.get(f"issues/{number}")
    current = names(issue)
    final = [n for n in current if n not in payload["remove"]]
    final += [n for n in payload["add"] if n not in final]
    problems = label_problems(final)
    if problems:
        raise Refused("the labels changed since the proposal, which would leave " + "; ".join(problems))
    retitle = payload["title"] != payload["title_from"]
    if retitle and issue["title"] not in (payload["title_from"], payload["title"]):
        raise Refused("the title changed since the proposal")

    marker = f"{FINAL}{command['id']} -->"
    posted = next(
        (
            c
            for c in gh.get_all(f"issues/{number}/comments")
            if c["user"]["login"] == BOT and (c["body"] or "").startswith(marker)
        ),
        None,
    )
    # Applying takes the label off last, so if it is gone and nothing was posted,
    # someone withdrew the request.
    if TRIGGER_LABEL not in current and posted is None:
        raise Refused(f"`{TRIGGER_LABEL}` was removed")
    add = [n for n in payload["add"] if n not in current]
    if add:
        gh.send("POST", f"issues/{number}/labels", {"labels": add})
    for name in payload["remove"]:
        if name in current:
            gh.send("DELETE", f"issues/{number}/labels/{quote(name, safe='')}")
    if retitle and issue["title"] != payload["title"]:
        gh.send("PATCH", f"issues/{number}", {"title": payload["title"]})
    if posted is None:
        body = (
            f"{marker}\n{payload['comment']}\n\n---\n_Triaged by Claude Code; "
            f"[applied]({run_url(gh.repo)}) at {command['user']['login']}'s request._"
        )
        posted = gh.send("POST", f"issues/{number}/comments", {"body": body})

    after = gh.get(f"issues/{number}")
    if set(names(after)) - {TRIGGER_LABEL} != set(final) - {TRIGGER_LABEL} or (
        retitle and after["title"] != payload["title"]
    ):
        raise Refused(f"the issue does not read as proposed after applying: {names(after)}, {after['title']!r}")
    # Last, so a failure above leaves the label on and `/triage` working.
    if TRIGGER_LABEL in names(after):
        gh.send("DELETE", f"issues/{number}/labels/{quote(TRIGGER_LABEL, safe='')}")
    return posted["html_url"]


def run_url(repo: str) -> str:
    server = os.environ.get("GITHUB_SERVER_URL", "https://github.com")
    return f"{server}/{repo}/actions/runs/{os.environ.get('GITHUB_RUN_ID', '')}"


def clean_up(gh: GitHub, number: int, command_id: int) -> None:
    """Delete the exchange that led to an applied triage: the proposals, the
    notices, and the ``/triage`` replies up to [command_id] by people who may
    give them. Anyone else's comment stays, whatever it says.

    The run's summary gets a copy first. [command_id] goes last, and a failure
    fails the run, so running it again picks up what is left.
    """
    writers: dict[str, bool] = {}
    found = []
    for item in gh.get_all(f"issues/{number}/comments"):
        body, login = item["body"] or "", item["user"]["login"]
        if login == BOT:
            # A later proposal belongs to a later request.
            ours = body.startswith(STOPPED) or (
                body.startswith(PROPOSAL) and item["id"] < command_id
            )
        elif ours := item["id"] <= command_id and parse_command(body) is not None:
            if login not in writers:
                writers[login] = gh.can_write(login)
            ours = writers[login]
        if ours:
            found.append(item)
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(f"# Triage of #{number}: comments deleted once applied\n\n")
            for item in found:
                body = item["body"]
                if body.startswith((PROPOSAL, STOPPED)):
                    body = body.partition("\n")[2]
                handle.write(f"**{item['user']['login']}, {item['created_at']}**\n\n{body}\n\n")
    failed = []
    for item in sorted(found, key=lambda i: (i["id"] == command_id, i["id"])):
        # Kept if anything before it failed: it is what a repeat starts from.
        if item["id"] == command_id and failed:
            break
        try:
            gh.send("DELETE", f"issues/comments/{item['id']}")
        except RuntimeError as error:
            failed.append(f"{item['html_url']}: {error}")
    if failed:
        raise RuntimeError("the triage was applied, but comments are left: " + "; ".join(failed))


def retire(gh: GitHub, proposals: list[dict[str, Any]]) -> None:
    for old in proposals:
        try:
            gh.minimize(old["node_id"])
        except RuntimeError as error:
            print(f"::warning::could not collapse proposal {old['html_url']}: {error}")


def publish(
    gh: GitHub, number: int, comment_id: int | None, mode: str, apply_after: bool, through: int, raw: str
) -> str:
    comments = gh.get_all(f"issues/{number}/comments")
    proposals = live_proposals(comments, comment_id)
    latest = proposals[-1] if proposals else None
    command = next((c for c in comments if c["id"] == comment_id), None)
    issue = gh.get(f"issues/{number}")

    if comment_id is not None and (done := applied_since(issue, comments, comment_id)):
        clean_up(gh, number, comment_id)
        return done["html_url"]

    if mode == "apply":
        if command is None:
            raise Refused("the command is gone")
        if latest is None:
            raise Refused("there is no proposal to apply")
        if latest["id"] > command["id"]:
            raise Refused("a newer proposal was posted after the command; read it and ask again")
        payload = unseal(latest["body"])
        if payload["edited"]:
            raise Refused(
                "the proposal was edited by hand, which does not change what would be applied; "
                "say what to change after `/triage` instead"
            )
        if answers_between(gh, comments, payload["through"], command["id"] - 1):
            raise Refused(
                "an earlier answer is not in the proposal, because its run failed or was "
                "dropped; repeat it as `/triage` or `/triage apply` and the answer"
            )
        url = apply(gh, number, payload, command)
        clean_up(gh, number, command["id"])
        return url

    result = read_result(raw, mode, issue["title"])
    analysis_url = None
    if mode == "revise" and latest:
        analysis_url = unseal(latest["body"])["analysis_url"] or latest["html_url"]
    payload = build_payload(result, issue, through, analysis_url)
    if apply_after and not result["questions"]:
        if command is None:
            raise Refused("the command is gone")
        url = apply(gh, number, payload, command)
        clean_up(gh, number, command["id"])
        return url
    # A label taken off while the session ran is a withdrawn request.
    if TRIGGER_LABEL not in names(issue):
        raise Refused(f"`{TRIGGER_LABEL}` was removed while the session ran")
    body = seal(payload, render(result, payload, held=apply_after))
    if len(body) > MAX_BODY:
        raise Refused(f"the proposal is {len(body)} characters, over GitHub's comment limit")
    url = gh.send("POST", f"issues/{number}/comments", {"body": body})["html_url"]
    retire(gh, proposals)
    return url


def main(argv: list[str]) -> int:
    if len(argv) != 2 or argv[1] not in ("prepare", "publish"):
        print("usage: claude_issue_triage.py prepare|publish")
        return 1
    env = os.environ
    gh = GitHub(env["GITHUB_REPOSITORY"])
    number = int(env["ISSUE"])
    comment_id = int(env["COMMENT_ID"]) if env.get("COMMENT_ID") else None
    try:
        if argv[1] == "prepare":
            prepare(gh, number, comment_id, env["GITHUB_ACTOR"])
        elif env["MODE"] == "refused":
            raise Refused(env["REFUSAL"])
        else:
            url = publish(
                gh,
                number,
                comment_id,
                env["MODE"],
                env["APPLY_AFTER"] == "true",
                int(env["ANSWERED_THROUGH"]),
                env.get("RESULT", ""),
            )
            print(f"Posted {url}")
    except Refused as refusal:
        print(f"::error::Triage of #{number} stopped: {refusal}")
        # Someone who typed a command is looking at the issue, not at the run.
        if argv[1] == "publish" and comment_id is not None:
            gh.send(
                "POST",
                f"issues/{number}/comments",
                {"body": f"{STOPPED}\n`/triage` stopped: {refusal}.\n\n_Generated by Claude Code_"},
            )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
