#!/usr/bin/env python3
"""Guard that the pdfium the Linux and Windows builds ship is pinned and verified.

Pure-stdlib, assert-based (no pytest, matching the rest of
``tools/release/test_*.py``). Run directly::

    python3 tools/release/test_pdfium_pin.py

**Why this file exists** (audit finding platform-5). Left alone, the
``printing`` plugin downloads a prebuilt pdfium from ``bblanchon/pdfium-binaries``
while CMake configures the Linux and Windows builds, on Linux with no hash. The
release pipeline SHA-pins every other tool it downloads (appimagetool, the
AppImage runtime, the Inno Setup packages); pdfium ships inside the product and
was the exception.

``packaging/pdfium/pdfium.cmake`` holds the pin. Before the plugins are added,
the two app CMake files download and hash-check the pinned archive, extract it
and point the plugin at it (``PRINTING_PDFIUM_DIR``). Straight after, they check
the library the plugin bundles and that it downloaded nothing itself, failing the
configure step otherwise. These tests check that wiring and run both functions
under ``cmake -P`` against fake archives, so a verifier that cannot fail is
caught as well as a missing pin.
"""

from __future__ import annotations

import argparse
import functools
import hashlib
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import pdfium_pin  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
PIN_FILE = ROOT / "packaging" / "pdfium" / "pdfium.cmake"
LOCKFILE = ROOT / "pubspec.lock"
LICENSE_ASSET = ROOT / "app" / "assets" / "licenses" / "pdfium-LICENSE.txt"
APP_CMAKE = {
    "linux": ROOT / "app" / "linux" / "CMakeLists.txt",
    "win": ROOT / "app" / "windows" / "CMakeLists.txt",
}
HEX64 = re.compile(r"^[0-9a-f]{64}$")

# Every target a developer or the release can build. The release ships x64
# only; arm64 is pinned too so a local arm64 build is verified, not refused.
TARGETS = ("linux-x64", "linux-arm64", "win-x64", "win-arm64")


def pin() -> pdfium_pin.PdfiumPin:
    assert PIN_FILE.is_file(), f"missing pin file {PIN_FILE.relative_to(ROOT)}"
    return pdfium_pin.read(PIN_FILE)


def test_pin_names_an_explicit_release() -> None:
    p = pin()
    assert re.fullmatch(r"\d+", p.version), (
        f"PDFIUM_VERSION must be an explicit chromium/<n> build, not {p.version!r}"
    )
    assert p.version != "latest"
    assert re.fullmatch(r"\d+\.\d+\.\d+\.\d+", p.full_version), p.full_version
    assert p.full_version.split(".")[2] == p.version, (
        "the full PDFium version's build number must be the pinned chromium build"
    )


def test_every_target_has_archive_and_library_hashes() -> None:
    p = pin()
    for target in TARGETS:
        assert target in p.targets, f"no pinned hashes for pdfium-{target}"
        entry = p.targets[target]
        assert HEX64.match(entry.archive_sha256), f"{target}: bad archive SHA-256"
        assert HEX64.match(entry.library_sha256), f"{target}: bad library SHA-256"
    archives = [p.targets[t].archive_sha256 for t in TARGETS]
    assert len(set(archives)) == len(archives), "each archive must have its own hash"


def test_pin_matches_the_locked_printing_plugin() -> None:
    # The pin relies on the plugin's PRINTING_PDFIUM_DIR option, on what it
    # lists in printing_bundled_libraries and on where its download_project
    # works. A plugin upgrade must re-review that, so the pin names the version
    # it was written against.
    lock = LOCKFILE.read_text(encoding="utf-8")
    match = re.search(
        r'^  printing:\n(?:    .*\n)*?    version: "([^"]+)"', lock, re.MULTILINE
    )
    assert match is not None, "printing is not in pubspec.lock"
    assert match.group(1) == pin().printing_version, (
        f"pubspec.lock has printing {match.group(1)} but packaging/pdfium/pdfium.cmake "
        f"was written for {pin().printing_version}; re-check the plugin's "
        "CMakeLists.txt and update the pin"
    )


def _code_lines(path: Path) -> list[str]:
    return [
        line.strip()
        for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.strip().startswith("#")
    ]


def test_app_cmake_pins_before_and_verifies_after_the_plugins() -> None:
    for os_name, path in APP_CMAKE.items():
        lines = _code_lines(path)
        include = [
            i for i, l in enumerate(lines)
            if l.startswith("include(") and "packaging/pdfium/pdfium.cmake" in l
        ]
        pin_calls = [
            i for i, l in enumerate(lines) if l == f"compendium_pin_pdfium({os_name})"
        ]
        plugins = [
            i for i, l in enumerate(lines) if l == "include(flutter/generated_plugins.cmake)"
        ]
        verify = [
            i for i, l in enumerate(lines) if l == f"compendium_verify_pdfium({os_name})"
        ]
        rel = path.relative_to(ROOT)
        assert len(include) == 1, f"{rel} must include packaging/pdfium/pdfium.cmake once"
        assert len(pin_calls) == 1, f"{rel} must call compendium_pin_pdfium({os_name}) once"
        assert len(plugins) == 1, f"{rel} must include generated_plugins.cmake once"
        assert len(verify) == 1, f"{rel} must call compendium_verify_pdfium({os_name}) once"
        assert include[0] < pin_calls[0] < plugins[0] < verify[0], (
            f"{rel}: pin before the plugins are added, verify straight after"
        )


def _function_body(text: str, name: str) -> str:
    """The body of `function(<name> ...)`, up to its matching endfunction().

    Walks function()/endfunction() pairs rather than taking a fixed window.
    """
    start = re.search(rf"^function\({re.escape(name)}\b[^)]*\)\s*$", text, re.MULTILINE)
    assert start is not None, f"no function({name} ...) in the pin file"
    depth = 1
    for match in re.finditer(r"^\s*(function|endfunction)\(", text[start.end():], re.MULTILINE):
        depth += 1 if match.group(1) == "function" else -1
        if depth == 0:
            return text[start.end() : start.end() + match.start()]
    raise AssertionError(f"function({name}) is never closed")


def test_pin_downloads_and_checks_the_archive_before_the_plugin_does() -> None:
    # On Windows the plugin include()s the PDFiumConfig.cmake from the archive
    # at configure time, so the hash check has to happen before the plugins are
    # added (the wiring test pins the call order) and before the extraction.
    body = _function_body(PIN_FILE.read_text(encoding="utf-8"), "compendium_pin_pdfium")
    download = re.search(r"file\(DOWNLOAD\s[^)]*\)", body)
    assert download is not None, "compendium_pin_pdfium must file(DOWNLOAD) the pinned archive"
    call = download.group(0)
    assert "EXPECTED_HASH SHA256=${expected}" in call, call
    assert "TLS_VERIFY ON" in call, call
    assert re.search(r'set\(PDFIUM_ARCH\s+"\$\{arch\}"\s+CACHE\s+STRING\s+"[^"]*"\s+FORCE\)', body), (
        "force PDFIUM_ARCH: compendium_verify_pdfium picks the hash by it"
    )
    extract = body.find("-E tar")
    assert extract > download.end(), "extract the archive only after it is checked"
    assert "FATAL_ERROR" in body[download.end() : extract], (
        "a failed download must stop the configure"
    )


def test_pin_macro_forces_the_cache_variable() -> None:
    text = PIN_FILE.read_text(encoding="utf-8")
    assert re.search(
        r'set\(PDFIUM_VERSION\s+"\$\{COMPENDIUM_PDFIUM_VERSION\}"\s+CACHE\s+STRING\s+"[^"]*"\s+FORCE\)',
        text,
    ), (
        "PDFIUM_VERSION must be set as a FORCEd cache entry: the plugin's own "
        "set(... CACHE ...) then leaves it alone, and -DPDFIUM_VERSION=latest "
        "cannot override the pin"
    )


# --- the verifier itself, run under `cmake -P` ------------------------------


@functools.cache
def _cmake() -> str | None:
    """cmake on PATH, else (on Windows) the copy Visual Studio bundles, which
    is where Flutter's Windows build finds it and is often not on PATH."""
    found = shutil.which("cmake")
    if found or sys.platform != "win32":
        return found
    vswhere = (
        Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)"))
        / "Microsoft Visual Studio"
        / "Installer"
        / "vswhere.exe"
    )
    if not vswhere.is_file():
        return None
    result = subprocess.run(
        [
            str(vswhere),
            "-latest",
            "-products",
            "*",
            "-find",
            r"Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
        ],
        capture_output=True,
        text=True,
    )
    hits = result.stdout.splitlines()
    return hits[0] if hits else None


def _have_cmake() -> bool:
    return _cmake() is not None


def needs_cmake(fn):
    """Mark a test that runs ``cmake -P``, so ``--without-cmake`` can leave it
    to preflight's ``pdfium-verifier`` step, which SKIPs when cmake is absent."""
    fn.needs_cmake = True
    return fn


def _bundled(tmp: Path, os_name: str, payload: bytes, name: str | None = None) -> tuple[str, str]:
    """A library as the plugin leaves it for bundling: (cmake prelude, SHA-256)."""
    lib = tmp / "plugins" / "printing" / (name or pin().shipped_names[os_name])
    lib.parent.mkdir(parents=True, exist_ok=True)
    lib.write_bytes(payload)
    return (
        f'set(PDFIUM_ARCH "x64")\nset(printing_bundled_libraries "{lib.as_posix()}")\n',
        hashlib.sha256(payload).hexdigest(),
    )


def _run_verifier(tmp: Path, os_name: str, prelude: str) -> subprocess.CompletedProcess:
    driver = tmp / "driver.cmake"
    driver.write_text(
        f'include("{PIN_FILE.as_posix()}")\n'
        f'set(COMPENDIUM_PDFIUM_BUILD_DIR "{tmp.as_posix()}")\n'
        f"{prelude}\n"
        f"compendium_verify_pdfium({os_name})\n",
        encoding="utf-8",
    )
    return subprocess.run(
        [_cmake() or "cmake", "-P", str(driver)], cwd=tmp, capture_output=True, text=True
    )


def _expect(result: subprocess.CompletedProcess, ok: bool, needle: str) -> None:
    out = result.stdout + result.stderr
    if ok:
        assert result.returncode == 0, f"refused a matching pdfium:\n{out}"
    else:
        assert result.returncode != 0, f"accepted a bad pdfium:\n{out}"
    # CMake wraps long messages, so compare with the whitespace collapsed.
    assert needle in " ".join(out.split()), f"expected {needle!r} in the output:\n{out}"


@needs_cmake
def test_verifier_accepts_the_pinned_library() -> None:
    if not _have_cmake():
        raise AssertionError("cmake is required to run the pdfium verifier tests")
    for os_name in ("linux", "win"):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            prelude, digest = _bundled(tmp, os_name, b"good")
            prelude += f'set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_{os_name}_x64 "{digest}")'
            _expect(_run_verifier(tmp, os_name, prelude), True, "verified")


@needs_cmake
def test_verifier_rejects_a_different_library() -> None:
    for os_name in ("linux", "win"):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            prelude, _ = _bundled(tmp, os_name, b"swapped")
            _expect(_run_verifier(tmp, os_name, prelude), False, "SHA-256 mismatch")


@needs_cmake
def test_verifier_rejects_a_download_by_the_plugin() -> None:
    # The library matches, so only the download check can refuse it.
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        prelude, digest = _bundled(tmp, "linux", b"good")
        prelude += f'set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_linux_x64 "{digest}")'
        (tmp / "pdfium-download").mkdir()
        _expect(_run_verifier(tmp, "linux", prelude), False, "downloaded its own pdfium")


@needs_cmake
def test_verifier_rejects_an_unexpected_bundle_or_unpinned_arch() -> None:
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        good, digest = _bundled(tmp, "linux", b"good")
        good += f'set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_linux_x64 "{digest}")\n'
        # The SBOM names the shipped file, so a rename has to fail even though
        # the bytes match.
        renamed, _ = _bundled(tmp, "linux", b"good", name="libpdfium.so")
        _expect(_run_verifier(tmp, "linux", good + renamed), False, "expected only")
        # Listed first, so the last name still matches and only the count is wrong.
        extra = 'list(INSERT printing_bundled_libraries 0 "/elsewhere/libother.so")'
        _expect(_run_verifier(tmp, "linux", good + extra), False, "expected only")
        none = "unset(printing_bundled_libraries)"
        _expect(_run_verifier(tmp, "linux", good + none), False, "expected only")
        arch = 'set(PDFIUM_ARCH "riscv64")'
        _expect(_run_verifier(tmp, "linux", good + arch), False, "no pinned library SHA-256")


# --- the pre-download, run under `cmake -P` against a file:// "release" ------


def _serve(tmp: Path, os_name: str, library: bytes = b"library") -> tuple[str, str]:
    """Lay out a fake x64 release; return the SHA-256s of archive and library."""
    archive = tmp / "srv" / "chromium" / pin().version / f"pdfium-{os_name}-x64.tgz"
    archive.parent.mkdir(parents=True, exist_ok=True)
    member = tarfile.TarInfo("bin/pdfium.dll" if os_name == "win" else "lib/libpdfium.so")
    member.size = len(library)
    with tarfile.open(archive, "w:gz") as tar:
        tar.addfile(member, io.BytesIO(library))
    return hashlib.sha256(archive.read_bytes()).hexdigest(), hashlib.sha256(library).hexdigest()


def _override(os_name: str, archive: str, library: str) -> str:
    return (
        f'set(COMPENDIUM_PDFIUM_ARCHIVE_SHA256_{os_name}_x64 "{archive}")\n'
        f'set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_{os_name}_x64 "{library}")\n'
    )


def _run_pin(tmp: Path, os_name: str, platform: str, prelude: str = "") -> subprocess.CompletedProcess:
    driver = tmp / "pin-driver.cmake"
    driver.write_text(
        f'set(COMPENDIUM_PDFIUM_URL_BASE "file://{(tmp / "srv").as_posix()}")\n'
        f'include("{PIN_FILE.as_posix()}")\n'
        f'set(COMPENDIUM_PDFIUM_BUILD_DIR "{(tmp / "build").as_posix()}")\n'
        f'set(FLUTTER_TARGET_PLATFORM "{platform}")\n'
        f"{prelude}\n"
        f"compendium_pin_pdfium({os_name})\n"
        'message(STATUS "pinned ${PDFIUM_VERSION} ${PDFIUM_ARCH}")\n'
        'message(STATUS "dir=${PRINTING_PDFIUM_DIR}")\n',
        encoding="utf-8",
    )
    return subprocess.run(
        [_cmake() or "cmake", "-P", str(driver)], cwd=tmp, capture_output=True, text=True
    )


@needs_cmake
def test_pin_refuses_an_archive_that_does_not_match() -> None:
    # The real pinned hash against a fake asset at the release URL: what a
    # swapped release asset looks like.
    for os_name, platform in (("linux", "linux-x64"), ("win", "windows-x64")):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            _serve(tmp, os_name)
            result = _run_pin(tmp, os_name, platform)
            _expect(result, False, "HASH mismatch")
            assert "pre-verified" not in result.stdout + result.stderr
            assert "pinned " not in result.stdout, "the configure must stop at the mismatch"
            assert not (tmp / "build" / "pdfium-verified").exists(), "extracted a bad archive"


@needs_cmake
def test_pin_extracts_a_matching_archive_and_does_not_fetch_it_twice() -> None:
    for os_name, platform, inside in (
        ("linux", "linux-x64", "lib/libpdfium.so"),
        ("win", "windows-x64", "bin/pdfium.dll"),
    ):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            override = _override(os_name, *_serve(tmp, os_name))
            # A preset directory must not win, and what the plugin downloaded
            # in this build directory earlier must not look like a new download.
            preset = override + 'set(PRINTING_PDFIUM_DIR "/elsewhere" CACHE PATH "")\n'
            old = tmp / "build" / "pdfium-download"
            old.mkdir(parents=True)
            result = _run_pin(tmp, os_name, platform, preset)
            _expect(result, True, "pre-verified")
            assert f"pinned {pin().version} x64" in result.stdout, result.stdout
            verified = tmp / "build" / "pdfium-verified"
            assert f"dir={verified.as_posix()}\n" in result.stdout, result.stdout
            assert (verified / inside).read_bytes() == b"library"
            assert not old.exists()
            # A reconfigure reuses the verified archive: with the "server" gone
            # it still passes, so it did not fetch again. It extracts afresh, so
            # a file altered in between does not survive.
            shutil.rmtree(tmp / "srv")
            (verified / inside).write_bytes(b"altered")
            _expect(_run_pin(tmp, os_name, platform, override), True, "pre-verified")
            assert (verified / inside).read_bytes() == b"library"


@needs_cmake
def test_pin_refuses_an_archive_with_a_different_library() -> None:
    # The archive hash matches, so only the library check can refuse it: the
    # two hashes in the pin were not taken from the same release.
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        archive, _ = _serve(tmp, "linux")
        result = _run_pin(tmp, "linux", "linux-x64", _override("linux", archive, "0" * 64))
        _expect(result, False, "SHA-256 mismatch")
        assert "dir=" not in result.stdout


@needs_cmake
def test_pin_refuses_a_missing_asset_or_unpinned_arch() -> None:
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        (tmp / "srv").mkdir()
        digest = hashlib.sha256(b"x").hexdigest()
        result = _run_pin(
            tmp, "linux", "linux-x64", f'set(COMPENDIUM_PDFIUM_ARCHIVE_SHA256_linux_x64 "{digest}")'
        )
        # CMake reports a failed download with EXPECTED_HASH itself ("cannot
        # compute hash on failed download"); the STATUS branch covers versions
        # that return the error instead.
        out = result.stdout + result.stderr
        assert result.returncode != 0, f"pin accepted a missing asset:\n{out}"
        assert "failed download" in out or "download of" in out, out
        assert "pre-verified" not in out
        _expect(_run_pin(tmp, "linux", "linux-riscv64"), False, "no pinned SHA-256")
        _expect(_run_pin(tmp, "win", "linux-x64"), False, "FLUTTER_TARGET_PLATFORM")


# --- the licence text that ships in the app ---------------------------------


def test_bundled_licence_is_the_pinned_release_licence() -> None:
    assert LICENSE_ASSET.is_file(), f"missing {LICENSE_ASSET.relative_to(ROOT)}"
    shipped = LICENSE_ASSET.read_bytes()
    shipped.decode("utf-8")  # rootBundle.loadString decodes UTF-8 strictly
    original = pdfium_pin.license_bytes_as_released(shipped)
    assert hashlib.sha256(original).hexdigest() == pin().license_sha256, (
        "app/assets/licenses/pdfium-LICENSE.txt is not the LICENSE from the pinned "
        "pdfium-binaries release (after the documented one-byte UTF-8 fix)"
    )
    text = shipped.decode("utf-8")
    for heading in (
        "# BEGIN PDFium license",
        "# BEGIN FreeType license",
        "# BEGIN libjpeg-turbo license file",
        "# BEGIN lcms license note",
        "# BEGIN openjpeg license note",
        "# BEGIN zlib license",
    ):
        assert heading in text, f"bundled pdfium licence lacks {heading!r}"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="pdfium pin tests (default: all)")
    group = parser.add_mutually_exclusive_group()
    group.add_argument(
        "--without-cmake", action="store_true", help="only the tests that do not run cmake"
    )
    group.add_argument("--cmake-only", action="store_true", help="only the cmake -P tests")
    args = parser.parse_args(argv)
    tests = [
        (name, fn)
        for name, fn in globals().items()
        if name.startswith("test_")
        and not (args.without_cmake and getattr(fn, "needs_cmake", False))
        and not (args.cmake_only and not getattr(fn, "needs_cmake", False))
    ]
    failures = 0
    for name, fn in tests:
        try:
            fn()
        except Exception as error:  # noqa: BLE001 - report every failing case
            failures += 1
            print(f"FAIL {name}: {type(error).__name__}: {error}")
        else:
            print(f"ok   {name}")
    if failures:
        print(f"{failures} of {len(tests)} failed")
        return 1
    print(f"all {len(tests)} passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
