#!/usr/bin/env python3
"""Generate the DRAFT GitHub Release body from ``app/CHANGELOG.md``.

The release pipeline (``.github/workflows/release.yml``) used to write a static,
generic notes blurb via a heredoc. This tool replaces that: it extracts the
``## [x.y.z]`` section for the release version out of the in-repo CHANGELOG and
emits it as the release-notes body, so every release gets meaningful notes that
are maintained alongside the code (ADR-002 / Keep a Changelog).

Behaviour:

* Selected releases are exactly stable ``vX.Y.Z`` or bare beta ``vX.Y.Z-beta``.
  Both use the shared CHANGELOG heading ``## [X.Y.Z]``.
* For a bare beta (``--channel beta``) a clear **Beta / pre-release** banner is
  prepended so ``-beta`` never produces misleading stable wording.
* A short footer is always appended: it states the per-platform signing
  posture and tells users to verify against ``SHA256SUMS``. The Windows and macOS sentences
  are **each conditional on the actual signing outcome** (``--windows-signing`` /
  ``--macos-signing``): Windows is described as **signed via Azure Trusted
  Signing** only when the pipeline actually signed it (the five ``AZURE_*``
  repository variables were configured), and macOS as **Developer ID-signed &
  notarized** only when the Apple secrets were configured (ADR-002 §6). Linux is
  always unsigned. Anything not signed is reported as **unsigned**, so the notes
  never over-claim provenance.
* Every selected release requires its matching CHANGELOG section. ``--check``
  and normal note emission both fail before a draft can be created when it is
  absent.
* A stable release that promotes a re-soak (``vX.Y.1`` after ``vX.Y.1-beta``
  replaced ``vX.Y.0-beta``) is its minor's first stable, so its users never
  saw ``X.Y.0``'s notes. ``--also-version X.Y.W`` (repeatable; release.yml's
  ``meta`` computes the list with ``release_lines.py superseded``) appends each
  such section under its own heading, and ``--check`` requires it too.

This module is intentionally pure-stdlib and Flutter-free (mirroring
``gen_release_metadata.py``) so it stays reviewable and unit-testable.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

# Footer appended to every generated body. The verify/publish reminder
# (``_VERIFY_LINE``) is invariant; the per-platform signing sentence above it is
# built at runtime from the ACTUAL Windows and macOS signing outcomes (see
# ``_signing_line``) so the notes never over-claim provenance. Linux is always
# unsigned. Windows signing is gated on the five ``AZURE_*`` repository variables
# (Azure Trusted Signing) and macOS on the Apple secrets (ADR-002 §6); when a
# leg's credentials are absent it ships UNSIGNED and the footer says exactly that.
_VERIFY_LINE = (
    "Verify downloads against `SHA256SUMS`."
)
_ADR_REF = "see ADR-002 §6"
_CORE = r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)"
_STABLE_VERSION_RE = re.compile(rf"^{_CORE}$")
_BETA_VERSION_RE = re.compile(rf"^{_CORE}-beta$")


def _and_join(items: list[str]) -> str:
    """Join with Oxford-comma ``and`` for the signed-platform clauses."""
    if len(items) == 1:
        return items[0]
    if len(items) == 2:
        return f"{items[0]} and {items[1]}"
    return ", ".join(items[:-1]) + f", and {items[-1]}"


def _signing_line(*, macos_signed: bool, windows_signed: bool) -> str:
    """Per-platform signing sentence, honest about each desktop's outcome.

    Linux desktop artifacts are always unsigned. Windows (Azure Trusted Signing)
    and macOS (Developer ID + notarization) are each conditional on their signing
    credentials being present, so each is reported independently and anything
    unsigned is named as such — the notes never claim a provenance a leg didn't
    actually get.
    """
    unsigned = ["Linux"]
    signed_clauses: list[str] = []
    pending: list[str] = []

    if windows_signed:
        signed_clauses.append("Windows is **signed via Azure Trusted Signing**")
    else:
        unsigned.insert(0, "Windows")
        pending.append(
            "Windows Azure Trusted Signing activates once the Azure signing "
            "variables are configured"
        )

    if macos_signed:
        signed_clauses.append("macOS is **Developer ID-signed & notarized**")
    else:
        unsigned.append("macOS")
        pending.append(
            "macOS Developer ID signing + notarization activates once the "
            "Apple secrets are configured"
        )

    sentence = f"{_and_join(unsigned)} desktop builds are **unsigned**"
    if not signed_clauses:
        sentence += " this release"
    if signed_clauses:
        sentence += "; " + _and_join(signed_clauses)
    if pending:
        sentence += " — " + "; ".join(pending)
    return f"{sentence} ({_ADR_REF})."


def _footer(*, macos_signed: bool, windows_signed: bool) -> str:
    return (
        f"{_signing_line(macos_signed=macos_signed, windows_signed=windows_signed)}"
        f"\n{_VERIFY_LINE}"
    )


def _core_version(version: str) -> str:
    """Return the core of a validated selected release version."""
    return version.removesuffix("-beta")


def validate_release(*, version: str, tag: str, channel: str) -> str:
    """Validate one selected release identity and return its SemVer core."""
    if channel == "stable" and _STABLE_VERSION_RE.fullmatch(version):
        expected_tag = f"v{version}"
    elif channel == "beta" and _BETA_VERSION_RE.fullmatch(version):
        expected_tag = f"v{version}"
    else:
        raise ValueError(
            "release must be stable X.Y.Z/vX.Y.Z or bare beta "
            "X.Y.Z-beta/vX.Y.Z-beta with a valid no-leading-zero core"
        )
    if tag != expected_tag:
        raise ValueError(
            f"tag '{tag}' does not match validated {channel} version '{version}'"
        )
    return _core_version(version)


def _beta_banner(tag: str) -> str:
    return (
        f"> ⚠️ **Beta / pre-release (`beta` channel).** This is a pre-release "
        f"build (`{tag}`) intended for testing and may be unstable; back up "
        f"before upgrading."
    )


def extract_section(changelog: str, core: str) -> str | None:
    """Return the trimmed body of the ``## [core]`` section, or None.

    The heading may be ``## [x.y.z]`` or ``## [x.y.z] - 2026-07-15``. The body
    runs until the next ``##``/``#`` heading or end of file, with surrounding
    blank lines stripped.
    """
    # Match a level-2 heading whose bracketed version equals the core version,
    # optionally followed by a " - <date>" suffix. Anchored per-line.
    heading = re.compile(
        r"^##[ \t]+\[" + re.escape(core) + r"\](?:[ \t]+-.*)?[ \t]*$"
    )
    lines = changelog.splitlines()
    start: int | None = None
    for i, line in enumerate(lines):
        if heading.match(line):
            start = i + 1
            break
    if start is None:
        return None

    body: list[str] = []
    for line in lines[start:]:
        # Any subsequent top-level ("# ") or section ("## ") heading ends it.
        if re.match(r"^#{1,2}[ \t]+\S", line):
            break
        body.append(line)

    # Trim leading/trailing blank lines.
    while body and not body[0].strip():
        body.pop(0)
    while body and not body[-1].strip():
        body.pop()

    return "\n".join(body) if body else None


def check_section(
    *,
    version: str,
    tag: str,
    channel: str,
    changelog_text: str,
) -> tuple[bool, str]:
    """Presence check for the ``meta`` job's fail-fast guard.

    Returns ``(ok, message)``. Every selected release requires the shared
    ``## [x.y.z]`` section before the build matrix runs.
    """
    try:
        core = validate_release(version=version, tag=tag, channel=channel)
    except ValueError as error:
        return False, str(error)
    present = extract_section(changelog_text, core) is not None
    if not present:
        return False, (
            f"no '## [{core}]' section in app/CHANGELOG.md for {channel} release "
            f"{version}; compile its pending changelog fragments into "
            f"'## [{core}] - <date>' (with no version suffix) before tagging."
        )
    return True, f"OK: CHANGELOG has a '## [{core}]' section."


def _validate_also(core: str, channel: str, also: list[str]) -> None:
    """Each ``--also-version`` is a lower version of a stable release's own minor."""
    if also and channel != "stable":
        raise ValueError("--also-version applies only to a stable release")
    major, minor, patch = (int(part) for part in core.split("."))
    for other in also:
        if not _STABLE_VERSION_RE.fullmatch(other):
            raise ValueError(f"--also-version {other!r} is not an X.Y.Z version")
        o_major, o_minor, o_patch = (int(part) for part in other.split("."))
        if (o_major, o_minor) != (major, minor) or o_patch >= patch:
            raise ValueError(
                f"--also-version {other} is not a lower {major}.{minor} version than {core}"
            )


def check_also_sections(
    *, version: str, tag: str, channel: str, changelog_text: str, also: list[str]
) -> tuple[bool, str]:
    """Presence check for ``--also-version`` sections, alongside :func:`check_section`."""
    try:
        core = validate_release(version=version, tag=tag, channel=channel)
        _validate_also(core, channel, also)
    except ValueError as error:
        return False, str(error)
    absent = [other for other in also if extract_section(changelog_text, other) is None]
    if absent:
        return False, (
            f"no '## [{absent[0]}]' section in app/CHANGELOG.md, which {version}'s "
            f"notes must carry: {absent[0]} soaked as a beta and never went stable."
        )
    return True, f"OK: CHANGELOG has {', '.join(f'## [{o}]' for o in also) or 'no extra'} section(s)."


def build_notes(
    *,
    version: str,
    tag: str,
    channel: str,
    changelog_text: str,
    macos_signed: bool = False,
    windows_signed: bool = False,
    also: list[str] | None = None,
) -> tuple[str, bool]:
    """Build the release-notes body.

    ``macos_signed`` / ``windows_signed`` select the footer's per-platform
    signing sentences: each is True only when the pipeline actually signed that
    leg (macOS Developer ID + notarization when the Apple secrets were present;
    Windows Azure Trusted Signing when the five ``AZURE_*`` variables were
    present). Both default to False so the notes never over-claim provenance when
    a signing outcome is unknown.

    ``also`` names the lower ``X.Y.W`` versions whose sections follow, each
    under a heading saying which beta first shipped it (see the module doc).

    Returns ``(body, True)`` after validating the required CHANGELOG section.
    """
    core = validate_release(version=version, tag=tag, channel=channel)
    also = list(also or [])
    _validate_also(core, channel, also)
    section = extract_section(changelog_text, core)
    is_beta = channel == "beta"

    blocks: list[str] = []
    if is_beta:
        blocks.append(_beta_banner(tag))

    if section is None:
        raise ValueError(f"no '## [{core}]' section in app/CHANGELOG.md")
    blocks.append(section)
    for other in also:
        earlier = extract_section(changelog_text, other)
        if earlier is None:
            raise ValueError(f"no '## [{other}]' section in app/CHANGELOG.md")
        blocks.append(f"## Also in {core}: first released in {other}-beta\n\n{earlier}")

    blocks.append("---")
    blocks.append(_footer(macos_signed=macos_signed, windows_signed=windows_signed))

    body = "\n\n".join(blocks).rstrip() + "\n"
    return body, section is not None


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--version",
        required=True,
        help="release version: X.Y.Z or bare beta X.Y.Z-beta",
    )
    ap.add_argument("--tag", required=True, help="git tag, e.g. v0.1.0-beta")
    ap.add_argument("--channel", required=True, choices=["stable", "beta"])
    ap.add_argument(
        "--changelog",
        default="app/CHANGELOG.md",
        type=Path,
        help="path to the CHANGELOG (default: app/CHANGELOG.md)",
    )
    ap.add_argument(
        "--output",
        "-o",
        default=None,
        type=Path,
        help="write the notes to this file (default: stdout)",
    )
    ap.add_argument(
        "--macos-signing",
        choices=["configured", "missing"],
        default="missing",
        help="the macOS signing outcome for this release: 'configured' when the "
        "pipeline Developer ID-signed + notarized the macOS artifacts (Apple "
        "secrets present), else 'missing'. Selects the footer's macOS signing "
        "sentence so the notes never over-claim provenance. Default: missing.",
    )
    ap.add_argument(
        "--windows-signing",
        choices=["configured", "missing"],
        default="missing",
        help="the Windows signing outcome for this release: 'configured' when the "
        "pipeline signed the Windows artifacts via Azure Trusted Signing (the five "
        "AZURE_* repository variables present), else 'missing'. Selects the "
        "footer's Windows signing sentence so the notes never over-claim "
        "provenance. Default: missing.",
    )
    ap.add_argument(
        "--also-version",
        action="append",
        default=[],
        metavar="X.Y.Z",
        help="stable only: also carry this lower X.Y version's section, one a "
        "re-soak superseded before it went stable (repeatable)",
    )
    ap.add_argument(
        "--check",
        action="store_true",
        help="presence-check mode: require the selected release's CHANGELOG "
        "section and emit no notes body.",
    )
    args = ap.parse_args(argv)

    changelog: Path = args.changelog
    if not changelog.is_file():
        raise SystemExit(f"::error::changelog not found: {changelog}")

    changelog_text = changelog.read_text(encoding="utf-8")

    if args.check:
        ok, message = check_section(
            version=args.version,
            tag=args.tag,
            channel=args.channel,
            changelog_text=changelog_text,
        )
        if ok:
            print(message)
            ok, message = check_also_sections(
                version=args.version,
                tag=args.tag,
                channel=args.channel,
                changelog_text=changelog_text,
                also=args.also_version,
            )
        if not ok:
            print(f"::error::{message}", file=sys.stderr)
            return 1
        print(message)
        return 0

    try:
        body, _ = build_notes(
            version=args.version,
            tag=args.tag,
            channel=args.channel,
            changelog_text=changelog_text,
            macos_signed=args.macos_signing == "configured",
            windows_signed=args.windows_signing == "configured",
            also=args.also_version,
        )
    except ValueError as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1

    if args.output is not None:
        args.output.write_text(body, encoding="utf-8")
        print(f"Wrote {args.output} ({len(body.splitlines())} lines)")
    else:
        sys.stdout.write(body)

    return 0


if __name__ == "__main__":
    sys.exit(main())
