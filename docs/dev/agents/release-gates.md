# Release gates: what `/release-gate` does

A release run ([release-run.md](release-run.md)) stops at each irreversible
step and waits for the maintainer. This file is how the maintainer moves it on.
The `/release-gate` skill (`.claude/skills/release-gate/SKILL.md`) reads it
from `main` and acts on one section; in a harness without skills, paste the
section as a message, from the raw file (a rendered copy arrives with escaped
backticks and underscores).

Each gate section below is written as the maintainer's message to the session.
Each one releases exactly one gate and leaves the next standing: publishing
sits two steps past the tag push, and the standing risk at every gate is a
session reading "go" as "go to the end".

In the commands, `<TAG>`, `<PR>`, `<HEAD_SHA>`, `<SHA>`, `<CODENAME>`,
`<RUN_ID>` and `<LINE>` stand for the run's own derived values. `<HEAD_SHA>`
is the release pull request's head commit, read under Gate 1 before its review
gates run. `<SHA>` is the commit the
release pull request's squash merge created, which the tag points at. `<LINE>`
is the release's line: `main` for a minor's first beta, `release/X.Y` for a
stable promotion, a re-soak beta or a patch
([../releasing.md](../releasing.md#release-lines)).

## Acting on an invocation

Decide what to do from the first word of the arguments.

| first word | do this |
|---|---|
| `help` | Print the text under [Help](#help) exactly, then stop. Check nothing and release nothing. |
| *(none)* | Follow [No argument](#no-argument-assess-report-offer). It authorizes nothing by itself. |
| `merge` | [Gate 1](#gate-1-merge-the-release-preparation-pull-request) |
| `tag` | [Gate 2](#gate-2-push-the-tag) |
| `publish` | [Gate 3](#gate-3-publish-the-draft-release) |
| `retag` | [Recovery](#recovery-the-tag-must-be-changed-gate-4) |
| `store-notes` | [Follow-up](#follow-up-store-notes); a second word, if any, is the store baseline |
| anything else | Print the help text and do nothing else. |

For `merge`, `tag`, `publish`, `retag` and `store-notes`, the invocation is the
maintainer's explicit authorization for that one gate, and for nothing past it.
Treat the matched section as the maintainer's message: run its checks before
acting, stop where it says to stop, and leave every other gate standing.
[Maintainer checks](#maintainer-checks-before-each-gate) and
[Notes](#notes) are for the maintainer, not instructions to the session.

If the run is not at the gate named, say so and do nothing. For example,
`publish` might arrive before the tag is pushed. A gate that was interrupted
partway is still at that gate: each section says how to resume it without
repeating the step already taken.

Ask for any value that this conversation has no record of and that no command
here derives: a new codename, the reason for a `Not carried:` line, the store
baseline. Never guess one. The codename of a tag that already exists is read
from the tag.

## When `gh pr` and `gh release` are refused

Claude Code cloud sessions refuse GraphQL, so `gh pr …` and `gh release view`
fail there with HTTP 403. `gh run …` and `gh api` REST calls work. Use these
instead of the commands in the sections below; the conditions each section sets
on the output still apply.

```sh
repo=repos/ibanner56/CallersCompendium

# gh pr view <PR>, and its files
gh api "$repo/pulls/<PR>" --jq '{state, merged_at, merge_commit_sha, head: .head.sha, base: .base.ref, mergeable, labels: [.labels[].name], author: .user.login}'
gh api --paginate "$repo/pulls/<PR>/files?per_page=100" --jq '.[].filename'

# gh pr checks <PR>. The exit status says nothing about the checks: read every conclusion
gh api --paginate "$repo/commits/<HEAD_SHA>/check-runs?per_page=100" --jq '.check_runs[] | "\(.name): \(.status) \(.conclusion)"'

# gh pr checks <PR> --watch, in the background. It ends when Merge gate has finished and no check
# is pending, or at the deadline; then list the checks as above
deadline=$(( $(date +%s) + 7200 ))
while [ "$(date +%s)" -lt "$deadline" ]; do
  pending="$(gh api "$repo/commits/<HEAD_SHA>/check-runs?per_page=100" --jq 'if any(.check_runs[]; .name == "Merge gate") then [.check_runs[] | select(.status != "completed")] | length else "no Merge gate yet" end')"
  [ "$pending" = "0" ] && break
  sleep 60
done

# gh pr list --state open
gh api --paginate "$repo/pulls?state=open&per_page=100" --jq '.[] | {number, title, base: .base.ref}'

# gh pr list --state all --search '"<TITLE>" in:title'. A closed pull request merged only if merged_at is set; its base is in pulls/<PR>
gh api -X GET search/issues -f q='repo:ibanner56/CallersCompendium is:pr in:title "<TITLE>"' -f sort=created --jq '.items[] | {number, title, state, merged_at: .pull_request.merged_at}'

# gh pr create, gh pr edit --add-label, gh pr edit --remove-label
gh api "$repo/pulls" -f title='<TITLE>' -f head=<BRANCH> -f base=<LINE> -F body=@<FILE> --jq '{number, author: .user.login}'
gh api "$repo/issues/<PR>/labels" -f 'labels[]=review: claude' --jq '.[].name'
gh api -X DELETE "$repo/issues/<PR>/labels/review%3A%20claude"

# gh pr merge <PR> --squash --match-head-commit <HEAD_SHA>  (Gate 1 only)
gh api -X PUT "$repo/pulls/<PR>/merge" -f merge_method=squash -f sha=<HEAD_SHA>

# gh release view <TAG>: list the releases, because releases/tags/<TAG> does not return a draft.
# No output proves there is no draft only if `gh api "$repo" --jq .permissions.push` prints true
gh api --paginate "$repo/releases?per_page=100" --jq '.[] | select(.tag_name == "<TAG>") | {id, draft, prerelease, published_at, name, tag_name, target_commitish, assets: [.assets[].name]}'
```

These sessions cannot create, edit or delete a release by any route, REST
included, and no gate needs them to: the release run publishes the draft.

If one of these is refused too, report the exact error and stop; the maintainer
can run the command from their own machine.

## Help

```
/release-gate                 Report where the release stands and offer the next gate.
                              Nothing is released until you reply "yes".
/release-gate help            Show this help.
/release-gate merge           Gate 1: squash-merge the release-prep PR into its line
                              if its review gates pass, then create and verify the
                              LOCAL annotated tag. Stops before pushing it.
/release-gate tag             Gate 2: start the workflow that pushes the tag, report its
                              release-tag approval, then find the release run. For a
                              minor's first beta, also create its release/X.Y line at
                              the tagged commit once meta is green. Reports the
                              release-signing approval and watches to the draft.
                              Stops before publishing.
/release-gate publish         Gate 3: check the draft, then report the
                              release-manifest approval, which publishes the
                              release and the update manifest when you approve it,
                              and verify both. For a release tagged on a
                              release/X.Y line, opens the changelog forward-port
                              PR into main.
/release-gate retag           Recovery: replace a bad remote tag. Only
                              while the draft is unpublished and nothing has been
                              uploaded to a store.
/release-gate store-notes [baseline]
                              Google Play + TestFlight notes since [baseline], e.g.
                              v0.7.0-beta, plus App Store notes for a stable.
                              Asks for the baseline if omitted.

Environment approvals (release-tag, release-signing, release-server, release-publication,
release-manifest) are always yours to click in GitHub. No gate approves them.
Cherry-picks onto a release/X.Y line are yours too.
```

## No argument: assess, report, offer

1. Work out where the run stands. Start from this conversation's own record of
   the run (tag, line, pull request, codename, SHA), then confirm it with
   read-only commands. Do not rely on memory alone:
   - the release-preparation pull request:
     `gh pr view <PR> --json number,state,mergedAt,headRefOid,baseRefName,labels`
     and, if it is still open, `gh pr checks <PR>` and
     `python3 tools/ci/check_pr_review_gates.py all <PR> --reviewer claude --closes`;
     if it is merged, its merge commit:
     `gh api repos/ibanner56/CallersCompendium/pulls/<PR> --jq .merge_commit_sha`;
   - the local tag: `git rev-list -n1 <TAG>` and
     `git for-each-ref --format='%(contents)' refs/tags/<TAG>`;
   - the remote tag: `git ls-remote --tags origin <TAG>`;
   - any `Release tag` run for this tag, waiting or failed: the run listing under
     [Gate 2](#gate-2-push-the-tag);
   - for a minor's first beta, its line:
     `git ls-remote --heads origin release/X.Y`;
   - the release run:
     `gh run list --workflow release.yml --limit 3 --json databaseId,status,conclusion,headSha`,
     then
     `gh run view <RUN_ID> --json jobs --jq '.jobs[] | {name,status,conclusion}'`;
   - the release: `gh release view <TAG> --json isDraft,isPrerelease,name,assets`;
   - for a published release whose `<LINE>` is `release/X.Y`, its forward-port:
     `gh pr list --state all --search '"docs(release): forward-port <TAG>" in:title' --json number,state,title`.
     Compare the titles exactly: a search for a stable's tag also returns its
     beta's pull request.

   If this conversation has no release run, find the newest one with
   `gh pr list --state all --search '"docs(release): prepare" in:title' --limit 3 --json number,title,state,baseRefName`
   and say that you inferred it.
2. Report the state in a few lines, quoting the outputs that decide it.
3. Name the next gate using this table, taking the first row that matches:

   | state | next gate |
   |---|---|
   | release pull request open, and `check_pr_review_gates.py all` passes on its head | `merge` |
   | pull request merged, no local tag at its merge commit | `merge` (only its tag step is left) |
   | local tag verified at the merge commit, tag not on the remote, no `Release tag` run for it in progress or waiting | `tag` |
   | a minor's first beta: tag pushed, `meta` green, its line not on the remote | `tag` (only its line step is left) |
   | draft exists, and the run's `pages` job red or cancelled | none; it needs a re-run, not an approval: say so, and point to [../releasing.md](../releasing.md#cutting-a-release) step 9 |
   | tag pushed, draft exists, `build`, `publish_draft`, `verify` and `deploy_server` green | `publish` |
   | release published, and the run's `pages` job not green | none; say whether it is waiting, running, red or cancelled, and point to [../releasing.md](../releasing.md#cutting-a-release) step 9 |
   | release published, `<LINE>` is `release/X.Y`, and no forward-port pull request exists for the tag | `publish` (only its forward-port step is left) |
   | release published, nothing above left | none; mention `store-notes` |

   If the state is anywhere else, there is no gate to offer: say what is being
   waited on and stop. Examples: checks or the review still pending, a review
   gate failing on the release pull request (say which: the session does not
   merge it), the release run or a `Release tag` run waiting for an environment
   approval, a job red, the tag
   missing or wrong. If
   the evidence shows that the remote tag needs replacing, say so and point to
   `/release-gate retag`. Never offer the recovery gate through this mode.
4. If there is a next gate, ask exactly:
   "Next gate: **<gate>** — <one-line description from the help text>. Reply
   `yes` to release this gate only."
   Then end your turn.
5. Release the gate only if the maintainer's next reply is an explicit yes to
   that question, and the state has not changed since you reported it (re-check
   the deciding facts first). Then act exactly as if `/release-gate <gate>` had
   been invoked. Anything else is not authorization: "ok", "looks good",
   silence, or a reply to some other question. In that case, do nothing.

## Gate 1: merge the release-preparation pull request

First echo back the tag, codename, line, pull request number, and (after the
merge) the tag's commit SHA you are working with, so I can check them against
mine.

Authorized: merge PR #<PR> into <LINE>. This is the only gate I'm releasing;
the tag-push and publish gates still stand.

Resuming: if the pull request is already merged, by this gate earlier or by me
by hand, do not merge anything. Carry on from the merge commit below.

Before merging, re-run and paste, in this order:

```
gh pr view <PR> --json headRefOid,baseRefName,mergeable,labels,author --jq '{head: .headRefOid, base: .baseRefName, mergeable, labels: [.labels[].name], author: .author.login}'
python3 tools/ci/check_pr_review_gates.py all <PR> --reviewer claude --closes; echo "exit=$?"
```

`base` must be <LINE>. `<HEAD_SHA>` below is the `head` the first command
prints: read it before the gates run, so that a push at any moment after it
fails the merge. Merge only if the second prints `exit=0`, which it does only
when every gate passed. If it prints anything else (`1`, a gate failed; `2`,
one could not be answered), do not merge, whatever you reported to me before:
paste the output, say which gate, and stop. What happens to a pull request the
gates fail is mine to decide, and if I merge it I do so by hand; releasing
this gate again then carries on from its merge commit. Otherwise merge with
squash (the only method this repo allows), naming that head:

```
gh pr merge <PR> --squash --match-head-commit <HEAD_SHA>
```

If you have to merge by another route, pass the same head to it;
[merging.md](merging.md#merging-as-an-agent) names the field. If the merge is
refused, paste the error and stop. Do not read the head again and retry: a
head that moved has not passed the gates.

Then take the tag target from the merge itself. The squash creates a new
commit, which is neither the pull request's head nor any SHA you resolved
earlier:

```
gh api repos/ibanner56/CallersCompendium/pulls/<PR> --jq '{merged, merge_commit_sha}'
git fetch origin <LINE>
git merge-base --is-ancestor <SHA> origin/<LINE>; echo "exit=$?"
git log -1 --format=%s <SHA>
git log --oneline <SHA>..origin/<LINE>
```

`merged` must be `true`, `<SHA>` is its `merge_commit_sha`, the ancestry check
must print `exit=0`, and the subject must begin
`docs(release): prepare <TAG>`. The last command lists what merged after the
preparation. On `main` that is ordinary and none of it is in this release:
tell me what it printed and carry on. On a `release/X.Y` line it must print
nothing; if it prints anything, stop and tell me.

Create the annotated tag locally on exactly that SHA. If I gave you
`Not carried:` exemptions for this release, each is one more line of the
message, in my words; with none, leave that line out:

```
msg="$(mktemp)"
printf 'Release %s\n\nRelease codename: %s\n' "<TAG>" "<CODENAME>" > "$msg"
printf 'Not carried: %s %s\n' "<older line's commit>" "<my reason>" >> "$msg"
git tag -a "<TAG>" "<SHA>" -F "$msg"
git rev-list -n1 <TAG>
git for-each-ref --format='%(contents)' refs/tags/<TAG>
python3 tools/release/release_lines.py check --tag <TAG> --commit "$(git rev-parse '<TAG>^{commit}')"
```

`git rev-list` must print `<SHA>`; the tag message must contain exactly one
`Release codename: <CODENAME>` line; and the line check must pass. It is the
check the release run's `meta` job makes, and a refusal now costs nothing
because the tag is still local: report it and stop.

Two of its outcomes need more than "passed" or "refused", here and wherever a
gate below runs it:

- It passes with a `::warning::` that a pull request has commits naming no
  cherry-pick. Show me the subjects it lists: one could be a fix an older line
  shipped that this release lacks. At this gate, carry on to the report. At a
  later one, stop before pushing or replacing the tag unless I have already
  seen those subjects.
- It exits `2` with a `git ls-remote …` or `git fetch …` message. It could not
  reach `origin`, so it checked nothing: run it again, and if that fails too,
  report the error and stop.

Creating the local tag is authorized; pushing it is not. Stop there and report.

## Gate 2: push the tag

First echo back the tag, codename, line, pull request number, and the tag's
commit SHA you are working with, so I can check them against mine.

Authorized: push tag <TAG>. For a minor's first beta this also authorizes
creating its line, `release/X.Y`, at the tagged commit once `meta` is green.
This is the only gate I'm releasing; the publish gate still stands.

Re-verify first, and paste each output:

```
git fetch origin <LINE> --tags
git rev-list -n1 <TAG>
git merge-base --is-ancestor <SHA> origin/<LINE>; echo "exit=$?"
git log --oneline <SHA>..origin/<LINE>
git ls-remote --tags origin <TAG>
python3 tools/release/release_lines.py check --tag <TAG> --commit "$(git rev-parse '<TAG>^{commit}')"
```

`git rev-list` must print `<SHA>`, the ancestry check must print `exit=0`,
`ls-remote` must print nothing (the tag is not on the remote yet), and the line
check must pass (a warning or an exit `2` is handled as in
[Gate 1](#gate-1-merge-the-release-preparation-pull-request)). `git log` lists what has merged since the preparation: on
`main` tell me and carry on, on a `release/X.Y` line it must print nothing. If
anything differs, stop and tell me; do not retag, move, or force anything.

Resuming: look for an earlier dispatch too, with the run listing below. If a
`Release tag` run for this tag has not finished, whether queued, running or
waiting for approval, do not dispatch another. Carry on from it only if its
title is exactly `Tag <TAG> at <SHA>` and the message its `Check the tag` job
printed (`gh run view <that run's id> --log`) is the one you verified.
Otherwise tell me to reject or cancel it, and stop. If `ls-remote` already shows the tag, the
fetch above may have failed with `would clobber existing tag`, because the
pushed tag is a different object from your local one. Do not push again; carry
on from "take the pushed tag", and stop if its commit or message is not the
one you verified.

Then have the `Release tag` workflow push it. A cloud session's git proxy
refuses every tag push, so all sessions use this one route
([The release-tag workflow](../releasing.md#the-release-tag-workflow)). It
makes its own tag from these values and does not see your local one, so pass
exactly what you verified. Add
`-f "inputs[not_carried]=Not carried: <sha> <my reason>"` only if I gave you
exemptions, with one line per exemption:

```
gh api -X POST repos/ibanner56/CallersCompendium/actions/workflows/release-tag.yml/dispatches -f ref=main -f "inputs[tag]=<TAG>" -f "inputs[commit]=<SHA>" -f "inputs[codename]=<CODENAME>"
gh api "repos/ibanner56/CallersCompendium/actions/workflows/release-tag.yml/runs?event=workflow_dispatch&per_page=3" --jq '.workflow_runs[] | {id, display_title, status, conclusion, created_at, html_url}'
```

The run is the one titled `Tag <TAG> at <SHA>` that was created after your
dispatch; it can take a few seconds to appear. Dispatch once: if you cannot
find it, look again rather than dispatching again. Its `Check the tag` job must
succeed; if it fails, report its error and stop. `Push the tag` then waits for
the **`release-tag`** environment approval. Give me the run's link and wait;
do not approve it yourself.

After I approve and the job succeeds, take the pushed tag in place of your
local one and check it:

```
git fetch origin "+refs/tags/<TAG>:refs/tags/<TAG>"
git rev-list -n1 <TAG>
git for-each-ref --format='%(contents)' refs/tags/<TAG>
```

They must print `<SHA>` and the message you verified. If I reject the approval,
or this release is put off, the waiting run must be rejected or cancelled:
until then it holds up every later tag. If the workflow is
refused or fails, report the exact error and stop. Do not create the tag
through the API or by any other route; I can push it from my own clone.

Then find the release run and confirm it is for this commit:

```
gh run list --workflow release.yml --limit 3 --json databaseId,status,conclusion,headSha,event
```

`Resolve release metadata` (`meta`) runs first. Wait for it with the loop in
[release-run.md](release-run.md#waiting-on-the-release-run). If it fails,
nothing was built: report its refusal verbatim and stop. Replacing the tag is a
separate gate.

**A minor's first beta only.** Once `Resolve release metadata` has succeeded,
create the line at the tagged commit, and nowhere else:

```
git ls-remote --heads origin release/X.Y
git push origin "refs/tags/<TAG>^{commit}:refs/heads/release/X.Y"
git ls-remote --heads origin release/X.Y
git rev-parse '<TAG>^{commit}'
```

The first `ls-remote` must print nothing, and the last two SHAs must match. If
the line already exists at the tag's commit, it is done; if it exists anywhere
else, or the push is refused, report it and stop. For any other kind of
release, push no branch.

The `build` matrix will wait for the **`release-signing`** environment
approval. Tell me it is waiting; do not approve it yourself. After I approve,
wait in the background for `Verify artifact provenance` with the same loop, not
with `gh run watch`: that returns only when the whole run has ended, and a run
waiting for a later approval has not. Check the jobs before calling anything a
failure:

```
gh run view <RUN_ID> --json jobs --jq '.jobs[] | {name,status,conclusion}'
```

A red or unexpectedly skipped build, signing, `Create draft release` or
`Verify artifact provenance` job is a failure: re-run failed jobs once
(`gh run rerun <RUN_ID> --failed`) and treat it as real only if it reproduces.
The exception is an error naming `pdfium_printing.dll` in the SBOM step of
`Create draft release`: the packaged Windows zip does not hold the pinned
pdfium, so report it and stop without a re-run.
Do not change code, config or the tag to fix a build without asking me.

Once the draft exists, `Deploy Athenaeum server` waits for the
**`release-server`** approval. Tell me it is waiting; do not approve it. After
I approve, confirm it goes green: it must be green before the draft is
published ([../releasing.md](../releasing.md#cutting-a-release) step 8). If
it fails, report the error and stop.

**Then stop.** The workflow leaves a draft; that is the expected outcome.
Report:

```
gh release view <TAG> --json isDraft,isPrerelease,name,tagName,assets --jq '{isDraft,isPrerelease,name,tagName,assets:[.assets[].name]}'
```

Say `isDraft`, `isPrerelease` (true for a beta), whether `name` is the
codename, which channel manifests and `.sig` files are attached, whether
signing ran or was skipped, and the `Deploy Athenaeum server` conclusion (for a
release a published one outranks, whether it deployed or left the newer server
running). Also say whether `Publish mobile artifacts` is already waiting for
`release-publication` (it needs `verify` and `deploy_server`), and that
`release-manifest`, which waits beside it, is Gate 3's approval: approving it
publishes the release, or on an older pipeline fails until I have published it by
hand. Do not publish the draft or touch Pages.

## Gate 3: publish the draft release

First echo back the tag, codename, line, pull request number, and the tag's
commit SHA you are working with, so I can check them against mine.

Authorized: publish the draft for <TAG>. This is the last gate. The run's
`pages` job does the publishing when I approve `release-manifest`; you check the
draft first, and never publish it or approve the environment yourself.

Resuming: if the release is already published, skip the checks below. If the
run's `pages` job still waits for `release-manifest`, tell me to approve it and
end your turn; if it has run, carry on from "After I approve". Either way, open
the forward-port pull request only if none exists for <TAG>, and only once the
release is public.

Verify first, and paste each output:

```
git fetch --tags origin
git rev-list -n1 <TAG>
gh release view <TAG> --json isDraft,isPrerelease,name,tagName,targetCommitish,assets --jq '{isDraft,isPrerelease,name,tagName,targetCommitish,assets:[.assets[].name]}'
gh run view <RUN_ID> --json jobs --jq '.jobs[] | {name,status,conclusion}'
gh api --paginate "repos/ibanner56/CallersCompendium/releases?per_page=100" --jq '.[] | select(.draft == false) | .tag_name' | python3 tools/release/release_lines.py channels --tag <TAG>
```

`git rev-list -n1 <TAG>` must print `<SHA>`. `targetCommitish` is not a
tag-target check: for an existing tag GitHub ignores it and often returns
`main`, which does not block publication. The last command prints the channels
this release refreshes (`beta`; `stable beta`; or `stable` alone, for a stable
that a published beta outranks): confirm that each one's manifest and matching
`.sig` are attached, and no other channel's. Confirm `Verify artifact
provenance` and `Deploy Athenaeum server` are green; if the server deploy is
still waiting or red, stop and tell me not to publish.

For a minor's first beta, also confirm its line exists at the tagged commit
(`git ls-remote --heads origin release/X.Y` against
`git rev-parse '<TAG>^{commit}'`). If it is missing or elsewhere, stop and tell
me: the tag gate creates it, and every later release of the minor is refused
without it.

If the run's `pages` job is already red or cancelled, nothing is waiting for an
approval: report its error, tell me it needs a re-run
([../releasing.md](../releasing.md#cutting-a-release) step 9), and stop.

If all of that holds, look at the name of the run's `pages` job:

- **`Publish release and update manifest`:** tell me to approve
  `release-manifest`, which publishes the release and then the update manifest.
- **`Publish update manifest to Pages`:** the tag's pipeline is older, and that
  job fails unless the release is already public. Tell me to publish the draft
  by hand first (its page under Releases, or
  `gh release edit <TAG> --draft=false` from my own machine), and only then to
  approve `release-manifest`.

Tell me too whether `release-publication` (the mobile stores, irreversible) is
waiting. Give me the run's link, approve nothing, and end your turn.

After I approve, wait for the job in the background with the loop in
[release-run.md](release-run.md#waiting-on-the-release-run), setting `want` to
the job's name above and `skip_env=release-publication`. The loop also ends when
another job fails, such as a rejected mobile upload: if the `pages` job has not
finished, keep waiting for it alone. If the job failed, report its error and
whether the release is public, and stop: a public release with a failed job
means the update channel has not moved. Re-running the failed job does not
publish twice, but it is possible only once the whole run has finished
([../releasing.md](../releasing.md#cutting-a-release) step 9).

When it is green, confirm `isDraft` is now `false` and give me the release URL.
Then fetch each refreshed channel manifest and its
signature with `curl -fsSL`, check the manifest is JSON beginning with `{` (not
redirect HTML), that it names this release's version, and that the signature
is non-empty, and report Pages status separately.

If <LINE> is a `release/X.Y` line, open the pull request that forward-ports
this release's changelog to `main`
([../releasing.md](../releasing.md#forward-port-the-changelog-to-main)), titled
`docs(release): forward-port <TAG> changelog`, and request its Claude review.
Tell me its number. It is an ordinary pull request, not a gate.

Do not announce the release, open other follow-up pull requests, or start
another release.

## Recovery: the tag must be changed (gate 4)

Use only after you have seen the evidence (wrong commit, missing codename line,
a `meta` refusal), the draft is still unpublished, and nothing has been
uploaded to a store.

Authorized: replace tag <TAG> on the remote. (Only this wording, or
`/release-gate retag`, authorizes it; "fix it" does not.) Replace it with a
corrected annotated tag at <SHA>, with exactly one
`Release codename: <CODENAME>` line and every `Not carried:` line I gave you
for this release. Nothing else.

First show me:

- the current remote tag object and target (`git ls-remote origin
  'refs/tags/<TAG>' 'refs/tags/<TAG>^{}'`: the line without `^{}` is the tag object, `<OLD_TAG_OBJECT>`
  below) and its
  message (`git for-each-ref --format='%(contents)' refs/tags/<TAG>`);
- the commit and the whole message you will push instead;
- the state of any release run and draft for this tag. No run may still be in
  progress, and `Publish mobile artifacts` must not have run, even in part: it
  is the job that uploads to TestFlight and Google Play, and once a store may
  have this tag's build its build numbers are spent and the version is
  abandoned instead of re-tagged
  ([What `meta` enforces](../releasing.md#what-meta-enforces), "Recovery ref").
  If it ran, stop and tell me;
- for a minor's first beta, whether its `release/X.Y` line already exists
  (`git ls-remote --heads origin release/X.Y`). A line cut at the old commit no
  longer starts where `meta` requires; say so and leave it to me.

Cancel nothing and delete no release unless I say so. Then replace the local
tag first, and check the replacement before the remote tag is touched (the
`Not carried:` line as in Gate 1: one per exemption, none if I gave none):

```
git tag -d <TAG>
msg="$(mktemp)"
printf 'Release %s\n\nRelease codename: %s\n' "<TAG>" "<CODENAME>" > "$msg"
printf 'Not carried: %s %s\n' "<older line's commit>" "<my reason>" >> "$msg"
git tag -a "<TAG>" "<SHA>" -F "$msg"
git rev-list -n1 <TAG>
git for-each-ref --format='%(contents)' refs/tags/<TAG>
python3 tools/release/release_lines.py check --tag <TAG> --commit "$(git rev-parse '<TAG>^{commit}')"
```

The line check reads the local tag's message, so it must run on the
replacement, not before it; a warning or an exit `2` is handled as in
[Gate 1](#gate-1-merge-the-release-preparation-pull-request). If the SHA, the message or the check is wrong, stop
and tell me: the remote tag is still the old one. Only when all three are
right, run the `Release tag` workflow as in [Gate 2](#gate-2-push-the-tag), with one
more input, and follow it the same way through my approval and the check of the
pushed tag:

```
gh api -X POST repos/ibanner56/CallersCompendium/actions/workflows/release-tag.yml/dispatches -f ref=main -f "inputs[tag]=<TAG>" -f "inputs[commit]=<SHA>" -f "inputs[codename]=<CODENAME>" -f "inputs[replaces]=<OLD_TAG_OBJECT>"
```

Its run is titled `REPLACE tag <TAG> at <SHA>`. Add `inputs[not_carried]` as in Gate 2 if I gave you exemptions. It replaces the tag in one push, and only if `origin` still holds
`<OLD_TAG_OBJECT>`. It refuses a tag whose release is published. It does not
look for a run in progress or a store upload: that is what you showed me above.

Then continue as after Gate 2 (find the new run, report `release-signing`,
wait, stop at the draft). The publish gate still stands.

## Follow-up: store notes

Give me store notes for this release. Baseline: the last version uploaded to
the stores is the one I named (if I named none, ask me; do not assume the
previous tag). Map the baseline tag to its bare `## [X.Y.Z]` heading; cover
only the published app CHANGELOG sections after it, through this release, as
they are on this release's line. A shared beta/stable section counts once.

For a stable release, include the App Store section; for a beta, leave it out. It
covers everything since the last version released on the App Store, which betas
never reach. If the baseline I named is a beta, ask me for that version too.

Format exactly like this:

````
I treated `<baseline>` as the baseline, so these cover the changes in `<versions>`.

**Google Play — What's new**

```text
<one paragraph, plain text, under 500 characters>
```

**App Store — What's New** (stable only)

```text
<plain text for people using the app, under 4000 characters>
```

**App Store Connect / TestFlight — What to Test**

```text
Please use this build in a real calling workflow and focus on the changes since <baseline>.

• <what to exercise, one bullet per area>
• <optional or risky features: say they are optional and to back up or use test data>
```
````

## Maintainer checks before each gate

Every value the session reports is re-derivable in one command.

- **Before Gate 1:** `gh pr view <PR> --json author,baseRefName,labels,files`:
  author `ibanner56`, base the release's line, files limited to the brief's
  scope list (the `review: claude` label is normally already removed after the
  gate check); the description has a `## Validation` block with real gate
  output; a Claude review exists on the current head
  (`gh api repos/ibanner56/CallersCompendium/pulls/<PR>/reviews --jq '.[] | {user: .user.login, commit_id, state}'`).
  For a pull request into a `release/X.Y` line, that line's
  `.github/workflows/claude-code-review.yml` matches `main`'s, or no review ran
  whatever the check says. The session merges only when
  `check_pr_review_gates.py all` passes on the head. If it fails and you decide
  to merge anyway, merge by hand, as
  [merging.md](merging.md#merging-as-an-agent) has it for a failed `findings`
  gate, then release this gate and the session resumes at the tag.
- **Before Gate 2:** the local tag's SHA is the release pull request's merge
  commit, which is on `origin/<LINE>` (on a `release/X.Y` line, its tip); the
  annotation has exactly one codename line; `git ls-remote --tags origin <TAG>`
  is empty; `release_lines.py check` passes on the local tag, and you have read
  any commit subjects it warned about.
- **Before approving `release-tag`:** the run's summary shows the tag, the
  commit and the whole message; they match what the session echoed. A run that
  would overwrite an existing tag is titled `REPLACE tag …` and its summary says
  `REPLACES`: approve that only after releasing the recovery gate.
- **Before Gate 3:** `Verify artifact provenance` and `Deploy Athenaeum server`
  green; the expected manifests and their `.sig` files present; the release
  body matches the CHANGELOG section (read it on the release page), including
  the sections of any betas a promotion superseded; for a minor's first beta,
  `release/X.Y` exists at the tagged commit.

## Notes

- **A green gate is not confirmation.** `check_changelog_promoted.py` proves
  compilation, heading count, migration ranges and the schema step rules, not
  that the notes are true.
- **A plausible root cause is not a diagnosis.** Check whether the same
  configuration succeeded at the previous tag before acting on a proposed fix,
  and re-run a failed job once first. A past Linux failure came with a
  confident fix that would have removed PDF printing from Linux; the same
  configuration had succeeded at the previous tag, and a re-run passed.
- **A tag push cannot be withdrawn cleanly**; it can only be superseded, and a
  refused tag left on `origin` blocks other releases until it is deleted.
- **A personal skill of the same name wins.** Claude Code prefers a skill in
  `~/.claude/skills/` to a project skill with the same name, so a personal
  `cut-release` or `release-gate` left on a machine runs in place of these.
- **A line cut before a skill existed has no copy of it.** While the session's
  checkout is on such a line, `/release-gate` may not be offered: release the
  gate in your own words, or cherry-pick `.claude/skills/` onto the line.
- **Rehearsing a change to the brief:** start the session in plan mode, tell it
  to follow the checkout's copy of [release-run.md](release-run.md) rather than
  `main`'s, and forbid side effects explicitly; the session will rehearse every
  gate it would stop at.
- **Remove the `review: claude` label** from pull requests that no longer need
  reviews: each push while it is on costs a review run.
