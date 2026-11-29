import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/privacy/data_classification_doc.dart';
import 'package:test/test.dart';

/// Guards that the committed developer doc still matches the registry.
///
/// The registry is the source of truth and the doc is a rendering of it, so the
/// two can only disagree if someone changed a classification and forgot to
/// regenerate. That is exactly the documentation drift this repository keeps
/// rediscovering, so it is caught here rather than in review.
void main() {
  /// Resolves the doc relative to this test file, so the test passes whether it
  /// is run from the package directory or the repository root.
  File docFile() {
    final here = File.fromUri(Platform.script).parent.path;
    for (final candidate in [
      'docs/dev/data-classification.md',
      '../docs/dev/data-classification.md',
      '../../docs/dev/data-classification.md',
      '$here/../../../../docs/dev/data-classification.md',
    ]) {
      final file = File(candidate);
      if (file.existsSync()) return file;
    }
    fail(
      'Could not locate docs/dev/data-classification.md from '
      '${Directory.current.path}',
    );
  }

  test('the committed catalogue matches the registry', () {
    final file = docFile();
    // Normalize CRLF -> LF so a Windows checkout (Git may convert LF to CRLF in
    // the working tree) is compared like-for-like against the LF-emitting
    // renderer. Only line endings are stripped, so real content drift still
    // fails. See the repository .gitattributes LF policy.
    final committed = file.readAsStringSync().replaceAll('\r\n', '\n');

    expect(
      withRegeneratedCatalogue(committed),
      committed,
      reason:
          'docs/dev/data-classification.md is out of date with '
          'lib/src/privacy/field_registry.dart. Regenerate it:\n\n'
          '  fvm dart run '
          'packages/compendium_core/tool/generate_data_classification_doc.dart\n',
    );
  });

  test('a column left out of share files is marked, and counted in the '
      'summary (decision sheet question 70)', () {
    final flagged = [
      for (final entry in fieldClassifications.entries)
        if (entry.value.notInShareFiles) entry.key,
    ];
    expect(flagged, isNotEmpty);
    final rendered = renderFieldCatalogue().split('\n');
    String row(String column) {
      final parts = column.split('.');
      return rendered.singleWhere(
        (line) => line.startsWith('| `${parts[0]}` | `${parts[1]}` |'),
      );
    }

    for (final column in fieldClassifications.keys) {
      expect(
        row(column).contains('| shareable (not in share files) |'),
        flagged.contains(column),
        reason: column,
      );
    }
    final shareable = fieldClassifications.values
        .where((c) => c.egress == EgressClass.shareable)
        .length;
    expect(
      rendered,
      contains(
        startsWith(
          '**${fieldClassifications.length} columns**: $shareable shareable '
          '(${flagged.length} not in share files),',
        ),
      ),
    );
  });

  test('the generated block markers are present and ordered', () {
    final committed = docFile().readAsStringSync();
    final begin = committed.indexOf(docBeginMarker);
    final end = committed.indexOf(docEndMarker);

    expect(begin, greaterThanOrEqualTo(0), reason: 'missing begin marker');
    expect(end, greaterThan(begin), reason: 'end marker missing or misordered');
  });
}
