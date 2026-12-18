# Requesting and reading a review

Load this chapter when you are requesting a review, reading one, or answering
findings. The mechanical parts are automated by
[`tools/ci/check_pr_review_gates.py`](../../../tools/ci/check_pr_review_gates.py);
read it here when you need the reasoning or are working by hand.

## Choosing a reviewer

PRs are reviewed by Claude by default. The workflow reviews only PRs carrying
the `review: claude` label, so apply it to request a review (see
[Requesting a Claude review](#requesting-a-claude-review)). Copilot is still
available and needs no setup.

The merge gate reads one reviewer's reviews, and a review by the other does not
count. It defaults to Claude. If you asked Copilot instead, say so:

```sh
python3 tools/ci/check_pr_review_gates.py all <PR> --reviewer copilot --closes <ISSUE>...
```

## Requesting a Copilot review

Request Copilot as a reviewer by its **bot login**, not the display name:

```sh
gh api --method POST \
  repos/<owner>/<repo>/pulls/<PR_NUMBER>/requested_reviewers \
  -f "reviewers[]=copilot-pull-request-reviewer[bot]"
```

Using `reviewers[]=Copilot` (the display name) returns HTTP 201 **but silently
no-ops** — the reviewer is dropped, `requested_reviewers` stays empty, and no
review is ever created. Always verify the request actually attached:

- the POST response's `.requested_reviewers[].login` is `Copilot`, and
- the PR timeline shows a `review_requested` -> Copilot event
  (`gh api repos/<owner>/<repo>/issues/<PR_NUMBER>/timeline`).

Note: the Copilot reviewer is a bot, so it appears under
`requested_reviewers.users` with `"type": "Bot"`; an empty `.users` after a
request means the request did not attach (usually the wrong slug or a
review-concurrency cap — retry once the cap frees).

## Reading a Copilot review

Read the review **body**, not just the inline threads. Copilot can report
"reviewed N of N files and generated no new comments", leave `reviewThreads` at
zero unresolved, and still have findings — collapsed into a block in the body:

```
<details><summary>Suppressed comments (N)</summary>
```

`gh pr view`, the inline comment count, and thread state all read zero while
these exist, so a thread-state-only check will never surface them:

```sh
gh api --paginate repos/<owner>/<repo>/pulls/<N>/reviews -q '.[].body'
```

`--paginate` matters: without it you get only the first page of reviews (30 by
default), so on a PR with several review rounds the older bodies — and any
suppressed sections in them — are silently omitted.

**Re-check the body every round, not once.** Suppressed findings accumulate
independently each round — a review that says "generated no new comments" in
round N can still contain a `Suppressed comments` block. See
[incidents.md](incidents.md#842-suppressed-findings-accumulate-every-round).

**`GET /pulls/<N>/comments` is blind to suppressed findings by construction.**
Thread state, unresolved count, and comment count are all blind to them — the
review **body** is their only surface.

**The reviewer's login differs by endpoint.** `/pulls/<N>/reviews` records the
author as `copilot-pull-request-reviewer[bot]`; `/pulls/<N>/comments` records it
as `Copilot`. Verified against this repository:

```sh
gh api repos/ibanner56/CallersCompendium/pulls/900/reviews -q '[.[].user.login]|unique'
# -> ["copilot-pull-request-reviewer[bot]","ibanner56"]
gh api repos/ibanner56/CallersCompendium/pulls/900/comments -q '[.[].user.login]|unique'
# -> ["Copilot","ibanner56"]
```

Carrying the `/reviews` filter to `/comments` without adjusting the login yields
a **silent zero**, which reads as "no inline findings" rather than "filter
matched nothing". A surprising zero is evidence about your query before it is
evidence about the world. See
[incidents.md](incidents.md#the-mismatched-reviewer-login-filter).

## Requesting a Claude review

Apply the label. The label is the request, and whoever applies it needs write
access to the repository: the workflow's actor check rejects any other actor,
so triage access, which is enough to label a PR, is not enough to start a
round. That check mirrors the action's own (write or admin access, on a human
`User` account) and runs before either Claude credential is used, so a refused
run costs nothing. If it cannot read the actor's permission after three tries,
it fails the job the same way:

```sh
gh pr edit <PR_NUMBER> --add-label "review: claude"
```

[`claude-code-review.yml`](../../../.github/workflows/claude-code-review.yml)
then reviews the head. It **reviews again on every push by a human** while the
label stays on, so freshness takes care of itself. A push by a non-human actor,
such as Copilot, fails the actor check: no round runs, the
`claude-review` check on that head goes red (so `check_pr_review_gates.py ci`
fails on it), and the head has no Claude review. Have someone with write access
remove the label and add it back to start a round on that head. That round
reviews the head, but it runs as a new check suite, so the red run stays in
the gate's view (see [Retrying a failed round](#retrying-a-failed-round)) and
`ci` keeps failing until the next push by a human moves the head. Whether
re-running the red run instead would pass the actor check is
untested. To re-request a review of a head whose last round succeeded, remove
the label and add it back; that adds no red run. To stop further rounds,
remove the label. Each round costs a model run, so remove the label once you
no longer need reviews. A round is billed to the Console API key (the
monthly API credits) when a one-token request shows the key can still be
billed, and to the maintainer's Claude subscription otherwise. When the
API-key run fails, the job looks for a `claude[bot]` review of the head newer
than the round's start: if there is one, the round is done; if not, it runs
again on the subscription. If the job cannot read the PR's reviews at that
point, it runs the fallback anyway, so that head can get two reviews.

A round can also end with Claude finished and no review posted: the model ends
its turn without submitting (#1893 had three such rounds). The job then fails
its `Check that the round posted a review` step, so `claude-review` is red on
that head. The step accepts only a `claude[bot]` review entry of the head newer
than the newest one on the PR when the round started, so a review from an
earlier round on the same head does not count. An inline-thread reply that
`claude.yml` posts during the round also records such an entry, and would pass
the step.

### Retrying a failed round

When a round on the current head failed (no review posted, the action
erroring, or, as on #2222, the maintainer's subscription usage limit cutting
it off, which can now happen only on a round that fell back to the
subscription),
**re-run the failed job; do not remove the label and add it back.** The
reason is how the `ci` gate sees check runs. It reads the head's check runs
from the REST API, whose default `filter=latest` keeps the newest run of each
check name *within one check suite*:

- a **re-run** is a new attempt in the failed run's own suite, so it replaces
  the failed run in the gate's view;
- **removing the label and adding it back** starts a new workflow run, which
  is a new suite, so the failed run stays in view and `ci` fails however the
  new round ends.

Evidence: [incidents.md](incidents.md#2222-a-relabelled-review-left-ci-red).

To re-run:

1. Wait until the failed run has completed; a run still in progress cannot be
   re-run.
2. Find its ID: the `claude-review` check's details link on the PR, or
   `gh run list --workflow claude-code-review.yml --branch <BRANCH>`.
3. Make sure no other round is running on the PR. Every round shares one
   concurrency group with `cancel-in-progress`, so a re-run started during
   another round cancels one of them.
4. `gh run rerun <RUN_ID> --failed` (or *Re-run failed jobs* on the run).
5. When it finishes, run `check_pr_review_gates.py ci <PR>`. If it still
   fails, read the check names it prints.

A re-run is a full round: it costs a model run and posts a fresh verdict,
which can raise new findings that the next push must address.

Re-run only while the head is unchanged. A re-run reuses its original event:
after a newer push it files its review against that run's old head, although
`gh pr diff` gives it the PR's current diff, and it runs even if the label has
since been removed. After a human's newer push there is nothing to retry: the
push starts its own round, and the failed run is on a superseded commit,
which `ci` does not read.

By default the action hides
the model's turns from the log, so a failed round in which Claude ran (one
that posted no review, or where the action failed after Claude ran, at the
80-turn limit for example) uploads its transcript as a
`claude-review-transcript-<attempt>` artifact on the run, kept for 7 days.
Only a round that fails as a whole keeps one: a round whose API-key run
failed but whose subscription fallback posted the review is green and keeps
no transcript, so the API-key run's error is then not kept either. The values of both Claude credentials (the API key and the
subscription token) and anything shaped like an Anthropic or GitHub token are
replaced before upload, but the repository is public, so any signed-in GitHub
user can download it. A round cancelled by a newer push or by the job's
65-minute limit keeps no transcript. One stopped by a review run's 30-minute
limit keeps only a transcript that an earlier, failed API-key run in the same
round left behind.

### What a round posts

Each round submits **one** PR review, using
[`.github/skills/code-review/SKILL.md`](../../../.github/skills/code-review/SKILL.md)
as its checklist and output format. The review's `commit_id` is the head it
reviewed. Findings appear twice: in the body's template and as inline comments
on diff lines. A finding on a line outside the diff appears in the body only,
so it has no inline comment and no thread, and neither `findings` nor
`threads` lists it. What `findings --reviewer claude` does read from the body is
the latest `## Review verdict:` line (entries without one, such as the empty
review entry a reply to an inline thread records, are skipped): it prints it
and fails on anything but `APPROVE`, so neither a body-only blocker nor a nit
whose thread was resolved without a fix can pass the gate. Read the body itself
for the findings. There is no `Suppressed comments` block.

Status label: while `review: claude` is on,
[`claude-review-status.yml`](../../../.github/workflows/claude-review-status.yml)
keeps exactly one traffic-light label on the PR, so the PR list shows the state
without opening anything:

| Label | Color | Meaning |
| --- | --- | --- |
| `claude: reviewing` | gray | a round is requested or running on the current head (set on label, push, ready-for-review, reopen) |
| `claude: approved` | green | verdict `APPROVE`: no findings, no Suspected items, complete Coverage |
| `claude: nits` | yellow | verdict `APPROVE-WITH-NITS`: no blocker, but a minor finding or Suspected item remains |
| `claude: blocked` | red | verdict `BLOCK` |

Only a true `APPROVE` is green. The label is read from the first
`## Review verdict:` line of the `claude[bot]` review whose `commit_id` is the
PR's current head; a review of an older head is ignored, and a review with no
readable verdict clears the label and fails the job rather than leave a stale
color. Removing `review: claude` removes the status label. While the PR
conflicts with its base, GitHub starts no `pull_request` workflow, so a push,
label change, ready-for-review or reopen leaves the label as it was (an
earlier verdict included) until the push that resolves the conflict. It is a display
aid: the merge gate does not read it, so read the review itself
before merging. It is a separate workflow because a PR that edits
`claude-code-review.yml` may change nothing else (see Traps below). The labels
are defined in [`labels.yml`](../../../.github/labels.yml).

A round that does not end in a review leaves `claude: reviewing` standing. The
status workflow sets that label when a round is requested and changes it only
when `claude[bot]` submits a review of the current head or the `review: claude`
label is removed, so a failed round, one stopped by the job's limits (30
minutes for each review run and 65 for the job, 80 model turns), a push whose
actor check failed and a round that posted no review (see above) all look
"in progress" until someone reads the run.

What a round is given and asked for:

- **The rubric comes from the PR's base commit.** The workflow copies `SKILL.md`,
  `AGENTS.md` and `.github/instructions/*.instructions.md` from the base into the
  job, so a PR cannot loosen the rules it is reviewed under. A PR that edits
  `SKILL.md` is reviewed under the old rubric; the new one applies from the next
  PR. Separately, the action itself replaces a set of config paths in the
  review checkout with the base branch's copy on every pull request
  (`SENSITIVE_PATHS` in its `restore-config.ts`; `.claude/` and `CLAUDE.md`
  for a long time, `AGENTS.md` from `anthropics/claude-code-action` 1.0.277;
  from 1.0.279 it may use the default branch instead when the PR's author is
  not confirmed to have write access), and keeps the PR's copies under
  `.claude-pr/`. So the checkout's `AGENTS.md` is the base copy, not the
  PR's; the review reads a PR's edit to it from the diff or `.claude-pr/`.
  `claude.yml` runs the same action, so an `@claude` run on a PR that edits
  `AGENTS.md` starts from the base copy too: a commit it makes with
  `git add -A` can undo the PR's edit to that file.
- **It sees earlier rounds.** The job is handed the previous Claude reviews, the
  inline comments with their replies, and the diff since the last reviewed
  commit. Only Claude's comments and those of repository owners, members and
  collaborators are included, since this text reaches a model that can post the
  review. It should not repeat a fixed finding or drop an unfixed one, and it
  looks hardest at the lines you changed in response.
- **It reads the claim.** The PR title and description, and the issues the PR
  closes. The job fetches the title and description itself, without the PR's
  comments, into `.claude-review/context/pr-description.json` (body capped at
  20000 characters; a file saying `unavailable` means the read failed, and
  `Coverage` says so). The review cannot run `gh pr view` or `gh issue view`,
  which can print comments from any account. That rests on the tool list being
  strict, which it is only because the workflow passes
  `--permission-mode default` (see [The tool boundary](#the-tool-boundary)).
  The job also fetches the issues
  the PR closes, through `closingIssuesReferences`, into
  `.claude-review/context/closing-issues.jsonl`. The same author filter applies
  as for inline comments: an issue's title and body (body capped at 8000
  characters) are included only for an issue of this repository whose author is
  an owner, member or collaborator.
  Any other closed issue, whether an outsider's or from another repository, is
  listed without text, and the review lists it in `Coverage` as a closed issue it
  was not given. Issue comments are never included. If the query fails, or the PR
  closes more than 50 issues, the file says the list is incomplete and `Coverage`
  says so. So put the acceptance criteria a reviewer must hold the change to in
  the PR description, not only in an issue whose text would be withheld.
- **Two tiers.** *Findings* carry an input, a path and a wrong result, and decide
  the verdict. *Suspected* items hinge on one fact the job could not read from the
  code (a value set elsewhere, data in an existing database); they are written as
  "Fails if X", never make the verdict `BLOCK` (they can keep it from being a
  clean `APPROVE`), and want a one-line confirm or dismiss.
  They are inline comments like any finding, so `gate threads` counts them.
  `findings` prints the first 160 characters of each comment with newlines
  collapsed, so the rubric leads each comment with the ID, severity and title.
  For a Claude review it passes only when the latest verdict is `APPROVE`; for
  Copilot it is informational and always passes.
  The job cannot run tests or scripts (the same strict list), so it never
  reports that something is
  merely unverified, and the workflow (not the rubric) leaves out the template's
  "Verification the author still owes" checklist. CI runs the preflight gates,
  its first item, but nothing in CI or the merge gate reads the other two (a new
  guard test proven red before green, docs updated in the PR): those stay the
  author's, and a Claude review does not check them.
- **A nit blocks the merge until a round drops it.** A minor finding or a
  Suspected item makes the verdict `APPROVE-WITH-NITS`, and `findings` fails on
  it. Resolving the thread does not clear the item: on #2196 and #2192 the
  author replied "Dismissed", resolved the thread and merged, with the verdict
  still `APPROVE-WITH-NITS` on the merged head. Clear each item one of two ways:
  - **Fix it.** The push starts a new round, which does not re-raise a finding
    the head fixed.
  - **Dispute it**, with evidence on its thread (what you ran or read, not what
    you assume), then re-request the review on the same head by removing
    `review: claude` and adding it back. The next round reads the reply and
    re-judges the item: it drops it, or says what the reply missed. If that
    round fails rather than posting a verdict, retry it by re-running its job,
    not by relabelling again
    ([Retrying a failed round](#retrying-a-failed-round)).

  Resolve each thread once its item is fixed or dropped; `threads` still
  requires that.

  If the next round upholds an item you still believe is wrong, **the
  maintainer decides**; do not keep re-running the review in the hope that the
  item goes away. Put the item, your evidence and the reviewer's re-judgment to
  the maintainer in your session, not on the PR: agents post under the
  maintainer's GitHub account, so a comment there cannot show who ruled.
  - **The maintainer sides with the reviewer:** fix the item.
  - **The maintainer sides with you:** post the ruling on the item's thread,
    saying the maintainer made it, and resolve the thread. Then hand the PR
    back: the maintainer merges it by hand. `findings` still fails on the
    `APPROVE-WITH-NITS`, so neither enable auto-merge nor merge it yourself.
- **A `Coverage` section** lists every changed file and the disposition of each
  hazard class. `APPROVE` requires it to be complete, so an `APPROVE` over a
  thin `Coverage` is a reason to distrust the review, not to merge. The merge
  gate does not read `Coverage`, and reads the verdict only to fail on anything
  but `APPROVE`: an `APPROVE` is printed, not trusted, and a PR
  where no Claude entry carries a verdict line is printed as such without
  failing, since `claude.yml` also
  posts as `claude[bot]`.

Traps:

- **A green `claude-review` check does not prove a review happened.** The
  action skips itself, and still reports success, when the workflow file
  differs from `main`'s copy. So a PR that edits `claude-code-review.yml` is
  never reviewed by it (observed on #1736). The job's `Check that the round
  posted a review` step does not run then, because Claude did not. Otherwise a
  round in which Claude finished goes red unless a new `claude[bot]` review
  entry of the head appeared. The review entry is the evidence;
  `check_pr_review_gates.py review <N> --reviewer claude` reads that entry, not
  the check.
- **A PR that changes `claude-code-review.yml` may change nothing else.**
  Claude refuses to review such a PR, so CI's `Claude workflow isolation` job,
  which `Merge gate` requires, fails if any other file is in it. That keeps the
  unreviewable part of a change to the workflow file itself. Put everything
  else in a separate PR. `claude.yml` is not covered: the action checks only
  the workflow that invoked it, so a PR that edits `claude.yml` is still
  reviewed
  ([`check_claude_workflow_isolation.py`](../../../tools/ci/check_claude_workflow_isolation.py)).
  The one exception is a bump of `anthropics/claude-code-action`, which both
  workflows pin: when the review workflow's whole change moves that pin to one
  commit, `claude.yml` may ride along if its only change moves its own pin to
  the same commit. Dependabot opens
  such a bump as a PR of its own (`exclude-patterns` in
  [`dependabot.yml`](../../../.github/dependabot.yml)), so it passes the gate;
  like any change to the review workflow it gets no Claude review, so read it
  yourself before merging. Read the upstream release notes for every version
  in the range, not Dependabot's excerpt in the PR body, which it truncates:
  #2551's excerpt stopped before the 1.0.277 note (base `AGENTS.md`),
  and check each breaking note against this workflow's `claude_args`.
- **Draft PRs and fork PRs are skipped.** Fork runs receive no secrets. For a
  draft, mark it ready (`ready_for_review` starts a round).
- **The login is `claude[bot]` on both `/reviews` and `/comments`**, unlike
  Copilot's two. Verified against this repository on #1738:

  ```sh
  gh api repos/ibanner56/CallersCompendium/pulls/1738/reviews -q '[.[].user.login]|unique'
  # -> ["claude[bot]"]
  gh api repos/ibanner56/CallersCompendium/pulls/1738/comments -q '[.[].user.login]|unique'
  # -> ["claude[bot]"]
  ```

  GraphQL (`reviewThreads`) reports the same author as `claude`,
  without the suffix; the gate script reads only the REST endpoints.

- **`@claude` in a comment is not a review request.**
  [`claude.yml`](../../../.github/workflows/claude.yml) answers mentions as a
  general assistant. Its output does not follow the review format, and it does
  not run once per round.
- **Only a repository insider's `@claude` starts a run.** The job's `if:`
  schedules it only when the author of the comment, review or issue is an
  `OWNER`, `MEMBER` or `COLLABORATOR`; anyone else's mention shows a skipped
  job. The action refuses a non-write actor itself, but only after the runner
  has started and the action has exchanged its OIDC token for a write-scoped
  app token, so the gate keeps outsiders from costing either. It is a
  scheduling gate, not a sandbox: an insider's mention on an outsider's issue
  or PR still gives the model that thread to read.

### The tool boundary

The review job passes `--allowedTools` with only `Read`, `Glob`, `Grep`,
`Edit(/.claude-review/out/**)`, `gh pr diff` and the one `gh api` call that
posts the review (allow
rules in the base branch's `.claude/settings.json` are added to it; today they
name only GitHub MCP tools, which the review has no server for). From
`anthropics/claude-code-action` 1.0.273, the action starts its sessions in
**auto mode**, where a safety review may let through a tool call that no allow
rule covers, unless an input keeps the earlier default:
`allowed_non_write_users`, `allowed_bots`, a custom `ANTHROPIC_BASE_URL`,
`path_to_claude_code_executable`, or a `settings` input that is a file path or
picks another mode. So the list on its own is not a boundary (the action's `src/modes/permission-mode.ts` and
its `docs/security.md`, "Auto mode is a review, not a boundary"). The review
workflow therefore also passes `--permission-mode default`. The action
places the workflow's `claude_args` after its own, so that mode wins, and in
it a call outside the list is denied, because a workflow has no one to
approve it. Without that flag the list is advisory again. `claude.yml` sets no
permission mode, so `@claude` runs in auto mode (or `acceptEdits` where auto
mode is unavailable).

File writes are confined the same way. The review writes its JSON under
`.claude-review/out/` and can write nowhere else: Claude Code matches Write
calls against `Edit(...)` rules, and a leading `/` anchors the path at the
checkout. A bare `Write` rule would let the session write outside the
checkout, including the action's own code on the runner, which a fallback run
on the subscription would then execute, and files that later steps load, such
as the Python start-up files the transcript-redaction step would read without
its `-I` flag, all with the Claude credentials in their environment.

## Answering findings

- **Batch the round.** Fix everything from one review round in a single push
  rather than pushing per comment. Each push can start another round, and each
  round re-reads the diff and re-pays the resident prompt, so per-comment pushes
  multiply the most expensive part of the cycle.
- **Read findings through the script, not raw JSON.** `check_pr_review_gates.py
  findings <N>` (add `--reviewer copilot` for a Copilot review) prints one line
  per finding — with Claude's latest verdict, or for Copilot including the
  suppressed block — instead of pages of paginated review JSON.
- **Reply after the fix is pushed**, so the reply and the corrected code are
  visible together. Note that replies are recorded as review entries, which is
  why review-freshness must be filtered by reviewer identity
  ([merging.md](merging.md)).
