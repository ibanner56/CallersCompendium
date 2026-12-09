import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/src/data/dance_link_intake.dart';
import 'package:compendium_app/src/export/dance_code.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dance links for tests of the receiving side (#2335): one that opens, and
/// one of each kind the issue says must be refused.

/// Makes [validateDanceLink] read links in place, on the test's own isolate,
/// until the current test ends. For widget tests: they run under fake time,
/// where the reply from the worker isolate the app uses would never arrive.
/// Call it from a test's set-up or at its start.
void readDanceLinksInPlace() {
  danceLinkWorkRunner = (work) => work();
  addTearDown(() => danceLinkWorkRunner = runDanceLinkWorkOnWorker);
}

/// The title of the dance [goodDanceLink] carries.
const String danceLinkTitle = 'Code Contra';

/// A one-dance archive, as a shared dance file carries it.
String danceLinkBundleJson({int? schemaVersion, bool withDance = true}) {
  final json =
      jsonDecode(
            encodeArchive(
              CompendiumArchive(
                exportedAt: DateTime.utc(2026, 11, 22),
                dances: [
                  if (withDance)
                    Dance(
                      id: 'code-d1',
                      title: danceLinkTitle,
                      createdAt: DateTime.utc(2026, 1, 1),
                      updatedAt: DateTime.utc(2026, 1, 1),
                    ),
                ],
              ),
            ),
          )
          as Map<String, Object?>;
  if (schemaVersion != null) json['schemaVersion'] = schemaVersion;
  return jsonEncode(json);
}

List<int> _deflate(List<int> bytes) =>
    ZLibCodec(raw: true, level: 9).encode(bytes);

/// A version 1 link, the format 0.11 wrote, to raw DEFLATE bytes. The hostile
/// links below are version 1: its payload is any bytes, where a version 2
/// payload must also pass its checksum.
String _linkFor(List<int> deflated) =>
    'ccdance://1/${base64Url.encode(deflated).replaceAll('=', '')}';

/// A link that opens, carrying [danceLinkTitle].
String goodDanceLink() => encodeDanceLink(danceLinkBundleJson());

/// A link whose archive is from a schema newer than this build's.
String newerSchemaDanceLink() => encodeDanceLink(
  danceLinkBundleJson(schemaVersion: archiveSchemaVersion + 1),
);

/// A well-formed link to an archive with no dances or programs.
String emptyArchiveDanceLink() =>
    encodeDanceLink(danceLinkBundleJson(withDance: false));

/// A well-formed link that carries a backup's envelope, not a dance share.
String notADanceLink() => encodeDanceLink('{"backupContainer":{}}');

/// One character past [kMaxDanceLinkLength].
String overLengthDanceLink() =>
    '$danceLinkPrefix${'A' * (kMaxDanceLinkLength + 1 - danceLinkPrefix.length)}';

/// A good version 2 link with its last digit changed, as a link mistyped or
/// damaged in a message would be. The last digits hold the Adler-32 checksum,
/// so only the checksum can tell this link is damaged: the compressed dance
/// before it is untouched.
String changedDigitDanceLink() {
  final link = goodDanceLink();
  final last = link.codeUnitAt(link.length - 1) - 0x30;
  // Down, not up: a smaller group still fits its bytes.
  final changed = last == 0 ? 1 : last - 1;
  return '${link.substring(0, link.length - 1)}$changed';
}

/// A good link, but of a format version this build does not read.
String unknownVersionDanceLink() =>
    goodDanceLink().replaceFirst(danceLinkPrefix, 'ccdance://3/');

/// A good link's compressed payload cut in half, as a code read only in part
/// would give.
String truncatedDanceLink() {
  final deflated = _deflate(utf8.encode(danceLinkBundleJson()));
  return _linkFor(deflated.sublist(0, deflated.length ~/ 2));
}

/// A short link that inflates past [kMaxDanceInflatedBytes].
String inflateBombDanceLink() {
  final json = '{"a":"${'x' * (kMaxDanceInflatedBytes + 1)}"}';
  final link = _linkFor(_deflate(utf8.encode(json)));
  assert(link.length < kMaxDanceLinkLength);
  return link;
}
