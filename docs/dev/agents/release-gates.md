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

In the commands, `<TAG>`, `<PR>`, `<SHA>`, `<CODENAME>`, `<RUN_ID>` and
`<LINE>` stand for the run's own derived values. `<LINE>` is the release's
line: `main` for a minor's first beta, `release/X.Y` for a stable promotion, a
re-soak beta or a patch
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
`publish` might arrive before the tag is pushed.

## Help

```
/release-gate                 Report where the release stands and offer the next gate.
                              Nothing is released until you reply "yes".
/release-gate help            Show this help.
/release-gate merge           Gate 1: squash-merge the release-prep PR into its line,
                              then create and verify the LOCAL annotated tag. Stops
                              before pushing it.
/release-gate tag             Gate 2: push the tag and find the release run. For a
                              minor's first beta, also create its release/X.Y line at
                              the tagged commit once meta is green. Reports the
                              release-signing approval and watches to the draft.
                              Stops before publishing.
/release-gate publish         Gate 3: publish the draft release, then report the
                              release-manifest / release-publication approvals and
                              verify Pages after you approve them. For a release
                              tagged on a release/X.Y line, opens the changelog
                              forward-port PR into main.
/release-gate retag           Recovery: delete and re-push a bad remote tag. Only
                              while the draft is unpublished and nothing has been
                              uploaded to a store.
/release-gate store-notes [baseline]
                              Google Play + TestFlight notes since [baseline], e.g.
                              v0.7.0-beta. Asks for the baseline if omitted.

Environment approvals (release-signing, release-server, release-publication,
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
   - the local tag: `git rev-list -n1 <TAG>` and
     `git for-each-ref --format='%(contents)' refs/tags/<TAG>`;
   - the remote tag: `git ls-remote --tags origin <TAG>`;
   - for a minor's first beta, its line:
     `git ls-remote --heads origin release/X.Y`;
   - the release run:
     `gh run list --workflow release.yml --limit 3 --json databaseId,status,conclusion,headSha`,
     then
     `gh run view <RUN_ID> --json jobs --jq '.jobs[] | {name,status,conclusion}'`;
   - the release: `gh release view <TAG> --json isDraft,isPrerelease,name,assets`.

   If this conversation has no release run, find the newest one with
   `gh pr list --state all --search "docs(release): prepare in:title" --limit 3 --json number,title,state,baseRefName`
   and say that you inferred it.
2. Report the state in a few lines, quoting the outputs that decide it.
3. Name the next gate using this table, taking the first row that matches:

   | state | next gate |
   |---|---|
   | release pull request open, every check finished, a Claude review on the head | `merge` |
   | pull request merged, local tag verified, tag not on the remote | `tag` |
   | a minor's first beta: tag pushed, `meta` green, its line not on the remote | `tag` (only its line step is left) |
   | tag pushed, draft exists, `build`, `publish_draft`, `verify` and `deploy_server` green | `publish` |
   | release published | none; mention `store-notes`, and the forward-port pull request if the tag is on a `release/X.Y` line and `main` lacks its changelog section |

   If the state is anywhere else, there is no gate to offer: say what is being
   waited on and stop. Examples: checks or the review still pending, the run
   waiting for an environment approval, a job red, the tag missing or wrong. If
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

Before merging, re-run and paste:

```
python3 tools/ci/check_pr_review_gates.py all <PR> --reviewer claude --closes
gh pr view <PR> --json headRefOid,baseRefName,mergeable,labels,author --jq '{head: .headRefOid, base: .baseRefName, mergeable, labels: [.labels[].name], author: .author.login}'
```

`base` must be <LINE>. If the gate fails for a reason you have not already
reported to me, or the head moved since the last Claude review, stop and tell
me. Otherwise merge with squash (the only method this repo allows):

```
gh pr merge <PR> --squash
```

Then re-derive the tag target. The squash creates a new commit, which is
neither the pull request's head nor any SHA you resolved earlier:

```
git fetch origin <LINE>
git rev-parse origin/<LINE>
git log -1 --format=%s origin/<LINE>
```

The subject must begin `docs(release): prepare <TAG>`. If the tip of the line
is some other commit, something merged after the preparation: stop and tell me.

Create the annotated tag locally on exactly that SHA:

```
printf 'Release %s\n\nRelease codename: %s\n' "<TAG>" "<CODENAME>" | git tag -a "<TAG>" "<MERGE_SHA>" -F -
git rev-list -n1 <TAG>
git for-each-ref --format='%(contents)' refs/tags/<TAG>
python3 tools/release/release_lines.py check --tag <TAG> --commit "$(git rev-parse '<TAG>^{commit}')"
```

If I gave you `Not carried:` exemptions for this release, add each on its own
line after the codename line, in my words. The first command's SHA must be the
merge SHA; the tag message must contain exactly one
`Release codename: <CODENAME>` line; and the line check must pass. It is the
check the release run's `meta` job makes, and a refusal now costs nothing
because the tag is still local: report it and stop.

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
git rev-parse origin/<LINE>
git rev-list -n1 <TAG>
git ls-remote --tags origin <TAG>
python3 tools/release/release_lines.py check --tag <TAG> --commit "$(git rev-parse '<TAG>^{commit}')"
```

The first two SHAs must match each other and `<SHA>`, `ls-remote` must print
nothing (the tag is not on the remote yet), and the line check must pass. If
anything differs, stop and tell me; do not retag, move, or force anything.

Resuming an interrupted gate: if `ls-remote` already shows the tag, and its
commit and message are the ones you verified, this gate pushed it before. Do
not push again; carry on from finding the run.

Then push the tag alone, not `--tags`, nothing else:

```
git push origin <TAG>
```

If the push is rejected, report the exact error and stop.

Then find the run and confirm it is for this commit:

```
gh run list --workflow release.yml --limit 3 --json databaseId,status,conclusion,headSha,event
```

`Resolve release metadata` (`meta`) runs first. If it fails, nothing was built:
report its refusal verbatim and stop. Replacing the tag is a separate gate.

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
watch the run in the background (`gh run watch <RUN_ID> --exit-status`). A
nonzero exit may only mean a later job (`Deploy Athenaeum server`,
`Publish mobile artifacts`, `Publish update manifest to Pages`) is waiting for
its own approval, so check the jobs before calling it a failure:

```
gh run view <RUN_ID> --json jobs --jq '.jobs[] | {name,status,conclusion}'
```

A red or unexpectedly skipped build, signing, `Create draft release` or
`Verify artifact provenance` job is a failure: re-run failed jobs once
(`gh run rerun <RUN_ID> --failed`) and treat it as real only if it reproduces.
Do not change code, config or the tag to fix a build without asking me.

Once the draft exists, `Deploy Athenaeum server` waits for the
**`release-server`** approval. Tell me it is waiting; do not approve it. After
I approve, confirm it goes green: it must be green before the draft is
published ([../releasing.md](../releasing.md#cutting-a-release) steps 8–9). If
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
`release-publication` (it needs `verify` and `deploy_server`). Do not publish
the draft or touch Pages.

## Gate 3: publish the draft release

First echo back the tag, codename, line, pull request number, and the tag's
commit SHA you are working with, so I can check them against mine.

Authorized: publish the draft for <TAG>. This is the last gate.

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
still waiting or red, stop and tell me rather than publishing. Do not wait for
`pages`: it cannot pass until the release is public.

For a minor's first beta, also confirm its line exists at the tagged commit
(`git ls-remote --heads origin release/X.Y` against
`git rev-parse '<TAG>^{commit}'`). If it is missing or elsewhere, stop and tell
me: the tag gate creates it, and every later release of the minor is refused
without it.

If all of that holds:

```
gh release edit <TAG> --draft=false
```

Confirm `isDraft` is now `false` and give me the release URL. Then tell me
which approvals are waiting: `release-manifest` (Pages) and, for the mobile
upload, `release-publication` (the stores, irreversible). Do not approve them.
After I approve and Pages runs, fetch each refreshed channel manifest and its
signature with `curl -fsSL`, check the manifest is JSON beginning with `{` (not
redirect HTML), that it names this release's version, and that the signature
is non-empty, and report Pages status separately.

If <TAG> is on a `release/X.Y` line, open the pull request that forward-ports
its changelog to `main`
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
`/release-gate retag`, authorizes it; "fix it" does not.) Delete it and push a
corrected annotated tag at <SHA>, with exactly one
`Release codename: <CODENAME>` line. Nothing else.

First show me:

- the current remote tag target (`git ls-remote --tags origin <TAG>`);
- the commit and annotation you will push, and that
  `python3 tools/release/release_lines.py check --tag <TAG> --commit <SHA>`
  passes for it;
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

Cancel nothing and delete no release unless I say so. Then:

```
git push origin :refs/tags/<TAG>
git tag -d <TAG>
printf 'Release %s\n\nRelease codename: %s\n' "<TAG>" "<CODENAME>" | git tag -a "<TAG>" "<SHA>" -F -
git rev-list -n1 <TAG>
git for-each-ref --format='%(contents)' refs/tags/<TAG>
git push origin <TAG>
```

Then continue as after Gate 2 (find the new run, report `release-signing`,
watch, stop at the draft). The publish gate still stands.

## Follow-up: store notes

Give me store notes for this release. Baseline: the last version uploaded to
the stores is the one I named (if I named none, ask me; do not assume the
previous tag). Map the baseline tag to its bare `## [X.Y.Z]` heading; cover
only the published app CHANGELOG sections after it, through this release, as
they are on this release's line. A shared beta/stable section counts once.
Format exactly like this:

````
I treated `<baseline>` as the baseline, so these cover the changes in `<versions>`.

**Google Play — What's new**

```text
<one paragraph, plain text, under 500 characters>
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
  whatever the check says.
- **Before Gate 2:** local tag SHA == `origin/<LINE>` == the merge commit; the
  annotation has exactly one codename line; `git ls-remote --tags origin <TAG>`
  is empty; `release_lines.py check` passes on the local tag.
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
- **Rehearsing a change to the brief:** start the session in plan mode, tell it
  to follow the checkout's copy of [release-run.md](release-run.md) rather than
  `main`'s, and forbid side effects explicitly; the session will rehearse every
  gate it would stop at.
- **Remove the `review: claude` label** from pull requests that no longer need
  reviews: each push while it is on costs a review run.
