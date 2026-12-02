#!/usr/bin/env python3
"""Offline tests for choosing the Dart test files a change reaches."""

from __future__ import annotations

import contextlib
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import select_dart_tests as selection  # noqa: E402
from select_dart_tests import declared_names, directives, load, narrow  # noqa: E402

CORE = "packages/core"
APP = "app"
BARREL = "export 'src/alpha.dart';\nexport 'src/beta.dart';\n"


@contextlib.contextmanager
def workspace(
    files: dict[str, str | bytes],
    packages=((CORE, "core"), (APP, "app")),
    earlier=None,
):
    """A throwaway tree holding `files`, loaded as a Workspace of `packages`.
    `earlier` is what some of them held before the change being chosen for."""
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        for package, name in packages:
            (root / package).mkdir(parents=True, exist_ok=True)
            (root / package / "pubspec.yaml").write_text(
                f"name: {name}\nenvironment:\n  sdk: ^3.0.0\n", encoding="utf-8"
            )
        for path, text in files.items():
            target = root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            if isinstance(text, bytes):
                target.write_bytes(text)
            else:
                target.write_text(text, encoding="utf-8")
        listed = [path for path in files if path.endswith(".dart")]
        yield load(root, [package for package, _ in packages], listed, earlier)


def chosen(files: dict[str, str], changed: list[str], package: str = CORE):
    with workspace(files) as loaded:
        return narrow(loaded, package, changed)[0]


def test_declared_names_reads_every_kind_of_top_level_declaration() -> None:
    cases = {
        "void run() {}": {"run"},
        "Future<void> load(int a, {int b = 1}) async {}": {"load"},
        "String describe() => 'x';": {"describe"},
        "T first<T extends Comparable<T>>(List<T> items) => items.first;": {"first"},
        "(int, String) pair() => (1, 'a');": {"pair"},
        "void Function(int) handler() => (_) {};": {"handler"},
        "int get count => 1;": {"count"},
        "int get total {\n  return 1;\n}": {"total"},
        "set level(int value) {}": {"level"},
        "external int measure();": {"measure"},
        "const limit = 3;": {"limit"},
        "final Map<String, List<int>> table = {};": {"table"},
        "late final Foo? maybe;": {"maybe"},
        "int a = 1, b = 2, c;": {"a", "b", "c"},
        "var first, second;": {"first", "second"},
        "void Function(int)? callback;": {"callback"},
        "typedef Json = Map<String, Object?>;": {"Json"},
        "typedef Fold<T> = T Function(T, T);": {"Fold"},
        "typedef void Legacy(int value);": {"Legacy"},
        "class Plain {}": {"Plain"},
        "abstract base class Shape<T> extends Base<T> with A, B implements C, D {}": {"Shape"},
        "sealed class Result {}": {"Result"},
        "final class Leaf extends Result {}": {"Leaf"},
        "mixin class Both {}": {"Both"},
        "base mixin Walks on Animal, Named {}": {"Walks"},
        "class Alias = Base with Mixin, Other;": {"Alias"},
        "enum Colour implements Named { red, green; const Colour(); }": {"Colour"},
        "extension type Metres(int value) implements int {}": {"Metres"},
        "extension type const Id._(String raw) {}": {"Id"},
        "@immutable\n@Deprecated('use Other')\nclass Marked {}": {"Marked"},
        "@pragma('vm:entry-point')\nvoid entry() {}": {"entry"},
        "@meta.visibleForTesting\nint probe = 0;": {"probe"},
    }
    for source, expected in cases.items():
        assert declared_names(source) == expected, (source, declared_names(source))


def test_declared_names_are_only_the_names_declared() -> None:
    """Each of these has a name in a position that looks declared -- before a
    `(`, a `,` or a `;` -- and belongs to another library. Counting one would
    make every importer that writes `String` or `Widget` a user of this file,
    which selects every test."""
    cases = {
        "final Map<String, int> counts = <String, int>{};": {"counts"},
        "final origin = Point(0, 0), unit = other;": {"origin", "unit"},
        "const total = first + second;": {"total"},
        "final cached = compute(seed);": {"cached"},
        "List<Widget> build(Context c) => [Text(c.name), Icon(c.icon)];": {"build"},
        "class Screen extends StatelessWidget implements Listenable, Diagnosticable {}": {
            "Screen"
        },
        "void run() { helper(); final local = 1; }": {"run"},
        "int pick() => flag ? one : two;": {"pick"},
        "const names = <String>['a', 'b'];": {"names"},
        "final lookup = table.entries.first;": {"lookup"},
        "String text() => '${inner('a', {1: 2})} } class Fake {';": {"text"},
        # The quote inside the interpolation belongs to the string inside it.
        "String wrap() => '${quoted(\"'\")}';\nclass After {}": {"wrap", "After"},
        "const sql = '''\nclass Fake { void fake() {} }\n''';": {"sql"},
        "const raw = r'\\'; class Real {}": {"raw", "Real"},
        "/* class Gone { /* nested */ } */ class Kept {}": {"Kept"},
        "// class Gone {}\nclass Kept {}": {"Kept"},
        # A function type is no declaration named `Function`, and a body's
        # modifier none named `async`. Both are words Dart reserves, so taking
        # either for a name would leave the library unaccounted for.
        "final void Function(int) onTap = handler;": {"onTap"},
        "R Function<R>(R) pick = choose;": {"pick"},
        "Future<int> load() async => 1;": {"load"},
        # A `}` inside an initialiser does not end the declaration.
        "final size = {1}.length + other;": {"size"},
        # A brace inside an interpolation does not end the interpolation: read
        # as if it did, the `(` here is code, and hides what follows it.
        "final a = '${ {1: 2}['('] }'; class Seen {} final c = '${ {1: 2}[')'] }';": {
            "a",
            "Seen",
            "c",
        },
    }
    for source, expected in cases.items():
        assert declared_names(source) == expected, (source, declared_names(source))


def test_private_names_are_declared_to_no_one_else() -> None:
    assert declared_names("class _Hidden {}\nint _count = 0;\nvoid _run() {}") == set()
    assert declared_names("class Shown {}\nclass _Hidden {}") == {"Shown"}


def test_a_named_extension_declares_its_members() -> None:
    """`value.label` uses the extension without writing `Labels`, so the
    member's name has to count as one the library declares."""
    source = (
        "extension Labels on Colour {\n"
        "  String get label => name;\n"
        "  static const fallback = 'x';\n"
        "  bool matches(Colour other) => this == other;\n"
        "  set hint(String value) {}\n"
        "}\n"
    )
    assert declared_names(source) == {"Labels", "label", "fallback", "matches", "hint"}
    # `on String` must not make `String` a declared name.
    assert declared_names("extension Shout on String { String get loud => this; }") == {
        "Shout",
        "loud",
    }
    assert declared_names("extension Tidy<T> on List<T> { T get one => first; }") == {
        "Tidy",
        "one",
    }


def test_an_extension_no_other_library_can_use_declares_nothing() -> None:
    assert declared_names("extension on Colour { String get label => name; }") == set()
    assert declared_names("extension <T> on List<T> { T get one => first; }") == set()
    assert declared_names("extension _Local on Colour { String get label => name; }") == set()


def test_what_cannot_be_accounted_for_is_everyones_dependency() -> None:
    """None is "every importer uses this file". Each case is a use that leaves
    no name in the importer, or a declaration whose name was not found."""
    cases = {
        "an extension operator": "extension Sum on Money { Money operator +(Money o) => this; }",
        "an extension call()": "extension Run on Task { void call() {} }",
        "a variable named by a contextual keyword": "int type = 0;",
        "a function named by one": "void show() {}",
        "an unclosed body": "class Open {",
        "an unclosed string": "const text = 'abc;",
        "an unclosed comment": "/* class A {}",
        "a stray closing brace": "}",
    }
    for name, source in cases.items():
        assert declared_names(source) is None, (name, declared_names(source))
    # Controls: the same shapes, written so that they can be accounted for.
    assert declared_names("extension Sum on Money { Money plus(Money o) => this; }") == {
        "Sum",
        "plus",
    }
    assert declared_names("int kind = 0;\nvoid reveal() {}") == {"kind", "reveal"}


def test_a_keyword_name_is_not_dropped_from_among_ordinary_ones() -> None:
    """`type`, `of` and `show` are words Dart lets a variable be called. One of
    them beside a name that reads plainly used to be left out and the rest
    kept, so a test that used it through an export was not chosen."""
    cases = {
        "in a variable list": "const type = 'a', fallback = 'b';",
        "later in the list": "const fallback = 'b', type = 'a';",
        "in an extension": "extension E on int { static const int type = 1; int get show => 2; }",
        "beside a plain member": "extension E on int { int get plain => 1; int get show => 2; }",
        "a function": "int plain() => 1;\nString of(String name) => name;",
    }
    for name, source in cases.items():
        assert declared_names(source) is None, (name, declared_names(source))
    # Controls: the words this reader meets where a name could stand without
    # their being one. They are not names, and do not make the rest unknown.
    assert declared_names(
        "void Function(int) handler = print;\n"
        "int Function<T>(T) generic = pick;\n"
        "Future<void> run() async => wait();\n"
        "Stream<int> count() async* {}\n"
        "Future<int> get total async => 42;\n"
    ) == {"handler", "generic", "run", "count", "total"}
    assert declared_names(
        "extension Sums on Ledger { Future<int> get total async => 42; }"
    ) == {"Sums", "total"}
    # A getter that is itself called `async` leaves a declaration with no
    # name to be found, which is not one that declares nothing.
    assert declared_names("int get plain => 1;\nint get async => 2;") is None


def test_directives_are_read_with_every_uri_they_name() -> None:
    source = (
        "// import 'commented.dart';\n"
        "/* export 'blocked.dart'; */\n"
        "@TestOn('vm')\n"
        "@Timeout(Duration(seconds: 45))\n"
        "library;\n"
        "\n"
        "import 'dart:io';\n"
        "import 'package:core/core.dart' as core show A, B;\n"
        "import 'stub.dart'\n"
        "    if (dart.library.io) 'io.dart'\n"
        "    if (dart.library.js_interop == 'true') 'web.dart';\n"
        'export "src/a.dart" hide C;\n'
        "part 'model.g.dart';\n"
        "\n"
        "const template = '''\nimport 'not_a_directive.dart';\n''';\n"
        "class After { String part = 'of this'; }\n"
        # Below the top level nothing is a directive, whatever it is called.
        "class part {}\nvoid named() { part of = part(); }\n"
    )
    assert directives(source) == [
        ("library", ()),
        ("import", ("dart:io",)),
        ("import", ("package:core/core.dart",)),
        ("import", ("stub.dart", "io.dart", "web.dart")),
        ("export", ("src/a.dart",)),
        ("part", ("model.g.dart",)),
    ], directives(source)
    assert directives("part of 'model.dart';\nclass A {}") == [("part", ("model.dart",))]
    assert directives("part of some.library;\nclass A {}") == [("part", ())]
    assert directives("library named.one;\nimport r'raw.dart';") == [
        ("library", ()),
        ("import", ("raw.dart",)),
    ]
    assert directives("#!/usr/bin/env dart\nimport 'a.dart';\nvoid main() {}") == [
        ("import", ("a.dart",))
    ], "a script's first line is a comment to Dart"


def test_a_directive_past_the_first_declaration_is_a_file_misread() -> None:
    """Dart allows none there, so one found there means reading stopped early,
    at something before the directives that was taken for a declaration. An
    annotation with type arguments is one such thing. The directives read so
    far are then not all of them, and a graph missing an import leaves tests
    out without a word."""
    misread = {
        "an annotation this reader does not follow": (
            "@Tag<int>()\nlibrary;\nimport 'alpha.dart';\nclass A {}\n"
        ),
        "an import": "class A {}\nimport 'alpha.dart';\n",
        "an export": "class A {}\nexport 'alpha.dart';\n",
        "a part": "class A {}\npart 'alpha.dart';\n",
        "a part of": "class A {}\npart of 'alpha.dart';\n",
        "a part of a named library": "class A {}\npart of some.library;\n",
        "an import after an expression has ended": (
            "int one() => 1;\nfinal two = 2;\nimport 'alpha.dart';\n"
        ),
    }
    for name, source in misread.items():
        try:
            found = directives(source)
        except selection._Unbalanced:
            pass
        else:
            raise AssertionError(f"{name} was read as {found}")
        files = dict(TESTS)
        files[f"{CORE}/lib/src/odd.dart"] = source
        why = whole_suite(files, [f"{CORE}/lib/src/alpha.dart"])
        assert why == f"{CORE}/lib/src/odd.dart does not read as Dart", (name, why)
    # Control: inside an expression these words are variables. Dart lets
    # `part`, `import`, `export` and `of` name one, and the operators between
    # a variable and a string are not tokens this reader keeps.
    legal = (
        "String label(String part) => part + ' part';\n"
        "final joined = flag ? export : 'none', other = import ?? 'x';\n"
        "String both(String part, String of) => part + of;\n"
        "class A {}\n"
    )
    assert directives("import 'alpha.dart';\n" + legal) == [("import", ("alpha.dart",))]


TESTS = {
    f"{CORE}/lib/core.dart": BARREL,
    f"{CORE}/lib/src/alpha.dart": "class Alpha {}\n",
    f"{CORE}/lib/src/beta.dart": "import 'gamma.dart';\nclass Beta { final g = Gamma(); }\n",
    f"{CORE}/lib/src/gamma.dart": "class Gamma {}\n",
    f"{CORE}/test/alpha_test.dart": (
        "import 'package:core/core.dart';\nvoid main() { Alpha(); }\n"
    ),
    f"{CORE}/test/beta_test.dart": (
        "import 'package:core/core.dart';\nvoid main() { Beta(); }\n"
    ),
    f"{CORE}/test/direct_test.dart": (
        "import '../lib/src/gamma.dart';\nvoid main() { Gamma(); }\n"
    ),
    f"{CORE}/test/none_test.dart": "void main() {}\n",
}


def test_a_changed_file_selects_the_tests_that_import_it() -> None:
    assert chosen(TESTS, [f"{CORE}/lib/src/gamma.dart"]) == (
        f"{CORE}/test/beta_test.dart",  # through beta.dart, which imports it
        f"{CORE}/test/direct_test.dart",
    )
    assert chosen(TESTS, [f"{CORE}/test/none_test.dart"]) == (
        f"{CORE}/test/none_test.dart",
    ), "a changed test file is itself to run"


def test_an_export_is_followed_only_to_what_the_importer_names() -> None:
    """Both tests import the barrel that exports both libraries. Following the
    export itself would select both for a change to either."""
    assert chosen(TESTS, [f"{CORE}/lib/src/alpha.dart"]) == (f"{CORE}/test/alpha_test.dart",)
    assert chosen(TESTS, [f"{CORE}/lib/src/beta.dart"]) == (f"{CORE}/test/beta_test.dart",)


def test_a_change_to_the_exporting_file_selects_every_importer() -> None:
    assert chosen(TESTS, [f"{CORE}/lib/core.dart"]) == (
        f"{CORE}/test/alpha_test.dart",
        f"{CORE}/test/beta_test.dart",
    )


def test_a_name_in_a_string_or_a_comment_still_counts_as_mentioned() -> None:
    files = dict(TESTS)
    files[f"{CORE}/test/alpha_test.dart"] = (
        "import 'package:core/core.dart';\n// Beta is covered elsewhere\nvoid main() { Alpha(); }\n"
    )
    assert chosen(files, [f"{CORE}/lib/src/beta.dart"]) == (
        f"{CORE}/test/alpha_test.dart",
        f"{CORE}/test/beta_test.dart",
    )


def test_an_export_of_an_export_is_followed_by_name_through_both() -> None:
    files = {
        f"{CORE}/lib/core.dart": "export 'src/models.dart';\nexport 'src/other.dart';\n",
        f"{CORE}/lib/src/models.dart": "export 'dance.dart';\nclass Models {}\n",
        f"{CORE}/lib/src/dance.dart": "class Dance {}\n",
        f"{CORE}/lib/src/other.dart": "class Other {}\n",
        f"{CORE}/test/dance_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Dance(); }\n"
        ),
        f"{CORE}/test/other_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Other(); }\n"
        ),
    }
    only_dance = (f"{CORE}/test/dance_test.dart",)
    assert chosen(files, [f"{CORE}/lib/src/dance.dart"]) == only_dance
    # models.dart is what hands Dance on: changing its exports changes what
    # the importer sees, though the importer names nothing models.dart declares.
    assert chosen(files, [f"{CORE}/lib/src/models.dart"]) == only_dance


def test_an_extension_member_selects_the_test_that_uses_it() -> None:
    files = {
        f"{CORE}/lib/core.dart": "export 'src/labels.dart';\nexport 'src/alpha.dart';\n",
        f"{CORE}/lib/src/alpha.dart": "class Alpha {}\n",
        f"{CORE}/lib/src/labels.dart": (
            "extension Labels on Object { String get label => '$this'; }\n"
        ),
        f"{CORE}/test/uses_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Alpha().label; }\n"
        ),
        f"{CORE}/test/plain_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Alpha(); }\n"
        ),
    }
    assert chosen(files, [f"{CORE}/lib/src/labels.dart"]) == (f"{CORE}/test/uses_test.dart",)


def test_a_library_that_cannot_be_accounted_for_selects_every_importer() -> None:
    files = {
        f"{CORE}/lib/core.dart": "export 'src/sums.dart';\nexport 'src/alpha.dart';\n",
        f"{CORE}/lib/src/alpha.dart": "class Alpha {}\n",
        f"{CORE}/lib/src/sums.dart": (
            "extension Sums on Alpha { Alpha operator +(Alpha o) => this; }\n"
        ),
        f"{CORE}/test/adds_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Alpha() + Alpha(); }\n"
        ),
        f"{CORE}/test/none_test.dart": "void main() {}\n",
    }
    assert chosen(files, [f"{CORE}/lib/src/sums.dart"]) == (f"{CORE}/test/adds_test.dart",)


def test_a_part_is_one_library_with_the_file_it_belongs_to() -> None:
    files = {
        f"{CORE}/lib/core.dart": "export 'src/store.dart';\nexport 'src/alpha.dart';\n",
        f"{CORE}/lib/src/alpha.dart": "class Alpha {}\n",
        f"{CORE}/lib/src/store.dart": (
            "import '../core.dart';\npart 'store.g.dart';\nclass Store {}\n"
        ),
        # The generated half declares a name of its own, and is where the
        # library's only mention of Alpha is.
        f"{CORE}/lib/src/store.g.dart": (
            "part of 'store.dart';\nclass Rows { final a = Alpha(); }\n"
        ),
        f"{CORE}/test/store_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Store(); }\n"
        ),
        f"{CORE}/test/rows_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Rows(); }\n"
        ),
        f"{CORE}/test/none_test.dart": "void main() {}\n",
    }
    both = (f"{CORE}/test/rows_test.dart", f"{CORE}/test/store_test.dart")
    assert chosen(files, [f"{CORE}/lib/src/store.g.dart"]) == both
    assert chosen(files, [f"{CORE}/lib/src/store.dart"]) == both
    assert chosen(files, [f"{CORE}/lib/src/alpha.dart"]) == both, (
        "the part's mention of Alpha is the library's"
    )


def test_a_package_uri_reaches_another_package_and_a_configured_import_every_file() -> None:
    files = {
        f"{CORE}/lib/core.dart": "class Core {}\n",
        f"{APP}/lib/screen.dart": "import 'package:core/core.dart';\nclass Screen {}\n",
        f"{APP}/lib/stub.dart": "class Stub {}\n",
        f"{APP}/lib/io.dart": "class Io {}\n",
        f"{APP}/test/screen_test.dart": (
            "import 'package:app/screen.dart';\nvoid main() { Screen(); }\n"
        ),
        f"{APP}/test/platform_test.dart": (
            "import 'package:app/stub.dart' if (dart.library.io) 'package:app/io.dart';\n"
            "import 'package:flutter_test/flutter_test.dart';\nvoid main() {}\n"
        ),
        f"{APP}/test/none_test.dart": "import 'dart:async';\nvoid main() {}\n",
    }
    assert chosen(files, [f"{CORE}/lib/core.dart"], APP) == (f"{APP}/test/screen_test.dart",)
    assert chosen(files, [f"{APP}/lib/io.dart"], APP) == (f"{APP}/test/platform_test.dart",)
    assert chosen(files, [f"{APP}/lib/stub.dart"], APP) == (f"{APP}/test/platform_test.dart",)


def test_only_the_named_package_s_test_files_are_chosen() -> None:
    files = {
        f"{CORE}/lib/core.dart": "class Core {}\n",
        f"{CORE}/test/core_test.dart": "import 'package:core/core.dart';\nvoid main() {}\n",
        f"{CORE}/test/support/helper.dart": "import 'package:core/core.dart';\n",
        f"{CORE}/test/uses_helper_test.dart": "import 'support/helper.dart';\nvoid main() {}\n",
        f"{CORE}/test/none_test.dart": "void main() {}\n",
        f"{CORE}/tool/gen_test.dart": "import 'package:core/core.dart';\nvoid main() {}\n",
        f"{APP}/test/app_test.dart": "import 'package:core/core.dart';\nvoid main() {}\n",
    }
    assert chosen(files, [f"{CORE}/lib/core.dart"]) == (
        f"{CORE}/test/core_test.dart",
        f"{CORE}/test/uses_helper_test.dart",  # a helper is followed, not run
    )


READS = "import 'dart:io';\nvoid main() { Directory('lib').listSync(); }\n"


def readers(files: dict[str, str]) -> set[str]:
    with workspace(files) as loaded:
        return set(loaded.readers)


def test_a_test_that_reads_the_source_tree_always_runs() -> None:
    """It depends on files it never imports: a ratchet over `lib/` has to run
    when any of them changes."""
    files = dict(TESTS)
    files[f"{CORE}/test/scan_test.dart"] = READS
    assert chosen(files, [f"{CORE}/lib/src/alpha.dart"]) == (
        f"{CORE}/test/alpha_test.dart",
        f"{CORE}/test/scan_test.dart",
    )


def test_reading_the_tree_takes_dart_io_and_a_way_to_it() -> None:
    cases = {
        "a directory of sources": (READS, True),
        "the working directory": (
            "import 'dart:io';\nfinal root = Directory.current;\nvoid main() {}\n", True),
        "a path that climbs": (
            "import 'dart:io';\nfinal f = File('../app/pubspec.yaml');\nvoid main() {}\n", True),
        "a path joined up from parts": (
            "import 'dart:io';\nfinal f = File(p.join(root, 'lib', 'a.dart'));\nvoid main() {}\n",
            True),
        "the test directory itself": (
            "import 'dart:io';\nfinal d = Directory('test');\nvoid main() {}\n", True),
        "a temporary directory": (
            "import 'dart:io';\nfinal d = Directory.systemTemp.createTempSync('lib_x');\n"
            "void main() {}\n", False),
        "its own fixture": (
            "import 'dart:io';\nfinal f = File('test/fixtures/corpus.json');\nvoid main() {}\n",
            False),
        "a relative import that climbs": (
            "import 'dart:io';\nimport '../lib/src/alpha.dart';\nvoid main() {}\n", False),
        "a way to the tree and no dart:io": (
            "void main() { print('lib/src/alpha.dart'); }\n", False),
    }
    for name, (source, reads) in cases.items():
        files = dict(TESTS)
        files[f"{CORE}/test/case_test.dart"] = source
        found = f"{CORE}/test/case_test.dart" in readers(files)
        assert found == reads, name


def test_a_helper_and_the_test_that_calls_it_read_the_tree_between_them() -> None:
    """The file that lists a directory is rarely the one that names it."""
    files = dict(TESTS)
    files[f"{CORE}/test/support/scan.dart"] = (
        "import 'dart:io';\nList<File> dartFiles(String root) => [];\n"
    )
    files[f"{CORE}/test/uses_scan_test.dart"] = (
        "import 'support/scan.dart';\nvoid main() { dartFiles('lib'); }\n"
    )
    files[f"{CORE}/test/other_scan_test.dart"] = (
        "import 'support/scan.dart';\nvoid main() { dartFiles(tempPath); }\n"
    )
    assert readers(files) == {f"{CORE}/test/uses_scan_test.dart"}


def test_a_library_s_dart_io_does_not_make_its_tests_readers() -> None:
    """Library code reads what the app hands it. Only test-side code knows
    where the checkout is."""
    files = dict(TESTS)
    files[f"{CORE}/lib/src/alpha.dart"] = (
        "import 'dart:io';\nclass Alpha { final f = File('lib/a.dart'); }\n"
    )
    assert readers(files) == set()


def whole_suite(files: dict[str, str], changed: list[str]) -> str:
    with workspace(files) as loaded:
        tests, why = narrow(loaded, CORE, changed)
    assert tests is None, (tests, why)
    return why


def test_a_change_that_is_not_dart_source_runs_the_whole_suite() -> None:
    cases = {
        f"{CORE}/pubspec.yaml": "a manifest",
        f"{CORE}/test/fixtures/corpus.json": "a fixture",
        f"{CORE}/lib/l10n/app_en.arb": "a resource",
        "tools/gen/emit.dart": "Dart outside the workspace's packages",
        "pubspec.lock": "the lockfile",
        f"{CORE}/test/flutter_test_config.dart": "a file the test runner applies without an import",
    }
    files = dict(TESTS)
    files[f"{CORE}/test/flutter_test_config.dart"] = "void main() {}\n"
    for path, name in cases.items():
        why = whole_suite(files, [f"{CORE}/lib/src/alpha.dart", path])
        assert why == f"{path} is not Dart source the import graph follows", (name, why)


def test_a_dart_file_the_graph_was_not_given_runs_the_whole_suite() -> None:
    """On disk and under a package, but not among the files loaded: something
    git ignores, which nothing here has read."""
    with workspace(TESTS) as loaded:
        (loaded.root / CORE / "lib" / "ignored.dart").write_text("class I {}\n")
        tests, why = narrow(loaded, CORE, [f"{CORE}/lib/ignored.dart"])
    assert tests is None and "ignored.dart is not Dart source" in why, (tests, why)


def test_a_deleted_file_selects_nothing_by_itself() -> None:
    """Whatever imported it had to change with it, and is in the change."""
    assert chosen(TESTS, [f"{CORE}/lib/src/removed.dart"]) == ()
    assert chosen(
        TESTS, [f"{CORE}/lib/src/removed.dart", f"{CORE}/lib/src/alpha.dart"]
    ) == (f"{CORE}/test/alpha_test.dart",)


def test_an_import_of_a_file_that_is_not_there_runs_the_whole_suite() -> None:
    files = dict(TESTS)
    files[f"{CORE}/lib/src/alpha.dart"] = "import 'missing.dart';\nclass Alpha {}\n"
    why = whole_suite(files, [f"{CORE}/lib/src/gamma.dart"])
    assert why == (
        f"{CORE}/lib/src/alpha.dart names missing.dart, which is not a file here"
    ), why
    files[f"{CORE}/lib/src/alpha.dart"] = "import 'package:core/missing.dart';\nclass Alpha {}\n"
    assert "names package:core/missing.dart" in whole_suite(files, [f"{CORE}/lib/src/gamma.dart"])


def test_a_file_that_does_not_read_as_dart_runs_the_whole_suite() -> None:
    files = dict(TESTS)
    files[f"{CORE}/lib/src/alpha.dart"] = "/* never closed\nimport 'gamma.dart';\n"
    why = whole_suite(files, [f"{CORE}/lib/src/gamma.dart"])
    assert why == f"{CORE}/lib/src/alpha.dart does not read as Dart", why


def test_a_package_with_no_name_runs_the_whole_suite() -> None:
    with workspace(TESTS) as loaded:
        (loaded.root / CORE / "pubspec.yaml").write_text("description: nameless\n")
        again = load(loaded.root, loaded.directories, loaded.files)
        tests, why = narrow(again, CORE, [f"{CORE}/lib/src/gamma.dart"])
    assert tests is None and why == f"{CORE}/pubspec.yaml does not give a package name", why


def test_a_change_every_test_reaches_is_the_whole_suite() -> None:
    files = {
        f"{CORE}/lib/core.dart": "class Core {}\n",
        f"{CORE}/test/a_test.dart": "import 'package:core/core.dart';\nvoid main() {}\n",
        f"{CORE}/test/b_test.dart": READS,
    }
    why = whole_suite(files, [f"{CORE}/lib/core.dart"])
    assert why == "every test file imports what changed or reads the source tree", why


def test_the_reason_counts_what_was_chosen_and_why() -> None:
    files = dict(TESTS)
    files[f"{CORE}/test/scan_test.dart"] = READS
    with workspace(files) as loaded:
        tests, why = narrow(loaded, CORE, [f"{CORE}/lib/src/gamma.dart"])
    assert len(tests) == 3, tests
    assert why == "3 of 5 test files: 2 import what changed, 1 read the source tree", why


def test_a_name_the_changed_file_used_to_declare_still_selects() -> None:
    """Delete an extension from a file, and a call that named its member can
    go on compiling against another extension further up the type's hierarchy.
    The test then runs different code, and nothing in the file as it now is
    says that it ever depended on it. What the file declared before the change
    says so."""
    before = "extension DanceLabel on Dance { String get label => 'dance'; }\n"
    files = {
        f"{CORE}/lib/core.dart": "export 'src/base.dart';\nexport 'src/labels.dart';\n",
        f"{CORE}/lib/src/base.dart": (
            "class Entity {}\nclass Dance extends Entity {}\n"
            "extension EntityLabel on Entity { String get label => 'entity'; }\n"
        ),
        f"{CORE}/lib/src/labels.dart": "// nothing is declared here any more\n",
        f"{CORE}/test/label_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Dance().label; }\n"
        ),
        f"{CORE}/test/none_test.dart": "void main() {}\n",
    }
    labels = f"{CORE}/lib/src/labels.dart"
    with workspace(files, earlier={labels: before}) as loaded:
        assert narrow(loaded, CORE, [labels])[0] == (f"{CORE}/test/label_test.dart",)
    # What could not be read then may have declared anything: a file that was
    # not text, one that did not read as Dart, and one whose extension was
    # used through an operator, which no caller writes a name for.
    unreadable = (
        None,
        "class Open {",
        "extension DanceSum on Dance { Dance operator +(Dance other) => this; }\n",
    )
    for before in unreadable:
        with workspace(files, earlier={labels: before}) as loaded:
            chosen = narrow(loaded, CORE, [labels])[0]
        assert chosen == (f"{CORE}/test/label_test.dart",), (before, chosen)
    # Controls: with nothing known of the file's past, only its present
    # counts; and what it declared then is followed by name, as what it
    # declares now is.
    with workspace(files) as loaded:
        assert narrow(loaded, CORE, [labels])[0] == ()
    with workspace(files, earlier={labels: "class Unrelated {}\n"}) as loaded:
        assert narrow(loaded, CORE, [labels])[0] == ()


def test_a_part_that_leaves_its_library_takes_its_names_out_of_it() -> None:
    """The library's file changes by one `part` line, and the names it loses
    were never in that file's own text, then or now."""
    files = {
        f"{CORE}/lib/core.dart": "export 'src/base.dart';\nexport 'src/labels.dart';\n",
        f"{CORE}/lib/src/base.dart": (
            "class Entity {}\nclass Dance extends Entity {}\n"
            "extension EntityLabel on Entity { String get label => 'entity'; }\n"
        ),
        f"{CORE}/lib/src/labels.dart": "class Labels {}\n",
        f"{CORE}/lib/src/dance_label.dart": (
            "extension DanceLabel on Dance { String get label => 'dance'; }\n"
        ),
        f"{CORE}/test/label_test.dart": (
            "import 'package:core/core.dart';\nvoid main() { Dance().label; }\n"
        ),
        f"{CORE}/test/none_test.dart": "void main() {}\n",
    }
    labels = f"{CORE}/lib/src/labels.dart"
    part = f"{CORE}/lib/src/dance_label.dart"
    had_it = "part 'dance_label.dart';\nclass Labels {}\n"
    label_test = (f"{CORE}/test/label_test.dart",)
    # The part became a library of its own, which nothing exports.
    earlier = {labels: had_it, part: "part of 'labels.dart';\n" + files[part]}
    with workspace(files, earlier=earlier) as loaded:
        assert narrow(loaded, CORE, [labels, part])[0] == label_test
    # The part says `part of core.labels;`, and its file did not change.
    named = dict(files)
    named[part] = "part of core.labels;\n" + files[part]
    with workspace(named, earlier={labels: had_it}) as loaded:
        assert narrow(loaded, CORE, [labels])[0] == label_test
    # The part moved to another library.
    moved = dict(files)
    moved[f"{CORE}/lib/src/other.dart"] = "part 'dance_label.dart';\nclass Other {}\n"
    moved[part] = "part of 'other.dart';\n" + files[part]
    earlier = {labels: had_it, part: "part of 'labels.dart';\n" + files[part]}
    with workspace(moved, earlier=earlier) as loaded:
        chosen_tests = narrow(loaded, CORE, [labels, part, f"{CORE}/lib/src/other.dart"])[0]
    assert chosen_tests == label_test, chosen_tests
    # The library keeps another part: it still has parts, and one fewer.
    more = f"{CORE}/lib/src/more.dart"
    two = dict(files)
    two[labels] = "part 'more.dart';\nclass Labels {}\n"
    two[more] = "part of 'labels.dart';\nclass More {}\n"
    earlier = {
        labels: "part 'dance_label.dart';\npart 'more.dart';\nclass Labels {}\n",
        part: "part of 'labels.dart';\n" + files[part],
    }
    with workspace(two, earlier=earlier) as loaded:
        assert narrow(loaded, CORE, [labels, part])[0] == label_test
    # One part is swapped for another: as many parts as before, not the same.
    earlier = {labels: had_it, part: "part of 'labels.dart';\n" + files[part]}
    with workspace(two, earlier=earlier) as loaded:
        assert narrow(loaded, CORE, [labels, part, more])[0] == label_test
    # Control: a library whose parts are the ones it had is followed by name.
    kept = dict(files)
    kept[labels] = had_it + "// a comment\n"
    kept[part] = "part of 'labels.dart';\nclass Unused {}\n"
    with workspace(kept, earlier={labels: had_it}) as loaded:
        assert narrow(loaded, CORE, [labels])[0] == ()


def test_a_changed_file_that_exports_is_used_by_all_that_can_see_it() -> None:
    """What it stopped exporting cannot be listed, so a test that reached a
    name through it, and through a second export above it, is not told from
    one that did not."""
    files = {
        f"{CORE}/lib/core.dart": "export 'inner.dart';\n",
        f"{CORE}/lib/inner.dart": "export 'src/alpha.dart';\n",
        f"{CORE}/lib/src/alpha.dart": "class Alpha {}\n",
        f"{CORE}/test/outer_test.dart": "import 'package:core/core.dart';\nvoid main() {}\n",
        f"{CORE}/test/none_test.dart": "void main() {}\n",
    }
    inner = f"{CORE}/lib/inner.dart"
    was = "export 'src/alpha.dart';\nexport 'src/gone.dart';\n"
    with workspace(files, earlier={inner: was}) as loaded:
        assert narrow(loaded, CORE, [inner])[0] == (f"{CORE}/test/outer_test.dart",)
    # It exports now, whatever it did before.
    with workspace(files, earlier={inner: "class Inner {}\n"}) as loaded:
        assert narrow(loaded, CORE, [inner])[0] == (f"{CORE}/test/outer_test.dart",)
    # It exported before, whatever it does now.
    files[inner] = "class Inner {}\n"
    with workspace(files, earlier={inner: was}) as loaded:
        assert narrow(loaded, CORE, [inner])[0] == (f"{CORE}/test/outer_test.dart",)
    # Control: a changed file that never exported is followed by name.
    with workspace(files, earlier={inner: "class Inner {}\n"}) as loaded:
        assert narrow(loaded, CORE, [inner])[0] == ()


def test_a_deleted_part_runs_the_whole_suite() -> None:
    """Its names belonged to a library that is still here, and no longer says
    it ever had them."""
    gone = f"{CORE}/lib/src/alpha_part.dart"
    cases = {
        "a part": "part of 'alpha.dart';\nclass InPart {}\n",
        "a library that had parts": "part 'alpha_more.dart';\nclass Had {}\n",
        "a file that was not text": None,
        "a file that did not read as Dart": "class Open {",
    }
    for name, before in cases.items():
        with workspace(TESTS, earlier={gone: before}) as loaded:
            tests, why = narrow(loaded, CORE, [gone])
        assert tests is None, (name, tests)
        assert why == f"{gone} is gone, and may have been part of a library", (name, why)
    # Control: a deleted library takes its importers with it, or breaks them.
    with workspace(TESTS, earlier={gone: "class Alone {}\n"}) as loaded:
        assert narrow(loaded, CORE, [gone])[0] == ()


def test_what_a_test_config_imports_reaches_the_tests_it_applies_to() -> None:
    """`flutter test` runs `flutter_test_config.dart` around every test beside
    and below it, and no test imports it."""
    files = dict(TESTS)
    files[f"{CORE}/test/widgets/flutter_test_config.dart"] = (
        "import 'support/setup.dart';\nFuture<void> testExecutable(run) async { setUp(); await run(); }\n"
    )
    files[f"{CORE}/test/widgets/support/setup.dart"] = "void setUp() {}\n"
    files[f"{CORE}/test/widgets/panel_test.dart"] = "void main() {}\n"
    files[f"{CORE}/test/widgets/deep/leaf_test.dart"] = "void main() {}\n"
    assert chosen(files, [f"{CORE}/test/widgets/support/setup.dart"]) == (
        f"{CORE}/test/widgets/deep/leaf_test.dart",
        f"{CORE}/test/widgets/panel_test.dart",
    )
    # A config that reads the tree makes readers of the tests it runs around.
    files[f"{CORE}/test/widgets/support/setup.dart"] = (
        "import 'dart:io';\nvoid setUp() { Directory('lib').listSync(); }\n"
    )
    assert readers(files) == {
        f"{CORE}/test/widgets/deep/leaf_test.dart",
        f"{CORE}/test/widgets/panel_test.dart",
    }


def test_libraries_that_export_each_other_are_followed_once() -> None:
    files = {
        f"{CORE}/lib/a.dart": "export 'b.dart';\nclass A {}\n",
        f"{CORE}/lib/b.dart": "export 'a.dart';\nclass B {}\n",
        f"{CORE}/test/a_test.dart": "import 'package:core/a.dart';\nvoid main() { A(); }\n",
        f"{CORE}/test/b_test.dart": "import 'package:core/a.dart';\nvoid main() { B(); }\n",
        f"{CORE}/test/none_test.dart": "void main() {}\n",
    }
    tests = chosen(files, [f"{CORE}/lib/b.dart"])
    assert f"{CORE}/test/b_test.dart" in tests, tests
    assert f"{CORE}/test/none_test.dart" not in tests, tests


def test_a_file_that_is_not_text_runs_the_whole_suite() -> None:
    files: dict[str, str | bytes] = dict(TESTS)
    files[f"{CORE}/lib/src/latin.dart"] = "// caf\u00e9\nclass L {}\n".encode("latin-1")
    with workspace(files) as loaded:
        tests, why = narrow(loaded, CORE, [f"{CORE}/lib/src/alpha.dart"])
    assert tests is None and why.startswith(f"{CORE}/lib/src/latin.dart cannot be read"), why


def test_a_helper_under_another_package_s_tests_is_test_side_too() -> None:
    """The app's tests borrow a scanning helper from compendium_core's."""
    files = dict(TESTS)
    files[f"{CORE}/test/support/scan.dart"] = (
        "import 'dart:io';\nList<File> dartFiles(String root) => [];\n"
    )
    files[f"{APP}/test/borrow_test.dart"] = (
        "import '../../packages/core/test/support/scan.dart';\n"
        "void main() { dartFiles('lib'); }\n"
    )
    assert readers(files) == {f"{APP}/test/borrow_test.dart"}


def main() -> int:
    tests = [value for name, value in sorted(globals().items()) if name.startswith("test_")]
    for test in tests:
        test()
    print(f"OK: {len(tests)} dart test selection tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
