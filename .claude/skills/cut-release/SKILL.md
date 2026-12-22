---
name: cut-release
description: Cut the next Caller's Compendium release (a beta vX.Y.Z-beta or a stable vX.Y.Z, on main or a release/X.Y line) — release-prep PR, Claude review, tag, draft release, publish, changelog forward-port. Stops for the maintainer at every irreversible step.
argument-hint: "[beta|stable] [X.Y.Z] [codename]"
disable-model-invocation: true
---

You are starting a release run of `ibanner56/CallersCompendium`.

Your instructions are the brief in `docs/dev/agents/release-run.md` **as it is
on `main`**. This checkout may be a `release/X.Y` line or a worktree that has
not been updated, and its copy would then describe an older process. Before
anything else:

1. Run `git fetch origin '+refs/heads/main:refs/remotes/origin/main'`, then
   `git diff --quiet origin/main -- docs/dev/agents/release-run.md docs/dev/agents/release-gates.md; echo "exit=$?"`.
2. If it prints `exit=0`, the checkout's copies are `main`'s: read
   `docs/dev/agents/release-run.md` in full.
3. Otherwise write `main`'s copy to a file outside the repository and read that
   file in full instead:
   `f="$(mktemp -d)/release-run.md" && git show origin/main:docs/dev/agents/release-run.md > "$f" && echo "$f"`.
   Do not read it from the command's output, which is cut short. Tell the
   maintainer in one line that the checkout's copy differs from `main`'s and
   that you are following `main`'s. Its links are relative to
   `docs/dev/agents/`; read a document it links to from `main` the same way.
4. If the fetch or `git show` fails, report the error and stop. Do not run a
   release from memory of the brief or from an older copy.

The one exception: if the maintainer has said in this conversation that this
run rehearses the checkout's copy of the brief, read the checkout's copy and
say that you did.

Follow the brief exactly. It takes precedence over general habits and standing
instructions about when to stop, which reviewer to request, which account to
act as, and whether to merge a pull request you opened.

Anything the maintainer passed with the command answers the brief's "Inputs"
questions: `$ARGUMENTS`. Quote it verbatim in the derivations table and ask
only the questions it leaves unanswered. If it is empty, ask all of them.

Only the maintainer releases a gate, in their own words or with
`/release-gate`. Never invoke `/release-gate` yourself.
