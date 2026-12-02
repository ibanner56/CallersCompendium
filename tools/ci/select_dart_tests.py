#!/usr/bin/env python3
"""Which Dart test files a change reaches, read from the sources' import graph.

`tools/preflight.py` runs a package's whole test suite unless this module can
name the test files a change reaches. A test file is reached by a changed Dart
file when it imports that file, directly or through the files it imports; a
test that imports none of what changed runs the same code as before the change.

Following every directive literally leaves almost nothing out: nearly every
compendium_core test file, and most of the app's libraries, import
`package:compendium_core/compendium_core.dart`, which exports the whole package.
So an `export` is followed by name instead. Importing a library depends on
that library's own file, and on a library it re-exports only when the importer
mentions a name that library declares. Dart runs nothing at import -- top-level
variables are initialised on first use -- so an exported library whose names an
importer never writes cannot change what the importer does. Reaching it some
other way (an object returned by a function, a superclass) goes through a
library that does write the name, and that library's imports are followed.

Everything here leans the same way: when it cannot be sure, it selects more.

- The names an importer "mentions" are every identifier in its text, comments
  and strings included.
- The names a library declares are read by `declared_names`, which returns
  None for a library it cannot account for declaration by declaration, and
  for one whose extension declares an operator or `call` (used without the
  name being written). Such a library counts as mentioned by every importer.
- Directives are read by the same lexer, from the top of the file to its first
  declaration, which is the only place Dart allows them.
- `narrow` returns None, meaning the whole suite, for a change it cannot place
  in the graph: a path that is not a Dart file of the workspace, or a
  directive naming a workspace file that does not exist.
- A test that reads the source tree at run time depends on files it does not
  import, and always runs (`Workspace.readers`).

What it does not see: a test that finds the source tree by a route
`names_the_tree` does not recognise.
"""

from __future__ import annotations

import posixpath
import re
from collections.abc import Iterable, Iterator, Mapping, Sequence
from dataclasses import dataclass
from pathlib import Path

IDENTIFIER = r"[A-Za-z_$][A-Za-z0-9_$]*"

_WORD = re.compile(IDENTIFIER)
_PUBSPEC_NAME = re.compile(r"^name:\s*([A-Za-z_][A-Za-z0-9_]*)\s*$", re.MULTILINE)

# How a test finds Dart sources it does not import: the working directory or
# the script's own location, a path that climbs with `..`, or a path through a
# directory that holds them (`'test'` itself, but not `'test/fixtures/a.json'`:
# that is a test naming its own fixture). Directories of other things --
# `assets`, `android`, an ARB file -- are left out on purpose: a change to a
# file that is not Dart already runs the whole suite. See `Workspace.readers`.
_TREE_ACCESS = re.compile(
    r"""Directory\s*\.\s*current|Platform\s*\.\s*(?:script|resolvedExecutable)"""
    r"""|\bresolvePackageUri\b|\bpackageConfig\b"""
    r"""|['"/\\]\.\.['"/\\]"""
    r"""|['"/\\](?:lib|bin|tool|benchmark|integration_test|packages|app|server)['"/\\]"""
    r"""|['"]test['"]"""
)
# A relative import climbs with `..` too, and is not a file access.
_DIRECTIVE_LINE = re.compile(r"^[ \t]*(?:import|export|part)\s[^;]*;", re.MULTILINE)

_STRING = '"'
_CODE = re.compile(
    r"""//[^\n]*|/\*|(?P<raw>r)?(?P<quote>'''|\"\"\"|'|")|(?P<number>\d\w*)|"""
    + IDENTIFIER
    + r"""|=>|[{}()\[\];,=<>@.]"""
)
# Inside a body nothing is declared at the top level, so only what moves the
# nesting depth is read there.
_NESTING = re.compile(
    r"""//[^\n]*|/\*|(?P<raw>r)?(?P<quote>'''|\"\"\"|'|")|[{}()\[\]]"""
)
_COMMENT_EDGE = re.compile(r"/\*|\*/")
_STRING_PART = {
    quote: re.compile(r"\\.|\$\{|" + re.escape(quote), re.DOTALL)
    for quote in ("'''", '"""', "'", '"')
}
_OPENERS = frozenset("{([")
_CLOSERS = frozenset("})]")

_DIRECTIVES = frozenset({"import", "export", "part", "library"})
_MODIFIERS = frozenset({"abstract", "base", "final", "interface", "sealed"})
_CLASS_LIKE = frozenset({"class", "mixin", "enum", "extension"})
# Words that can stand where a declared name would without being one: reserved
# words, built-in identifiers and contextual keywords. Dart lets several of
# them name a function or a variable; a declaration that yields only these is
# one `declared_names` reports it cannot account for, never one it skips.
_NOT_NAMES = frozenset(
    """
    abstract as assert async await base break case catch class const continue
    covariant default deferred do dynamic else enum export extends extension
    external factory false final finally for Function get hide if implements
    import in interface is late library mixin native new null of on operator
    part required rethrow return sealed set show static super switch sync this
    throw true try type typedef var void when while with yield
    """.split()
)


def _is_name(token: str | None) -> bool:
    return bool(token) and (token[0].isalpha() or token[0] in "_$")


def _after_block_comment(text: str, position: int) -> int | None:
    """Where a block comment opened just before `position` ends; they nest."""
    depth = 1
    while depth:
        match = _COMMENT_EDGE.search(text, position)
        if match is None:
            return None
        depth += 1 if match.group() == "/*" else -1
        position = match.end()
    return position


class _Unbalanced(Exception):
    """The text's brackets, quotes or comments do not close."""


def _lex(text: str) -> Iterator[tuple[int, str]]:
    """The code tokens of a Dart file down to one level of nesting, with depths.

    A bracket carries the depth it opens from, so a top-level body reads as
    `(0, "{")`, its members at depth 1, `(0, "}")`. Anything nested deeper is
    left out, as are comments. A string literal is one token: `_STRING` and
    then its text, or `_STRING` alone when it interpolates. Raises _Unbalanced
    at the point where the brackets, quotes or comments stop making sense.
    """
    depth = 0
    quote: str | None = None  # the string literal being read
    opened: int | None = None  # where the literal that will be a token began
    plain = True
    # Each `${` being read: the string it interrupts, and the braces open
    # inside it. Code in an interpolation declares nothing, so it is only
    # walked for where it ends.
    interpolations: list[list] = []
    position = 0
    while position < len(text):
        if quote is not None:
            match = _STRING_PART[quote].search(text, position)
            if match is None:
                raise _Unbalanced
            position = match.end()
            if match.group() == quote:
                quote = None
                if opened is not None and not interpolations:
                    yield depth, _STRING + (text[opened : match.start()] if plain else "")
                    opened = None
            elif match.group() == "${":
                interpolations.append([quote, 0])
                quote = None
                plain = False
            continue
        quiet = depth > 1 or bool(interpolations)
        match = (_NESTING if quiet else _CODE).search(text, position)
        if match is None:
            break
        position = match.end()
        token = match.group()
        if token.startswith("//") or (not quiet and match.group("number")):
            continue
        if token == "/*":
            end = _after_block_comment(text, position)
            if end is None:
                raise _Unbalanced
            position = end
            continue
        if match.group("quote"):
            if match.group("raw"):
                end = text.find(match.group("quote"), position)
                if end < 0:
                    raise _Unbalanced
                if not quiet:
                    yield depth, _STRING + text[position:end]
                position = end + len(match.group("quote"))
            else:
                quote = match.group("quote")
                if not quiet:
                    opened, plain = position, True
            continue
        if interpolations:
            frame = interpolations[-1]
            if token == "{":
                frame[1] += 1
            elif token == "}":
                if frame[1]:
                    frame[1] -= 1
                else:
                    quote = interpolations.pop()[0]
            continue
        if token in _OPENERS:
            if depth <= 1:
                yield depth, token
            depth += 1
        elif token in _CLOSERS:
            depth -= 1
            if depth < 0:
                raise _Unbalanced
            if depth <= 1:
                yield depth, token
        elif not quiet:
            yield depth, token
    if depth or quote is not None or interpolations:
        raise _Unbalanced


def directives(text: str) -> list[tuple[str, tuple[str, ...]]]:
    """A Dart file's `import`, `export` and `part` directives, with their URIs.

    A configured import (`import 'a.dart' if (dart.library.io) 'b.dart';`) has
    several, and `part of some.library;` none. Dart allows directives only
    before the first declaration, so reading stops there: text further down
    that looks like one is a string or a comment. Raises _Unbalanced if the
    file stops making sense before that point.
    """
    found: list[tuple[str, tuple[str, ...]]] = []
    kind: str | None = None
    uris: list[str] = []
    annotation = ""  # the last token of a leading `@annotation(...)`, while in one
    for depth, token in _lex(text):
        if depth:
            continue  # an annotation's arguments, a configuration's condition
        if kind is not None:
            if token == ";":
                found.append((kind, tuple(uris)))
                kind = None
            elif token.startswith(_STRING):
                uris.append(token[1:])
            continue
        if token == "@" or (annotation in ("@", ".") and _is_name(token)):
            annotation = token
            continue
        if annotation and (token in ".()" or annotation == "("):
            annotation = "" if token == ")" else token
            continue
        annotation = ""
        if token in _DIRECTIVES:
            kind, uris = token, []
        elif token != ";":
            break
    return found


def _declarations(
    tokens: Sequence[tuple[int, str]], start: int, end: int, depth: int
) -> Iterator[tuple[int, int]]:
    """The index ranges of the declarations at `depth` in `tokens[start:end]`.

    One ends at its `;`, or at the `}` of its body. A `}` after an `=` closes a
    literal in an initialiser instead (`final x = {...};`), and a default value
    cannot be mistaken for that `=`: parameters are one level further in.
    """
    first = start
    assigned = False
    for index in range(start, end):
        token_depth, token = tokens[index]
        if token_depth != depth:
            continue
        if token in ("=", "=>"):
            assigned = True
        elif token == ";" or (token == "}" and not assigned):
            yield first, index + 1
            first = index + 1
            assigned = False
    if first < end:
        yield first, end


def _after_metadata(head: Sequence[str]) -> int:
    """The index in `head` past any leading `@annotation(...)`s."""
    index = 0
    while index < len(head) and head[index] == "@":
        index += 2  # "@" and the annotation's name
        while index < len(head) and head[index] == ".":
            index += 2  # a prefix, or a named constructor
        if index < len(head) and head[index] == "(":
            index += 2  # its arguments are a level down: "(" then ")"
    return index


def _declared_by(head: Sequence[str]) -> set[str]:
    """The names a function, getter, setter, variable or typedef declares.

    `head` is the declaration's tokens at its own depth, metadata removed.
    Before the first `=` or `=>` it is modifiers, a type, and what is declared;
    type arguments are skipped by counting angle brackets, which are nothing
    else there. A declared name is then one followed by `(` (a function, or a
    record type's own parentheses having gone before it), by `=`, `,` or `;`
    (a variable, a typedef, an expression-bodied getter), by type parameters and
    then `(` or `=`, or one that follows `get` or `set`. After the `=` the only
    declarations left are a variable list's later entries: `a = 1, b = 2`.

    Words that are not names (`Function(`, `async =>`) match these shapes too
    and are removed by the caller.
    """
    names: set[str] = set()
    angle = 0
    owner: str | None = None  # the name whose type parameters are being skipped
    assigned = False
    for index, token in enumerate(head):
        before = head[index - 1] if index else None
        after = head[index + 1] if index + 1 < len(head) else None
        if assigned:
            if _is_name(token) and before == "," and after in ("=", ",", ";"):
                names.add(token)
        elif token in ("=", "=>"):
            assigned = True
        elif token == "<":
            if angle == 0:
                dotted = index > 1 and head[index - 2] == "."
                owner = before if _is_name(before) and not dotted else None
            angle += 1
        elif token == ">":
            angle = max(0, angle - 1)
            if angle == 0 and owner and after in ("(", "="):
                names.add(owner)
        elif angle == 0 and _is_name(token) and before != ".":
            if after in ("(", "=", "=>", ",", ";") or before in ("get", "set"):
                names.add(token)
    return names


def declared_names(text: str) -> frozenset[str] | None:
    """The public names a Dart file declares for other libraries to use.

    That is its top-level declarations, and the members of its named
    extensions: an extension member is found by its own name, without the
    extension's being written. Private names are left out, since no other
    library can write them.

    None means "treat every importer as using this file": the text does not
    lex, a declaration yields no name, or an extension declares an operator or
    `call`, which are used without any name appearing.
    """
    try:
        tokens = list(_lex(text))
    except _Unbalanced:
        return None
    names: set[str] = set()

    def declare(found: Iterable[str]) -> bool:
        found = {name for name in found if name not in _NOT_NAMES}
        names.update(name for name in found if not name.startswith("_"))
        return bool(found)

    for start, end in _declarations(tokens, 0, len(tokens), 0):
        head = [token for depth, token in tokens[start:end] if depth == 0]
        head = head[_after_metadata(head) :]
        if not head or head == [";"] or head[0] in _DIRECTIVES:
            continue
        index = 0
        kind = None
        while index < len(head) and head[index] in _MODIFIERS | _CLASS_LIKE:
            if head[index] in _CLASS_LIKE:
                kind = head[index]
            index += 1
        if kind is None:
            if not declare(_declared_by(head)):
                return None
            continue
        rest = head[index:] + [None, None]
        if kind == "extension" and rest[0] == "type":
            # extension type [const] Name(...): used through its name, like a class.
            name = rest[2] if rest[1] == "const" else rest[1]
        elif kind == "extension" and (rest[0] == "<" or rest[0] == "on"):
            if rest[1] == "on":
                return None  # an extension that is itself named `on`
            continue  # unnamed: usable only inside this library
        else:
            name = rest[0]
        if not _is_name(name) or name in _NOT_NAMES:
            return None
        declare([name])
        if kind != "extension" or rest[0] == "type" or name.startswith("_"):
            continue
        body = next(
            (i for i in range(start, end) if tokens[i] == (0, "{")), None
        )
        if body is None:
            return None
        for first, last in _declarations(tokens, body + 1, end - 1, 1):
            member = [token for depth, token in tokens[first:last] if depth == 1]
            member = member[_after_metadata(member) :]
            if not member or member == [";"]:
                continue
            found = _declared_by(member)
            if "operator" in member or "call" in found or not declare(found):
                return None
    return frozenset(names)


def names_the_tree(text: str) -> bool:
    """Whether a Dart file writes down a way to the workspace's sources:
    the working directory, the script's location, a path that climbs out with
    `..`, or a path through a directory that holds sources."""
    return bool(_TREE_ACCESS.search(_DIRECTIVE_LINE.sub("", text)))


@dataclass(frozen=True)
class Workspace:
    """The Dart files of the workspace's packages, and what uses what."""

    root: Path
    directories: tuple[str, ...]
    files: frozenset[str]
    # file -> the files that depend on it directly
    users: Mapping[str, frozenset[str]]
    # Test files that may read the workspace's sources as files -- a ratchet
    # over `lib/`, a check that every ARB key is used -- and so depend on files
    # they never import. Reading takes `dart:io` and a way to the tree; a test
    # has both when it and the test-side files it imports do between them, since
    # the helper that lists a directory is rarely the file that names it. A
    # test with `dart:io` and no way to the tree reads what it was handed: a
    # temporary directory, a fixture beside it.
    readers: frozenset[str]
    # why the graph cannot be trusted, if it cannot
    problems: tuple[str, ...]

    def reached_by(self, changed: Iterable[str]) -> set[str]:
        """`changed`, and every file that depends on one of them."""
        reached = {path for path in changed if path in self.files}
        frontier = list(reached)
        while frontier:
            for user in self.users.get(frontier.pop(), ()):
                if user not in reached:
                    reached.add(user)
                    frontier.append(user)
        return reached

    def follows(self, path: str) -> bool:
        """Whether a changed `path` is one the graph accounts for.

        A Dart file of a workspace package, read into the graph, or deleted:
        every importer of a deleted file had to change with it, or names a
        file that is not there, which `problems` reports.
        `flutter_test_config.dart` is not followed, because `flutter test`
        applies it to the tests beside and below it without any import.
        """
        if not path.endswith(".dart") or path.endswith("/flutter_test_config.dart"):
            return False
        if not any(path.startswith(f"{directory}/") for directory in self.directories):
            return False
        return path in self.files or not (self.root / path).exists()


def package_name(root: Path, directory: str) -> str | None:
    try:
        text = (root / directory / "pubspec.yaml").read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return None
    match = _PUBSPEC_NAME.search(text)
    return match.group(1) if match else None


def is_test_side(path: str, directories: Iterable[str]) -> bool:
    return any(path.startswith(f"{directory}/test/") for directory in directories)


def load(root: Path, directories: Sequence[str], files: Iterable[str]) -> Workspace:
    """Read `files` -- the Dart sources under the package `directories`, as
    repository-relative POSIX paths -- into a Workspace."""
    files = frozenset(path for path in files if path.endswith(".dart"))
    problems: list[str] = []
    packages: dict[str, str] = {}
    for directory in directories:
        name = package_name(root, directory)
        if name is None:
            problems.append(f"{directory}/pubspec.yaml does not give a package name")
        else:
            packages[name] = directory

    def resolve(source: str, uri: str) -> str | None:
        if uri.startswith("package:"):
            name, _, rest = uri[len("package:") :].partition("/")
            if name not in packages:
                # Third-party code changes with pubspec.lock, which is not a
                # Dart file, and so is never narrowed.
                return None
            target = posixpath.normpath(f"{packages[name]}/lib/{rest}")
        elif ":" in uri:
            return None
        else:
            target = posixpath.normpath(posixpath.join(posixpath.dirname(source), uri))
        if target not in files:
            problems.append(f"{source} names {uri}, which is not a file here")
            return None
        return target

    imports: dict[str, set[str]] = {path: set() for path in files}
    exports: dict[str, set[str]] = {path: set() for path in files}
    library: dict[str, set[str]] = {path: {path} for path in files}  # with its parts
    words: dict[str, set[str]] = {}
    texts: dict[str, str] = {}
    reads: set[str] = set()  # imports dart:io
    for path in sorted(files):
        try:
            text = (root / path).read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as error:
            problems.append(f"{path} cannot be read: {error}")
            continue
        texts[path] = text
        words[path] = set(_WORD.findall(text))
        try:
            found = directives(text)
        except _Unbalanced:
            problems.append(f"{path} does not read as Dart")
            continue
        for kind, uris in found:
            for uri in uris:
                if uri == "dart:io":
                    reads.add(path)
                    continue
                target = resolve(path, uri)
                if target is None:
                    continue
                if kind == "part":
                    # Either direction: a library and its parts are one unit.
                    library[path] |= library[target]
                    for member in library[path]:
                        library[member] = library[path]
                elif kind == "export":
                    exports[path].add(target)
                else:
                    imports[path].add(target)

    declared: dict[str, frozenset[str] | None] = {}

    def names(path: str) -> frozenset[str] | None:
        """What the library `path` belongs to declares, parts included."""
        if path not in declared:
            found: set[str] | None = set()
            for member in library[path]:
                part = declared_names(texts[member]) if member in texts else None
                if part is None:
                    found = None
                    break
                found |= part
            declared[path] = None if found is None else frozenset(found)
        return declared[path]

    def exported(target: str, mentioned: set[str]) -> set[str]:
        """The libraries `target` re-exports that `mentioned` names, each with
        every re-exporting library that hands it on."""
        below: dict[str, set[str]] = {}

        def used_below(path: str) -> set[str]:
            if path not in below:
                below[path] = set()  # an export that leads back here adds nothing
                used: set[str] = set()
                for child in exports[path]:
                    beyond = used_below(child)
                    declares = names(child)
                    if beyond or declares is None or not declares.isdisjoint(mentioned):
                        used.add(child)
                        used |= beyond
                below[path] = used
            return below[path]

        return used_below(target)

    users: dict[str, set[str]] = {path: set() for path in files}
    for path in files:
        unit = library[path]
        for member in unit:
            if member != path:
                users[member].add(path)
        if not imports[path]:
            continue
        mentioned: set[str] = set().union(*(words.get(member, set()) for member in unit))
        for target in imports[path]:
            users[target].add(path)
            if exports[target]:
                for used in exported(target, mentioned):
                    users[used].add(path)

    # What each test-side file imports from the test side, itself included.
    beside: dict[str, set[str]] = {
        path: {path} for path in files if is_test_side(path, directories)
    }
    for path, by in users.items():
        if path in beside:
            for user in by:
                if user in beside:
                    beside[user].add(path)

    def test_side(path: str) -> set[str]:
        seen = {path}
        frontier = [path]
        while frontier:
            for other in beside[frontier.pop()]:
                if other not in seen:
                    seen.add(other)
                    frontier.append(other)
        return seen

    ways = {path for path in beside if path in texts and names_the_tree(texts[path])}
    readers = set()
    for path in beside:
        if path.endswith("_test.dart"):
            unit = test_side(path)
            if not unit.isdisjoint(reads) and not unit.isdisjoint(ways):
                readers.add(path)

    return Workspace(
        root=root,
        directories=tuple(directories),
        files=files,
        users={path: frozenset(by) for path, by in users.items()},
        readers=frozenset(readers),
        problems=tuple(problems),
    )


def narrow(
    workspace: Workspace, directory: str, inputs: Sequence[str]
) -> tuple[tuple[str, ...] | None, str]:
    """The test files under `directory` a change can affect, and why those.

    `inputs` are the changed paths the suite answers for. The answer is None
    -- run the whole suite -- when the graph cannot be trusted, when an input
    is not a file the graph follows, or when nothing would be left out.
    Otherwise it is the test files that import a changed file, however
    indirectly, plus those that read the tree: sorted, repository-relative,
    and possibly empty.
    """
    if workspace.problems:
        return None, workspace.problems[0]
    for path in inputs:
        if not workspace.follows(path):
            return None, f"{path} is not Dart source the import graph follows"
    prefix = f"{directory}/test/"
    tests = sorted(
        path
        for path in workspace.files
        if path.startswith(prefix) and path.endswith("_test.dart")
    )
    importing = workspace.reached_by(inputs)
    chosen = tuple(
        path for path in tests if path in importing or path in workspace.readers
    )
    if len(chosen) == len(tests):
        return None, "every test file imports what changed or reads the source tree"
    reading = sum(1 for path in chosen if path not in importing)
    return chosen, (
        f"{len(chosen)} of {len(tests)} test files: {len(chosen) - reading} import "
        f"what changed, {reading} read the source tree"
    )
