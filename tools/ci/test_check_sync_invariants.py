#!/usr/bin/env python3
"""Offline tests for the device-sync invariant source ratchets."""

from __future__ import annotations

import itertools
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import check_sync_invariants
from check_sync_invariants import (
    ALTERNATE_TITLE_EXEMPTIONS,
    REPO_ROOT,
    SOFT_DRIFT_TABLES,
    SOFT_SQL_TABLES,
    SYNC_WRITE_PATH,
    ScanResult,
    _balanced_block_end,
    _certificate_violations,
    _drift_join_violations,
    _drift_write_violations,
    _interactive_upsert_violations,
    _raw_join_violations,
    _write_violations,
    blank_comments,
    scan,
    source_files,
)


def assert_no(violations) -> None:
    assert not violations, violations


def _run_checker(root: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [
            sys.executable,
            str(Path(__file__).with_name("check_sync_invariants.py")),
            str(root),
        ],
        capture_output=True,
        text=True,
        check=False,
    )


_SCANS = itertools.count(1)


def test_a_scan_masks_each_file_once() -> None:
    """Masking walks a file one character at a time, and every check reads the
    same masked text of the same file. Masked again by each check, and once
    more for each function the title check looks inside, the repository's own
    scan spent nearly all of its time here.

    Each call writes sources no other scan in this process has read (the
    first line of each carries a number that goes up), so what an earlier test,
    or an earlier call of this one, left in the cache cannot stand in for a
    masking. The sync sources sit where the real ones do, under
    `packages/compendium_core/lib/src/sync/`, because one check reads nothing
    anywhere else. Two of them call the shared definition: the scan comes back
    to those after it has read every file, so a cache that only remembered the
    last file would mask them twice.
    """
    scan_number = next(_SCANS)
    once = f"// masked once, scan {scan_number}: "
    sources = {
        "packages/compendium_core/lib/src/imports/dedupe.dart": (
            f"{once}the shared definition\n"
            "String normalizeTitle(String value) => value.trim();\n"
        ),
        "packages/compendium_core/lib/src/sync/client.dart": (
            f"{once}a sync source with two functions about titles\n"
            "import '../imports/dedupe.dart';\n"
            "String encodeTitle(String title) { return normalizeTitle(title); }\n"
            "String echoTitle(String title) { return title; }\n"
        ),
        "packages/compendium_core/lib/src/sync/server.dart": (
            f"{once}a second sync source that calls it\n"
            "import '../imports/dedupe.dart';\n"
            "String storedTitle(String title) { return normalizeTitle(title); }\n"
        ),
        "app/lib/src/app.dart": (
            f"{once}a soft-delete join\n"
            "final query = 'SELECT * FROM dances JOIN tags t ON t.id = x "
            "WHERE t.deleted_at IS NULL';\n"
        ),
    }
    masked: list[str] = []
    real = check_sync_invariants.mask_source

    def counting(text: str) -> list[str]:
        masked.append(text)
        return real(text)

    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        for relative, text in sources.items():
            (root / relative).parent.mkdir(parents=True, exist_ok=True)
            (root / relative).write_text(text, encoding="utf-8")
        check_sync_invariants.mask_source = counting
        try:
            result = scan(root)
        finally:
            check_sync_invariants.mask_source = real
    assert_no(result.violations)
    assert result.soft_join_candidates == 1
    assert sorted(masked) == sorted(sources.values()), [
        (text.splitlines()[0], masked.count(text)) for text in sources.values()
    ]


def test_comment_stripping_and_exact_source_roots() -> None:
    source = (
        "/* badCertificateCallback */\n"
        "// normalizeTitle(String value) => value;\n"
        "String normalizeTitle(String value) => value;\n"
    )
    stripped = blank_comments(source)
    assert "badCertificateCallback" not in stripped
    assert "normalizeTitle(String value)" in stripped

    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "app/lib/src").mkdir(parents=True)
        (root / "packages/core/lib/src").mkdir(parents=True)
        (root / "app/lib/src/app.dart").write_text(
            "String normalizeTitle(String value) => value;\n"
            "final query = 'SELECT * FROM dances JOIN programs p ON p.id = x "
            "WHERE p.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        (root / "packages/core/lib/src/core.dart").write_text(
            "final query = 'SELECT * FROM dances JOIN tags t ON t.id = x "
            "WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        result = scan(root)
        assert result.soft_join_candidates == 2
        assert result.normalize_title_definitions == 1
        assert_no(result.violations)


def test_source_roots_cover_the_whole_lib_tree() -> None:
    """``app/lib/main.dart`` and a package's public barrel sit outside
    ``lib/src``, and both are production code; the sibling ratchets
    (``check_debug_print.py``, ``check_settings_marker_reads.py``) scan
    ``lib/**``. Nothing in ``main.dart`` writes SQL today, so the narrower
    root was an inconsistency rather than a decision -- but a join written
    there would have been invisible to this checker with nothing to say so.
    Two compliant joins outside ``lib/src`` must be *counted* as candidates.
    """
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "app/lib/src").mkdir(parents=True)
        (root / "packages/core/lib/src").mkdir(parents=True)
        (root / "app/lib/main.dart").write_text(
            "String normalizeTitle(String value) => value;\n"
            "final query = 'SELECT * FROM dances JOIN programs p ON p.id = x "
            "WHERE p.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        (root / "packages/core/lib/core.dart").write_text(
            "final query = 'SELECT * FROM dances JOIN tags t ON t.id = x "
            "WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        result = scan(root)
        assert result.soft_join_candidates == 2, result
        assert result.normalize_title_definitions == 1, result
        assert_no(result.violations)


def test_raw_soft_delete_join_requires_parent_filter() -> None:
    compliant = (
        "final q = 'SELECT d.id FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id "
        "WHERE t.deleted_at IS NULL';\n"
    )
    missing = (
        "final q = 'SELECT d.id FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id "
        "WHERE dt.dance_id = ?';\n"
    )
    split = (
        "final q = 'SELECT d.id FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id '\n"
        "  'WHERE t.deleted_at IS NULL';\n"
    )
    assert_no(_raw_join_violations(compliant, "fixture.dart")[0])
    assert _raw_join_violations(missing, "fixture.dart")[0]
    assert_no(_raw_join_violations(split, "fixture.dart")[0])


def test_raw_joined_subquery_requires_parent_filter() -> None:
    compliant = (
        "final q = 'SELECT * FROM dance_tags dt JOIN (SELECT * FROM venues "
        "WHERE deleted_at IS NULL) v ON v.id = dt.venue_id';\n"
    )
    missing = (
        "final q = 'SELECT * FROM dance_tags dt JOIN (SELECT * FROM venues) "
        "v ON v.id = dt.venue_id';\n"
    )
    assert_no(_raw_join_violations(compliant, "fixture.dart")[0])
    assert _raw_join_violations(missing, "fixture.dart")[0]
    multiple = (
        "final q = 'SELECT * FROM dance_tags dt JOIN (SELECT * FROM venues v "
        "JOIN tags t ON t.id = v.tag_id WHERE t.deleted_at IS NULL) x "
        "ON x.id = dt.venue_id';\n"
    )
    assert _raw_join_violations(multiple, "fixture.dart")[0]


def test_drift_soft_delete_join_requires_parent_filter() -> None:
    compliant = """
      final rows = await (_db.select(_db.danceTags).join([
        innerJoin(_db.tags, _db.tags.id.equalsExp(_db.danceTags.tagId)),
      ])..where(_db.tags.deletedAt.isNull())).get();
    """
    missing = """
      final rows = await (_db.select(_db.danceTags).join([
        innerJoin(_db.tags, _db.tags.id.equalsExp(_db.danceTags.tagId)),
      ])).get();
    """
    assert_no(_drift_join_violations(compliant, "fixture.dart")[0])
    assert _drift_join_violations(missing, "fixture.dart")[0]
    alias = """
      final parent = _db.tags;
      final rows = await (_db.select(_db.danceTags).join([
        innerJoin(parent, parent.id.equalsExp(_db.danceTags.tagId)),
      ])).get();
    """
    assert any(
        v.kind == "soft-delete-join-boundary"
        for v in _drift_join_violations(alias, "fixture.dart")[0]
    )


def test_i1_and_i2_write_paths_are_independent() -> None:
    compliant = (
        "final q = 'UPDATE dances SET figures_json = ?, updated_at = ? "
        "WHERE id = ?';\n"
    )
    i1_missing = "final q = 'UPDATE dances SET figures_json = ? WHERE id = ?';\n"
    i2_missing = "final q = 'UPDATE dances SET updated_at = ? WHERE id = ?';\n"
    existence_stamp_only = (
        "final q = 'UPDATE dances SET updated_at = ?, existence_at = ? "
        "WHERE id = ?';\n"
    )
    existence_change = (
        "final q = 'UPDATE dances SET updated_at = ?, deleted_at = ? "
        "WHERE id = ?';\n"
    )
    exception = (
        "// sync-invariant-exception: content-derived normalization is idempotent; "
        "divergence is surfaced\n"
        + i1_missing
    )
    exception_without_idempotence = (
        "// sync-invariant-exception: content-derived normalization; "
        "divergence is surfaced\n"
        + i1_missing
    )
    exception_without_divergence_surface = (
        "// sync-invariant-exception: content-derived normalization is idempotent\n"
        + i1_missing
    )
    migration = (
        "// sync-invariant-exclusion: migration-backfill is idempotent; "
        "not a sync record edit\n"
        "final q = 'UPDATE dances SET updated_at = ?, existence_at = ? "
        "WHERE id = ?';\n"
    )
    assert_no(_write_violations(compliant, "fixture.dart"))
    assert any(v.kind == "I1" for v in _write_violations(i1_missing, "fixture.dart"))
    assert any(v.kind == "I2" for v in _write_violations(i2_missing, "fixture.dart"))
    assert any(v.kind == "I2" for v in _write_violations(existence_stamp_only, "fixture.dart"))
    assert_no(_write_violations(existence_change, "fixture.dart"))
    assert_no(_write_violations(exception, "fixture.dart"))
    assert any(v.kind == "I1" for v in _write_violations(exception_without_idempotence, "fixture.dart"))
    assert any(
        v.kind == "I1"
        for v in _write_violations(exception_without_divergence_surface, "fixture.dart")
    )
    assert_no(_write_violations(migration, "fixture.dart"))
    assert any(
        v.kind == "I2"
        for v in _write_violations(
            exception
            + "final q = 'UPDATE dances SET updated_at = ? WHERE id = ?';\n",
            "fixture.dart",
        )
    )


def test_typed_drift_writes_fail_closed() -> None:
    compliant = (
        "await db.update(db.dances).write("
        "DancesCompanion(title: Value(title), updatedAt: Value(now)));\n"
    )
    upsert = (
        "await db.into(db.dances).insertOnConflictUpdate("
        "DancesCompanion(title: Value(title), updatedAt: Value(now)));\n"
    )
    typed_i1 = (
        "await db.update(db.dances).write("
        "DancesCompanion(figuresJson: Value(json)));\n"
    )
    typed_i2 = (
        "await db.update(db.dances).write("
        "DancesCompanion(updatedAt: Value(now)));\n"
    )
    batch_i1 = "await batch.insert(db.dances, DancesCompanion(figuresJson: Value(json)));\n"
    batch_i2 = "await batch.update(db.dances, DancesCompanion(updatedAt: Value(now)));\n"
    renamed_batch_i1 = (
        "await writes.insert(db.dances, "
        "DancesCompanion(figuresJson: Value(json)));\n"
    )
    renamed_batch_i2 = (
        "await b.update(db.dances, "
        "DancesCompanion(updatedAt: Value(now)));\n"
    )
    batch_delete = "await batch.delete(db.dances, dance);\n"
    renamed_batch_delete = "await writes.delete(db.dances, dance);\n"
    unknown = "await db.update(db.dances).write(companion);\n"
    assert_no(_drift_write_violations(compliant, "fixture.dart"))
    assert_no(_drift_write_violations(upsert, "fixture.dart"))
    assert any(v.kind == "typed-I1" for v in _drift_write_violations(typed_i1, "fixture.dart"))
    assert any(v.kind == "typed-I2" for v in _drift_write_violations(typed_i2, "fixture.dart"))
    assert any(v.kind == "typed-I1" for v in _drift_write_violations(batch_i1, "fixture.dart"))
    assert any(v.kind == "typed-I2" for v in _drift_write_violations(batch_i2, "fixture.dart"))
    assert any(
        v.kind == "typed-I1"
        for v in _drift_write_violations(renamed_batch_i1, "fixture.dart")
    )
    assert any(
        v.kind == "typed-I2"
        for v in _drift_write_violations(renamed_batch_i2, "fixture.dart")
    )
    assert any(
        v.kind == "typed-write-boundary"
        for v in _drift_write_violations(batch_delete, "fixture.dart")
    )
    assert any(
        v.kind == "typed-write-boundary"
        for v in _drift_write_violations(renamed_batch_delete, "fixture.dart")
    )
    assert any(
        v.kind == "typed-write-boundary"
        for v in _drift_write_violations(unknown, "fixture.dart")
    )
    assert_no(_drift_write_violations("// await db.update(db.dances).write(x);", "fixture.dart"))
    # `apply-undo` suppresses the boundary check, and only on the marked line:
    # the same statement one line later is still flagged, so the exclusion
    # cannot silently cover a whole file.
    excused = (
        "// sync-invariant-exclusion: apply-undo restores captured values verbatim.\n"
        "await db.into(db.dances).insertOnConflictUpdate(companion);\n"
    )
    assert_no(_drift_write_violations(excused, "fixture.dart"))
    # The marker is for the typed boundary only. It must not reach the raw-SQL
    # I1/I2 checks, which share the *other* exclusion set.
    raw_i1 = (
        "// sync-invariant-exclusion: apply-undo\n"
        "final q = 'UPDATE dances SET figures_json = ? WHERE id = ?';\n"
    )
    assert any(
        v.kind == "I1" for v in _write_violations(raw_i1, "fixture.dart")
    )
    unmarked_after_excused = excused + (
        "await db.into(db.dances).insertOnConflictUpdate(other);\n"
    )
    assert any(
        v.kind == "typed-write-boundary"
        for v in _drift_write_violations(unmarked_after_excused, "fixture.dart")
    )


def test_join_hydrated_body_excuses_only_the_raw_i2_check() -> None:
    stamp = "final q = 'UPDATE dances SET updated_at = ? WHERE id = ?';\n"
    marker = "// sync-invariant-exclusion: join-hydrated-body\n"
    assert any(v.kind == "I2" for v in _write_violations(stamp, "fixture.dart"))
    assert_no(_write_violations(marker + stamp, "fixture.dart"))
    # Line-scoped: the marker does not cover a statement one line further on.
    assert any(
        v.kind == "I2"
        for v in _write_violations(marker + "\n" + stamp, "fixture.dart")
    )
    # It excuses I2 only. A content write without updated_at is still I1, and
    # the typed boundary is untouched.
    raw_i1 = "final q = 'UPDATE dances SET figures_json = ? WHERE id = ?';\n"
    assert any(
        v.kind == "I1" for v in _write_violations(marker + raw_i1, "fixture.dart")
    )
    typed_i2 = (
        "await db.update(db.dances).write("
        "DancesCompanion(updatedAt: Value(now)));\n"
    )
    assert any(
        v.kind == "typed-I2"
        for v in _drift_write_violations(marker + typed_i2, "fixture.dart")
    )


def test_sync_write_path_rejects_the_interactive_upsert() -> None:
    offending = "await repositories.tags.upsert(tag, at: record.updatedAt);\n"
    compliant = "await repositories.tags.writeFromSync(tag, at: record.updatedAt);\n"
    assert any(
        v.kind == "sync-interactive-upsert"
        for v in _interactive_upsert_violations(offending, SYNC_WRITE_PATH)
    )
    assert_no(_interactive_upsert_violations(compliant, SYNC_WRITE_PATH))
    # Scoped to the inbound write path: the editor's own callers are the whole
    # reason `upsert` still exists.
    assert_no(
        _interactive_upsert_violations(
            offending, "app/lib/src/screens/tags_screen.dart"
        )
    )
    # Commented-out code is not a call.
    assert_no(
        _interactive_upsert_violations(
            "// await repositories.tags.upsert(tag);", SYNC_WRITE_PATH
        )
    )
    # Every Dart file under the core sync/ directory is covered, so moving
    # write-path code out of sync_storage.dart cannot exempt it.
    for moved in (
        "packages/compendium_core/lib/src/sync/sync_apply.dart",
        "packages/compendium_core/lib/src/sync/server/sync_server.dart",
    ):
        assert any(
            v.kind == "sync-interactive-upsert"
            for v in _interactive_upsert_violations(offending, moved)
        )
    # The app-side sync directory is not the inbound write path.
    assert_no(
        _interactive_upsert_violations(
            offending, "app/lib/src/sync/sync_runtime.dart"
        )
    )


def test_sync_write_path_rejects_every_upsert_shape() -> None:
    # guards-5: the receiver-shaped pattern let a local alias, a cascade and
    # `upsertInTransaction` through. Under the core sync/ directory any upsert
    # call or tear-off is flagged, outside a `writeFromSync*` body.
    moved = "packages/compendium_core/lib/src/sync/sync_apply.dart"
    for name, source in [
        ("local alias", "final dances = repositories.dances;\nawait dances.upsert(d);\n"),
        ("cascade", "repositories.dances..upsert(d);\n"),
        ("upsertInTransaction", "await repositories.dances.upsertInTransaction(tx, d);\n"),
        ("any receiver, any upsert*", "await store.upsertPendingDeletion(kind: k);\n"),
        ("bare call", "await upsertInTransaction(tx, d);\n"),
        ("tear-off", "final write = repositories.dances.upsert;\nawait write(d);\n"),
        ("generic call", "await repo.upsert<Dance>(d);\n"),
        ("call split across lines", "await repositories.dances\n    .upsert(d);\n"),
    ]:
        for path in (SYNC_WRITE_PATH, moved):
            found = [
                v for v in _interactive_upsert_violations(source, path)
                if v.kind == "sync-interactive-upsert"
            ]
            assert len(found) == 1, (name, path, found)
    # Inside a writeFromSync* body the upsert is the sync writer's own business.
    inside = (
        "Future<void> writeFromSyncParent(\n"
        "  Dance d,\n"
        ") async {\n"
        "  await _upsertInTransaction(tx, d);\n"
        "}\n"
        "Future<void> other() async {\n"
        "  await repositories.dances.upsert(d);\n"
        "}\n"
    )
    found = _interactive_upsert_violations(inside, SYNC_WRITE_PATH)
    assert [v.line for v in found] == [7], found
    # A deliberate exception carries the marker, with a reason, on the line
    # above -- the same `sync-invariant-exclusion:` convention as the I1/I2
    # write checks.
    marked = (
        "// sync-invariant-exclusion: upsert — pending-deletion bookkeeping\n"
        "await repositories.syncLocal.upsertPendingDeletion(kind: k);\n"
    )
    assert_no(_interactive_upsert_violations(marked, SYNC_WRITE_PATH))
    bare_marker = (
        "// sync-invariant-exclusion: upsert\n"
        "await repositories.syncLocal.upsertPendingDeletion(kind: k);\n"
    )
    assert _interactive_upsert_violations(bare_marker, SYNC_WRITE_PATH)
    distant_marker = (
        "// sync-invariant-exclusion: upsert — not adjacent\n"
        "final x = 1;\n"
        "await repositories.dances.upsert(d);\n"
    )
    assert _interactive_upsert_violations(distant_marker, SYNC_WRITE_PATH)
    # Review of #1701: the marker must be a comment, not marker-shaped code.
    for not_a_comment in (
        "const reason = 'sync-invariant-exclusion: upsert — x';\n",
        "final r = 1; // sync-invariant-exclusion: upsert — trailing on code\n",
    ):
        assert _interactive_upsert_violations(
            not_a_comment + "await repositories.dances.upsert(d);\n",
            SYNC_WRITE_PATH,
        ), not_a_comment
    # Prose and strings that mention upsert are not calls.
    assert_no(
        _interactive_upsert_violations(
            "// see `ProgramRepository._upsert`\nfinal s = 'upsert(x)';\n",
            SYNC_WRITE_PATH,
        )
    )


def _soft_delete_tables_in_schema() -> set[str]:
    """The Dart class name of every Drift table with a `deletedAt` column.

    Read from the same source files the check scans, not from one named file,
    so a table declared somewhere else counts too.
    """

    classes: set[str] = set()
    for path in source_files(REPO_ROOT):
        if path.name.endswith(".g.dart"):
            continue
        source = blank_comments(path.read_text(encoding="utf-8"))
        columns = [
            match.start()
            for match in re.finditer(r"\bDateTimeColumn\s+get\s+deletedAt\b", source)
        ]
        if not columns:
            continue
        bodies = []
        for match in re.finditer(r"\bclass\s+(\w+)\s+extends\s+Table\b", source):
            open_at = source.index("{", match.end())
            end = _balanced_block_end(source, open_at)
            assert end is not None, (path, match.group(1))
            # Its SQL name is taken from the class name below.
            assert "get tableName " not in source[open_at:end], match.group(1)
            bodies.append((open_at, end, match.group(1)))
        for column in columns:
            owners = [name for start, end, name in bodies if start < column < end]
            # A column declared outside a table class (in a mixin, say) would
            # hide the tables that take it from this test.
            assert len(owners) == 1, (path, column, owners)
            classes.add(owners[0])
    return classes


def test_soft_delete_lists_match_the_schema() -> None:
    classes = _soft_delete_tables_in_schema()
    # Tables that were there when this was written: the reader sees something.
    assert {"Dances", "DifficultyLevels", "EventRules"} <= classes, classes
    accessors = {name[0].lower() + name[1:] for name in classes}
    sql_names = {re.sub(r"(?<!^)([A-Z])", r"_\1", name).lower() for name in classes}
    assert SOFT_DRIFT_TABLES == accessors, SOFT_DRIFT_TABLES ^ accessors
    assert SOFT_SQL_TABLES == sql_names, SOFT_SQL_TABLES ^ sql_names


def test_joins_through_levels_and_event_rules_are_checked() -> None:
    for table, accessor in (
        ("difficulty_levels", "difficultyLevels"),
        ("event_rules", "eventRules"),
    ):
        raw = f"final q = 'SELECT * FROM dances d JOIN {table} p ON p.id = d.x"
        violations, candidates = _raw_join_violations(f"{raw}';", "fixture.dart")
        assert candidates == 1, table
        assert [v.kind for v in violations] == ["soft-delete-join"], violations
        violations, _ = _raw_join_violations(
            f"{raw} WHERE p.deleted_at IS NULL';", "fixture.dart"
        )
        assert_no(violations)

        drift = (
            f"db.select(db.dances).join([innerJoin(db.{accessor}, "
            f"db.{accessor}.id.equalsExp(db.dances.x))])"
        )
        violations, candidates = _drift_join_violations(
            f"{drift}.get();", "fixture.dart"
        )
        assert candidates == 1, accessor
        assert [v.kind for v in violations] == ["soft-delete-join"], violations
        violations, _ = _drift_join_violations(
            f"({drift}..where(db.{accessor}.deletedAt.isNull())).get();",
            "fixture.dart",
        )
        assert_no(violations)


def test_certificate_scan_catches_each_concrete_escape_hatch() -> None:
    source = """
      client.badCertificateCallback = (_, __, ___) => true;
      client.badCertificateCallback ??= (_, __, ___) => true;
      final a = SecurityContext(withTrustedRoots: false);
      context.setTrustedCertificates('/tmp/root.pem');
      context.setTrustedCertificatesBytes(bytes);
      SecureSocket.connect(host, 443, onBadCertificate: (_) => true);
    """
    violations = _certificate_violations(source, "fixture.dart")
    assert sorted(violation.line for violation in violations) == [2, 3, 4, 5, 6, 7]
    assert_no(
        _certificate_violations(
            "// client.badCertificateCallback = true;\n"
            "/* context.setTrustedCertificatesBytes(bytes); */\n"
            "// SecureSocket.connect(host, 443, onBadCertificate: accept);\n",
            "fixture.dart",
        )
    )
    assert_no(_certificate_violations("final context = SecurityContext();", "fixture.dart"))


def test_sync_id_activation_requires_one_shared_definition_and_imports() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        client = root / "packages/core/lib/src/sync/client.dart"
        server = root / "packages/core/lib/src/sync/server.dart"
        shared = root / "packages/core/lib/src/sync/normalization.dart"
        for path in (client, server, shared):
            path.parent.mkdir(parents=True, exist_ok=True)
        (root / "app/lib/src/title.dart").parent.mkdir(parents=True)
        (root / "app/lib/src/title.dart").write_text(
            "String normalizeTitle(String value) => value;\n"
            "final q = 'SELECT * FROM dance_tags JOIN tags t ON t.id = x "
            "WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        shared.write_text(
            "String normalizeSyncId(String value) => value.trim();\n",
            encoding="utf-8",
        )
        client.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String send(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )
        server.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String accept(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )
        result = scan(root)
        assert result.sync_id_activated
        assert_no(result.violations)

        duplicate = root / "packages/core/lib/src/sync/duplicate.dart"
        duplicate.write_text(
            "String normalizeTitle(String value) => value;\n",
            encoding="utf-8",
        )
        result = scan(root)
        assert any(v.kind == "normalizeTitle" for v in result.violations)
        duplicate.unlink()

        server.write_text(
            "String accept(String syncId) => syncId.trim();\n", encoding="utf-8"
        )
        result = scan(root)
        assert any(v.kind == "sync-ID" for v in result.violations)


def test_title_scan_rejects_alternate_implementation() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "packages/core/lib/src/imports/dedupe.dart"
        duplicate = root / "packages/core/lib/src/imports/title_key.dart"
        client = root / "packages/core/lib/src/sync/client.dart"
        title.parent.mkdir(parents=True)
        duplicate.parent.mkdir(parents=True, exist_ok=True)
        client.parent.mkdir(parents=True, exist_ok=True)
        title.write_text(
            "String normalizeTitle(String value) => value.trim();\n",
            encoding="utf-8",
        )
        duplicate.write_text(
            "String titleKey(String title) {\n"
            "  final lower = title.toLowerCase();\n"
            "  return lower.replaceAll(RegExp(r'[^a-z]'), ' ');\n"
            "}\n",
            encoding="utf-8",
        )
        client.write_text(
            "import '../imports/dedupe.dart' show normalizeTitle;\n"
            "String encode(String title) => normalizeTitle(title);\n",
            encoding="utf-8",
        )

        result = scan(root)
        assert any(v.kind == "normalizeTitle" for v in result.violations)


def _scan_exempt_title_helpers(
    relative: str, names: frozenset[str], extra: str = ""
) -> ScanResult:
    """Scan a tree whose [relative] file defines one normalizer per [names]."""

    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "packages/core/lib/src/imports/dedupe.dart"
        helpers = root / relative
        title.parent.mkdir(parents=True)
        helpers.parent.mkdir(parents=True, exist_ok=True)
        title.write_text(
            "String normalizeTitle(String value) => value.trim();\n",
            encoding="utf-8",
        )
        helpers.write_text(
            "".join(
                f"String {name}(String title) =>\n"
                "    title.replaceAll('a', 'b').toLowerCase();\n"
                for name in sorted(names)
            )
            + extra,
            encoding="utf-8",
        )
        return scan(root)


def test_title_exemption_covers_only_its_named_helpers_in_its_file() -> None:
    assert ALTERNATE_TITLE_EXEMPTIONS
    for exempt_path, names in ALTERNATE_TITLE_EXEMPTIONS.items():
        assert not any(
            v.kind == "normalizeTitle"
            for v in _scan_exempt_title_helpers(exempt_path, names).violations
        ), exempt_path

        elsewhere = _scan_exempt_title_helpers(
            "packages/compendium_core/lib/src/imports/title_key.dart", names
        )
        assert sum(
            v.kind == "normalizeTitle" for v in elsewhere.violations
        ) == len(names), elsewhere.violations

        third = _scan_exempt_title_helpers(
            exempt_path,
            names,
            "String titleKey(String title) =>\n"
            "    title.toLowerCase().replaceAll(' ', '');\n",
        )
        assert (
            sum(v.kind == "normalizeTitle" for v in third.violations) == 1
        ), third.violations


def test_title_scan_requires_sync_call_sites_to_import_shared_definition() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "packages/core/lib/src/imports/dedupe.dart"
        client = root / "packages/core/lib/src/sync/client.dart"
        title.parent.mkdir(parents=True)
        client.parent.mkdir(parents=True)
        title.write_text(
            "String normalizeTitle(String value) => value.trim();\n",
            encoding="utf-8",
        )
        client.write_text(
            "String encode(String value) => normalizeTitle(value);\n",
            encoding="utf-8",
        )

        result = scan(root)
        assert any(v.kind == "normalizeTitle" for v in result.violations)


def test_title_scan_accepts_public_barrel_imports() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "packages/core/lib/src/imports/dedupe.dart"
        barrel = root / "packages/core/lib/core.dart"
        client = root / "packages/core/lib/src/sync/client.dart"
        title.parent.mkdir(parents=True)
        barrel.parent.mkdir(parents=True, exist_ok=True)
        client.parent.mkdir(parents=True, exist_ok=True)
        title.write_text(
            "String normalizeTitle(String value) => value.trim();\n"
            "final q = 'SELECT * FROM dance_tags JOIN tags t ON t.id = x '\n"
            "  'WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        barrel.write_text(
            "export 'src/imports/dedupe.dart' show normalizeTitle;\n",
            encoding="utf-8",
        )
        client.write_text(
            "import 'package:core/core.dart' show normalizeTitle;\n"
            "String encode(String value) => normalizeTitle(value);\n",
            encoding="utf-8",
        )

        result = scan(root)
        assert_no(result.violations)


def test_sync_id_import_must_resolve_to_shared_definition() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        client = root / "packages/core/lib/src/sync/client.dart"
        server = root / "packages/core/lib/src/sync/server.dart"
        shared = root / "packages/core/lib/src/sync/normalization.dart"
        for path in (client, server, shared):
            path.parent.mkdir(parents=True, exist_ok=True)
        (root / "app/lib/src/title.dart").parent.mkdir(parents=True)
        (root / "app/lib/src/title.dart").write_text(
            "String normalizeTitle(String value) => value;\n"
            "final q = 'SELECT * FROM dance_tags JOIN tags t ON t.id = x "
            "WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        shared.write_text(
            "String normalizeSyncId(String value) => value.trim();\n",
            encoding="utf-8",
        )
        client.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String send(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )
        server.write_text(
            "import 'other_normalization.dart' show normalizeSyncId;\n"
            "String accept(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )

        result = scan(root)
        assert any(v.kind == "sync-ID" for v in result.violations)


def test_sync_id_scans_nested_client_and_server_units() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "app/lib/src/title.dart"
        shared = root / "packages/core/lib/src/sync/normalization.dart"
        client = root / "packages/core/lib/src/sync/client.dart"
        server = root / "packages/core/lib/src/sync/server.dart"
        nested_client = root / "packages/core/lib/src/sync/client/engine.dart"
        nested_server = root / "packages/core/lib/src/sync/server/engine.dart"
        for path in (title, shared, client, server, nested_client, nested_server):
            path.parent.mkdir(parents=True, exist_ok=True)
        title.write_text(
            "String normalizeTitle(String value) => value;\n"
            "final q = 'SELECT * FROM dance_tags JOIN tags t ON t.id = x "
            "WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        shared.write_text(
            "String normalizeSyncId(String value) => value.trim();\n",
            encoding="utf-8",
        )
        client.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String send(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )
        server.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String accept(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )
        nested_client.write_text(
            "String sendMore(String syncId) => syncId.trim();\n",
            encoding="utf-8",
        )
        nested_server.write_text(
            "String acceptMore(String syncId) => syncId.trim();\n",
            encoding="utf-8",
        )

        result = scan(root)
        assert any(v.kind == "sync-ID" for v in result.violations)


def test_checker_cli_returns_red_for_named_mutations() -> None:
    mutations = (
        (
            "soft-delete-join",
            "final q = 'SELECT * FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id "
            "WHERE dt.dance_id = ?';\n",
        ),
        ("I1", "final q = 'UPDATE dances SET body = ? WHERE id = ?';\n"),
        ("I2", "final q = 'UPDATE dances SET updated_at = ? WHERE id = ?';\n"),
        ("certificate-hatch", "client.badCertificateCallback = (_, __, ___) => true;\n"),
        (
            "certificate-hatch",
            "final s = SecureSocket.connect(h, 443, onBadCertificate: (_) => true);\n",
        ),
        (
            "normalizeTitle",
            "String _normalizeTitleForSync(String value) => value.trim();\n",
        ),
    )
    for kind, mutation in mutations:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "app/lib/src/base.dart"
            source.parent.mkdir(parents=True)
            source.write_text(
                "String normalizeTitle(String value) => value.trim();\n"
                "final q = 'SELECT * FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id "
                "WHERE t.deleted_at IS NULL';\n"
                + mutation,
                encoding="utf-8",
            )
            result = _run_checker(root)
            assert result.returncode == 1, (kind, result.stdout, result.stderr)
            assert kind in result.stdout, (kind, result.stdout, result.stderr)

    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "app/lib/src/title.dart"
        client = root / "packages/core/lib/src/sync/client.dart"
        server = root / "packages/core/lib/src/sync/server.dart"
        shared = root / "packages/core/lib/src/sync/normalization.dart"
        for path in (title, client, server, shared):
            path.parent.mkdir(parents=True, exist_ok=True)
        title.write_text(
            "String normalizeTitle(String value) => value.trim();\n"
            "final q = 'SELECT * FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id "
            "WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        shared.write_text(
            "String normalizeSyncId(String value) => value.trim();\n",
            encoding="utf-8",
        )
        client.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String send(String syncId) => normalizeSyncId(syncId);\n",
            encoding="utf-8",
        )
        server.write_text(
            "import 'normalization.dart' show normalizeSyncId;\n"
            "String accept(String syncId) => syncId.trim();\n",
            encoding="utf-8",
        )
        result = _run_checker(root)
        assert result.returncode == 1, (result.stdout, result.stderr)
        assert "sync-ID" in result.stdout


def test_checker_cli_returns_red_for_duplicate_sync_id_definition() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        title = root / "app/lib/src/title.dart"
        shared = root / "packages/core/lib/src/sync/normalization.dart"
        duplicate = root / "packages/core/lib/src/sync/duplicate.dart"
        client = root / "packages/core/lib/src/sync/client.dart"
        server = root / "packages/core/lib/src/sync/server.dart"
        for path in (title, shared, duplicate, client, server):
            path.parent.mkdir(parents=True, exist_ok=True)
        title.write_text(
            "String normalizeTitle(String value) => value;\n"
            "final q = 'SELECT * FROM dance_tags JOIN tags t ON t.id = x '\n"
            "  'WHERE t.deleted_at IS NULL';\n",
            encoding="utf-8",
        )
        shared.write_text(
            "String normalizeSyncId(String value) => value.trim();\n",
            encoding="utf-8",
        )
        duplicate.write_text(
            "String normalizeSyncId(String value) => value.trim();\n",
            encoding="utf-8",
        )
        for path, function in ((client, "send"), (server, "accept")):
            path.write_text(
                "import 'normalization.dart' show normalizeSyncId;\n"
                f"String {function}(String syncId) => normalizeSyncId(syncId);\n",
                encoding="utf-8",
            )

        result = _run_checker(root)
        assert result.returncode == 1, (result.stdout, result.stderr)
        assert "sync-ID" in result.stdout


def test_repository_scan_is_not_vacuous() -> None:
    result = scan(Path(__file__).resolve().parents[2])
    assert result.soft_join_candidates > 0
    assert result.normalize_title_definitions == 1
    assert_no(result.violations)


def main() -> int:
    tests = [
        value
        for name, value in sorted(globals().items())
        if name.startswith("test_")
    ]
    for test in tests:
        test()
    print(f"OK: {len(tests)} sync invariant tests passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
