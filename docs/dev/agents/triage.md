# Triaging an issue

Load this chapter when triaging or scoping an issue.

A report is a hypothesis. The job is to establish what is true, not to restate
the report in more words.

- **Verify the report's own evidence before scoping the work.** A cited example
  frequently disproves the claim it was offered for, or turns out to be a
  different defect than the one described. Check it first; a fix scoped around a
  wrong example fixes nothing.
- **Check whether it is already fixed but unreleased.** `git tag --contains
  <fix-sha>` lists the releases that carry it; a cherry-pick onto a
  `release/X.Y` line is another commit, whose message names the fix's SHA. A
  user on the last build reports things `main` resolved weeks ago, and that
  reads as a live defect until someone looks.
- **Say whether it is live or latent, and why.** "Reachable today by ordinary
  use" and "unreachable because an unrelated guard happens to hold" are different
  issues with different priorities. When a hazard is closed only incidentally,
  say which incidental fact closes it — that is the thing that will change.
- **Check the defaults before blaming configuration.** A setting only explains a
  report if the reporter plausibly had it set. Read the shipped default rather
  than assuming the one that fits the theory.
- **Name the in-repo precedent.** Most gaps here have a sibling that already
  does the thing correctly. Pointing at it is worth more than a design
  description: it fixes the shape, and it stops the second implementation
  diverging from the first.
- **Ask whether it is one site or a class.** Grep for siblings before writing the
  acceptance criteria. Shared widgets and duplicated walks mean a report about
  one screen is often a defect in three.
- **Separate display from canonical.** A rendering change is cheap. Putting the
  same value into canonical text changes FTS, dedupe and the derived projection,
  and therefore means a taxonomy bump, a migration and a derived rebuild. Decide
  which is being asked for before estimating anything.
- **Structured and free-text search are different capabilities.** A structured
  param is filterable the moment it exists; it is findable by typing its words
  into search only if it reaches canonical text. An issue asking for "searchable"
  needs to say which.
- **Re-check the issue's own cross-references.** Bodies cite sibling issues as
  open, closed or blocking, and those claims age badly — including within a
  single working session. Verify before relying on one, and correct it in place
  when it has moved.
- **Do not fold a report into a root cause that only explains part of it.** When
  a single mechanism accounts for two of three symptoms, say so and leave the
  third open. A tidy story that covers most of the evidence is how the remaining
  defect gets closed unfixed.
- **Retitle when the title misroutes.** A title describing a feature that
  already ships, or a symptom whose cause turned out to be elsewhere, will be
  triaged on its title by whoever reads it next.
- **Enrich in place; do not append corrections.** A ticket is read top to bottom
  as a spec. A superseded ruling sitting above the current one is how an
  implementer picks up the wrong decision — edit the comment and leave a visible
  note that it changed.
- **Record the rejected alternative and why it was rejected.** The decision is
  the cheap half; the reasoning is what stops it being relitigated, or silently
  reintroduced by a later change that looks unrelated.

## Ask Claude for a proposal

Put the `review: claude` label on an issue, and
[`claude-issue-triage.yml`](../../../.github/workflows/claude-issue-triage.yml)
has a Sonnet session triage it by the
[issue-triage skill](../../../.github/skills/issue-triage/SKILL.md). The result
is one comment: the labels, title and comment it proposes, its questions for the
maintainer, and the analysis, folded. Nothing else changes until someone replies
with a new comment that starts with `/triage`:

| Reply | Effect |
| --- | --- |
| `/triage apply` | Applies the latest proposal exactly as it reads |
| `/triage 1 a, 2 b` | Answers the questions, or says what to change; a revised proposal follows |
| `/triage apply 1 a, 2 b` | Answers, then applies the result unseen. If a question is still open, it posts the revised proposal instead |
| `/triage` | Starts over, for example after the reporter added something |

Applying sets the labels and title, posts the comment, and takes
`review: claude` off, so an issue that still has the label has a triage waiting.
It then deletes the proposals and the `/triage` replies, leaving the approved
comment as the record; that comment links the workflow run, whose summary keeps
a copy for as long as GitHub keeps the run (if it was re-run, look at each
attempt). Other comments stay, so put anything
worth keeping on the issue in one that does not start with `/triage`. To drop a
proposal, remove the label; its comments stay until the next triage is applied.
It never closes an issue.

- **Who.** Only a person with write or admin access can start a run, by label or
  by reply: the rule for [PR reviews](code-review.md#requesting-a-claude-review).
  Anyone else's label fails the run, and their reply is ignored or fails it.
- **It is public** until it is applied. The proposal and its questions are a
  comment on the issue, the reporter is notified, and deleting it does not recall
  the email. For a triage you want to discuss in private, use
  the same skill in a session of your own.
- **Applying with a question open** is allowed: the issue becomes
  `status: blocked`, and the comment names the question.
- **It refuses rather than guess** if the labels or title changed in a way that
  conflicts with the proposal, if a newer proposal arrived after the reply, if an
  earlier answer never made it into the proposal, or if the proposal comment was edited by hand (the edit would not be applied).
- **A reply sent while a triage is being applied** comes too late to change it.
  It stays on the issue with a notice, except that a second `/triage apply` is
  just deleted.
- **A failed run** changes nothing unless it failed while applying. Re-run
  its failed jobs; that is safe after a partial apply too.
- **The session cannot write.** Anyone can write an issue, so the model gets a
  read-only token, no shell and no network, and returns JSON.
  [`claude_issue_triage.py`](../../../tools/ci/claude_issue_triage.py) checks
  that and does the writing in a separate job.

## Leave the issue cheaper to implement than you found it

An issue that names the files to touch, the docs to update, and the acceptance
criteria costs the implementing session far less than one that does not — the
alternative is rediscovering, turn by turn, scope the triager already knew. See
[session-cost.md](session-cost.md#scope-before-dispatch).
