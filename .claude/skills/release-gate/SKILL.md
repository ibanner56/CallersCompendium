---
name: release-gate
description: Maintainer-only. Releases exactly one gate of an in-progress /cut-release run (merge, tag, publish, retag) or asks for store notes. With no argument, reports where the run stands and offers the next gate; `help` prints usage.
argument-hint: "[help | merge | tag | publish | retag | store-notes [baseline]]"
disable-model-invocation: true
---

The maintainer has invoked `/release-gate $ARGUMENTS`.

What that authorizes is defined in `docs/dev/agents/release-gates.md` **as it
is on `main`**. During a release this checkout is often a branch cut from a
`release/X.Y` line, whose copy would describe an older process. Before
anything else:

1. Run `git fetch origin '+refs/heads/main:refs/remotes/origin/main'`, then
   `git diff --quiet origin/main -- docs/dev/agents/release-gates.md; echo "exit=$?"`.
2. If it prints `exit=0`, the checkout's copy is `main`'s: read
   `docs/dev/agents/release-gates.md` in full.
3. Otherwise write `main`'s copy to a file outside the repository and read that
   file in full instead:
   `f="$(mktemp -d)/release-gates.md" && git show origin/main:docs/dev/agents/release-gates.md > "$f" && echo "$f"`.
   Do not read it from the command's output, which is cut short. Its links are
   relative to `docs/dev/agents/`; read a document it links to from `main` the
   same way.
4. If the fetch or `git show` fails, report the error and stop. Release nothing
   from memory of an earlier read or from an older copy.

The one exception: if the maintainer has said in this conversation that this
run rehearses the checkout's copy, read the checkout's copy and say that you
did.

Then do what its "Acting on an invocation" section says for these arguments:
`$ARGUMENTS`. This invocation authorizes at most the one gate that section
names for them, and nothing past it.
