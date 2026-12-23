import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:callers_compendium_server/callers_compendium_server.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/test_record.dart';

void main() {
  late Directory dataDirectory;
  late AthenaeumApp app;
  late HttpServer server;
  late HttpClient client;
  const syncId = 'café-horse-battery-staple';

  setUp(() async {
    dataDirectory = await Directory.systemTemp.createTemp('athenaeum-test-');
    final config = AthenaeumConfig(
      dataDirectory: dataDirectory.path,
      pepper: List<int>.filled(32, 0x42),
    );
    app = AthenaeumApp(
      config: config,
      clientAddressResolver: (request) =>
          request.headers['x-test-ip'] ?? 'test',
    );
    server = await shelf_io.serve(app.handler, InternetAddress.loopbackIPv4, 0);
    client = HttpClient();
    _activeClient = client;
    _activeServer = server;
  });

  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
    app.store.close();
    await dataDirectory.delete(recursive: true);
  });

  test(
    'health check reports application readiness without credentials',
    () async {
      final request = await client.getUrl(_uri('/heartbeat'));
      final response = await request.close();
      expect(response.statusCode, 200);
      expect(response.headers.value('cache-control'), 'no-store');
      expect(jsonDecode(await response.body()), {'status': 'ok'});
    },
  );

  for (final failingDatabase in ['primary', 'break-glass', 'diagnostic']) {
    test('health check rejects a closed $failingDatabase database', () async {
      final failingDataDirectory = await Directory.systemTemp.createTemp(
        'athenaeum-health-test-',
      );
      final failingConfig = AthenaeumConfig(
        dataDirectory: failingDataDirectory.path,
        pepper: List<int>.filled(32, 0x42),
      );
      final database = sqlite3.openInMemory();
      final breakGlassDatabase = sqlite3.openInMemory();
      final diagnosticDatabase = sqlite3.openInMemory();
      final failingApp = AthenaeumApp(
        config: failingConfig,
        store: AthenaeumStore(
          config: failingConfig,
          database: database,
          breakGlassDatabase: breakGlassDatabase,
          diagnosticDatabase: diagnosticDatabase,
        ),
      );
      final failingServer = await shelf_io.serve(
        failingApp.handler,
        InternetAddress.loopbackIPv4,
        0,
      );
      final failingClient = HttpClient();
      var databaseClosed = false;
      var breakGlassDatabaseClosed = false;
      var diagnosticDatabaseClosed = false;
      try {
        switch (failingDatabase) {
          case 'primary':
            database.close();
            databaseClosed = true;
          case 'break-glass':
            breakGlassDatabase.close();
            breakGlassDatabaseClosed = true;
          case 'diagnostic':
            diagnosticDatabase.close();
            diagnosticDatabaseClosed = true;
        }
        final request = await failingClient.getUrl(
          Uri.http('127.0.0.1:${failingServer.port}', '/heartbeat'),
        );
        final response = await request.close();
        await response.drain<void>();
        expect(response.statusCode, isNot(200));
      } finally {
        failingClient.close(force: true);
        await failingServer.close(force: true);
        if (!databaseClosed) database.close();
        if (!breakGlassDatabaseClosed) breakGlassDatabase.close();
        if (!diagnosticDatabaseClosed) diagnosticDatabase.close();
        await failingDataDirectory.delete(recursive: true);
      }
    });
  }

  test('C2 loopback round trip preserves manifest and blob bytes', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final store = jsonDecode(await created.body()) as Map<String, Object?>;
    final epoch = store['epoch']! as String;
    final manifest = SyncManifest(
      deviceId: 'device-one',
      epoch: epoch,
      writtenAt: DateTime.utc(2026, 9, 3, 0, 0, 0),
      records: {
        SyncRecordKind.dance: {'dance-one': 'a' * 64},
      },
    );
    final manifestBytes = encodeSyncManifestUtf8(manifest);
    final manifestPut = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: manifestBytes,
      contentType: 'application/json; charset=utf-8',
    );
    expect(manifestPut.statusCode, 201);
    final repeatedManifestPut = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: manifestBytes,
      contentType: 'application/json; charset=utf-8',
    );
    expect(repeatedManifestPut.statusCode, 200);
    final manifestGet = await _send(
      'GET',
      '/v1/manifests/device-one',
      syncId: syncId,
    );
    expect(manifestGet.statusCode, 200);
    expect(await manifestGet.bodyBytes(), equals(manifestBytes));
    final etag = manifestGet.headers.value('etag')!;
    expect(etag, '"${sha256.convert(manifestBytes)}"');
    final unchanged = await _send(
      'GET',
      '/v1/manifests/device-one',
      syncId: syncId,
      headers: {'if-none-match': etag},
    );
    expect(unchanged.statusCode, 304);

    final blobBytes = testRecord('round trip');
    final hash = sha256.convert(blobBytes).toString();
    final blobPut = await _send(
      'PUT',
      '/v1/blobs/$hash',
      syncId: syncId,
      body: blobBytes,
      contentType: 'application/octet-stream',
    );
    expect(blobPut.statusCode, 201);
    final duplicateBlobPut = await _send(
      'PUT',
      '/v1/blobs/$hash',
      syncId: syncId,
      body: blobBytes,
      contentType: 'application/octet-stream',
    );
    expect(duplicateBlobPut.statusCode, 200);
    final blobGet = await _send('GET', '/v1/blobs/$hash', syncId: syncId);
    expect(blobGet.statusCode, 200);
    expect(await blobGet.bodyBytes(), equals(blobBytes));
    expect(
      blobGet.headers.value('cache-control'),
      'private, max-age=31536000, immutable',
    );
  });

  test(
    'blob allow-list rejects non-shareable and incomplete envelopes',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );

      final shareable = _recordBlob(
        kind: 'choreographer',
        id: 'c1',
        body: {'id': 'c1', 'name': 'Alice Choreo'},
      );
      final shareableHash = sha256.convert(shareable).toString();
      final accepted = await _send(
        'PUT',
        '/v1/blobs/$shareableHash',
        syncId: syncId,
        body: shareable,
        contentType: 'application/octet-stream',
      );
      expect(accepted.statusCode, 201);
      final acceptedFetch = await _send(
        'GET',
        '/v1/blobs/$shareableHash',
        syncId: syncId,
      );
      expect(acceptedFetch.statusCode, 200);
      expect(await acceptedFetch.bodyBytes(), equals(shareable));

      final nonShareable = _recordBlob(
        kind: 'choreographer',
        id: 'c2',
        body: {
          'id': 'c2',
          'name': 'Private Choreo',
          'email': 'private@example.com',
        },
      );
      final nonShareableHash = sha256.convert(nonShareable).toString();
      final rejected = await _send(
        'PUT',
        '/v1/blobs/$nonShareableHash',
        syncId: syncId,
        body: nonShareable,
        contentType: 'application/octet-stream',
      );
      expect(rejected.statusCode, 422);
      await rejected.drain<void>();
      final rejectedFetch = await _send(
        'GET',
        '/v1/blobs/$nonShareableHash',
        syncId: syncId,
      );
      expect(rejectedFetch.statusCode, 404);
      await rejectedFetch.drain<void>();

      final dottedKey = _recordBlob(
        kind: 'dance',
        id: 'dotted-key',
        body: {'formation.shape': 'private'},
      );
      final dottedKeyHash = sha256.convert(dottedKey).toString();
      final dottedKeyResponse = await _send(
        'PUT',
        '/v1/blobs/$dottedKeyHash',
        syncId: syncId,
        body: dottedKey,
        contentType: 'application/octet-stream',
      );
      expect(dottedKeyResponse.statusCode, 422);
      await dottedKeyResponse.drain<void>();
      final dottedKeyGet = await _send(
        'GET',
        '/v1/blobs/$dottedKeyHash',
        syncId: syncId,
      );
      expect(dottedKeyGet.statusCode, 404);
      await dottedKeyGet.drain<void>();

      final invalidEntityId = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'kind': 'choreographer',
            'id': 7,
            'updatedAt': '2026-09-03T00:00:00.000Z',
            'deletedAt': null,
            'existenceAt': '2026-09-03T00:00:00.000Z',
            'body': {'email': 'invalid-id-private@example.com'},
          }),
        ),
      );
      final invalidEntityIdHash = sha256.convert(invalidEntityId).toString();
      final invalidEntityIdResponse = await _send(
        'PUT',
        '/v1/blobs/$invalidEntityIdHash',
        syncId: syncId,
        body: invalidEntityId,
        contentType: 'application/octet-stream',
      );
      expect(invalidEntityIdResponse.statusCode, 422);
      await invalidEntityIdResponse.drain<void>();

      final duplicateBody = Uint8List.fromList(
        utf8.encode(
          '{"v":1,"kind":"choreographer","id":"duplicate-body",'
          '"updatedAt":"2026-09-03T00:00:00.000Z","deletedAt":null,'
          '"existenceAt":"2026-09-03T00:00:00.000Z",'
          '"body":{"email":"duplicate-private@example.com"},'
          '"body":{"id":"duplicate-body","name":"Public"}}',
        ),
      );
      final duplicateBodyHash = sha256.convert(duplicateBody).toString();
      final duplicateBodyResponse = await _send(
        'PUT',
        '/v1/blobs/$duplicateBodyHash',
        syncId: syncId,
        body: duplicateBody,
        contentType: 'application/octet-stream',
      );
      expect(duplicateBodyResponse.statusCode, 422);
      await duplicateBodyResponse.drain<void>();

      final duplicateNestedBody = Uint8List.fromList(
        utf8.encode(
          '{"v":1,"kind":"dance","id":"duplicate-nested",'
          '"updatedAt":"2026-09-03T00:00:00.000Z","deletedAt":null,'
          '"existenceAt":"2026-09-03T00:00:00.000Z",'
          '"body":{"id":"duplicate-nested",'
          '"formation":{"secret":"duplicate-private"},'
          '"formation":{"shape":"longways"}}}',
        ),
      );
      final duplicateNestedBodyHash = sha256
          .convert(duplicateNestedBody)
          .toString();
      final duplicateNestedBodyResponse = await _send(
        'PUT',
        '/v1/blobs/$duplicateNestedBodyHash',
        syncId: syncId,
        body: duplicateNestedBody,
        contentType: 'application/octet-stream',
      );
      expect(duplicateNestedBodyResponse.statusCode, 422);
      await duplicateNestedBodyResponse.drain<void>();
      final duplicateNestedBodyGet = await _send(
        'GET',
        '/v1/blobs/$duplicateNestedBodyHash',
        syncId: syncId,
      );
      expect(duplicateNestedBodyGet.statusCode, 404);
      await duplicateNestedBodyGet.drain<void>();

      final invalidBodyType = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'kind': 'choreographer',
            'id': 'invalid-body',
            'updatedAt': '2026-09-03T00:00:00.000Z',
            'deletedAt': null,
            'existenceAt': '2026-09-03T00:00:00.000Z',
            'body': [
              {'email': 'invalid-body-private@example.com'},
            ],
          }),
        ),
      );
      final invalidBodyTypeHash = sha256.convert(invalidBodyType).toString();
      final invalidBodyTypeResponse = await _send(
        'PUT',
        '/v1/blobs/$invalidBodyTypeHash',
        syncId: syncId,
        body: invalidBodyType,
        contentType: 'application/octet-stream',
      );
      expect(invalidBodyTypeResponse.statusCode, 422);
      await invalidBodyTypeResponse.drain<void>();

      final unknownEnvelopeField = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'kind': 'choreographer',
            'id': 'unknown-envelope-field',
            'updatedAt': '2026-09-03T00:00:00.000Z',
            'deletedAt': null,
            'existenceAt': '2026-09-03T00:00:00.000Z',
            'body': {'id': 'unknown-envelope-field', 'name': 'Public'},
            'email': 'unknown-envelope-private@example.com',
          }),
        ),
      );
      final unknownEnvelopeFieldHash = sha256
          .convert(unknownEnvelopeField)
          .toString();
      final unknownEnvelopeFieldResponse = await _send(
        'PUT',
        '/v1/blobs/$unknownEnvelopeFieldHash',
        syncId: syncId,
        body: unknownEnvelopeField,
        contentType: 'application/octet-stream',
      );
      expect(unknownEnvelopeFieldResponse.statusCode, 422);
      await unknownEnvelopeFieldResponse.drain<void>();

      final malformedEnvelope = Uint8List.fromList(
        utf8.encode(
          '{"v":1,"kind":"choreographer","id":"malformed",'
          '"updatedAt":"2026-09-03T00:00:00.000Z","deletedAt":null,'
          '"existenceAt":"2026-09-03T00:00:00.000Z",'
          '"body":{"email":"malformed-private@example.com"},}',
        ),
      );
      final malformedEnvelopeHash = sha256
          .convert(malformedEnvelope)
          .toString();
      final malformedEnvelopeResponse = await _send(
        'PUT',
        '/v1/blobs/$malformedEnvelopeHash',
        syncId: syncId,
        body: malformedEnvelope,
        contentType: 'application/octet-stream',
      );
      expect(malformedEnvelopeResponse.statusCode, 422);
      await malformedEnvelopeResponse.drain<void>();
      final malformedEnvelopeGet = await _send(
        'GET',
        '/v1/blobs/$malformedEnvelopeHash',
        syncId: syncId,
      );
      expect(malformedEnvelopeGet.statusCode, 404);
      await malformedEnvelopeGet.drain<void>();

      final futureShareable = _recordBlob(
        version: 99,
        kind: 'choreographer',
        id: 'c3',
        body: {'id': 'c3', 'name': 'Future Choreo'},
      );
      final futureShareableHash = sha256.convert(futureShareable).toString();
      final futureAccepted = await _send(
        'PUT',
        '/v1/blobs/$futureShareableHash',
        syncId: syncId,
        body: futureShareable,
        contentType: 'application/octet-stream',
      );
      expect(futureAccepted.statusCode, 201);

      final futureNonShareable = _recordBlob(
        version: 99,
        kind: 'choreographer',
        id: 'c4',
        body: {
          'id': 'c4',
          'name': 'Future Choreo',
          'email': 'future-private@example.com',
        },
      );
      final futureNonShareableHash = sha256
          .convert(futureNonShareable)
          .toString();
      final futureRejected = await _send(
        'PUT',
        '/v1/blobs/$futureNonShareableHash',
        syncId: syncId,
        body: futureNonShareable,
        contentType: 'application/octet-stream',
      );
      expect(futureRejected.statusCode, 422);
      await futureRejected.drain<void>();

      final unknownKind = _recordBlob(
        version: 99,
        kind: 'futureKind',
        id: 'future-1',
        body: {'secret': 'must not cross the boundary'},
      );
      final unknownKindHash = sha256.convert(unknownKind).toString();
      final unknownKindResponse = await _send(
        'PUT',
        '/v1/blobs/$unknownKindHash',
        syncId: syncId,
        body: unknownKind,
        contentType: 'application/octet-stream',
      );
      expect(unknownKindResponse.statusCode, 422);
      await unknownKindResponse.drain<void>();
      final unknownKindFetch = await _send(
        'GET',
        '/v1/blobs/$unknownKindHash',
        syncId: syncId,
      );
      expect(unknownKindFetch.statusCode, 404);
      await unknownKindFetch.drain<void>();

      final incompleteEnvelope = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'kind': 'choreographer',
            'id': 'incomplete-envelope',
            'body': {
              'id': 'incomplete-envelope',
              'name': 'Incomplete Envelope',
              'email': 'opaque@example.com',
            },
          }),
        ),
      );
      final incompleteEnvelopeHash = sha256
          .convert(incompleteEnvelope)
          .toString();
      final incompleteEnvelopePut = await _send(
        'PUT',
        '/v1/blobs/$incompleteEnvelopeHash',
        syncId: syncId,
        body: incompleteEnvelope,
        contentType: 'application/octet-stream',
      );
      expect(incompleteEnvelopePut.statusCode, 422);
      await incompleteEnvelopePut.drain<void>();
      final incompleteEnvelopeGet = await _send(
        'GET',
        '/v1/blobs/$incompleteEnvelopeHash',
        syncId: syncId,
      );
      expect(incompleteEnvelopeGet.statusCode, 404);
      await incompleteEnvelopeGet.drain<void>();

      final deepRecord = Uint8List.fromList(
        utf8.encode(
          '{"v":1,"kind":"choreographer","id":"deep","body":'
          '{"id":"deep","name":"Deep","nested":'
          '${'[' * (maxJsonDepth + 1)}0${']' * (maxJsonDepth + 1)}}}',
        ),
      );
      final deepRecordHash = sha256.convert(deepRecord).toString();
      final deepRecordPut = await _send(
        'PUT',
        '/v1/blobs/$deepRecordHash',
        syncId: syncId,
        body: deepRecord,
        contentType: 'application/octet-stream',
      );
      expect(deepRecordPut.statusCode, 413);
      await deepRecordPut.drain<void>();
      final deepRecordGet = await _send(
        'GET',
        '/v1/blobs/$deepRecordHash',
        syncId: syncId,
      );
      expect(deepRecordGet.statusCode, 404);
      await deepRecordGet.drain<void>();
    },
  );

  test('a blob that is not a whole record is refused and not stored '
      '(spec §7.2)', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    // Every refused case below is this record with one thing wrong, so the
    // refusal can only be about that thing.
    final valid = <String, Object?>{
      'v': 1,
      'kind': 'dance',
      'id': 'd1',
      'updatedAt': '2026-09-03T00:00:00.000Z',
      'deletedAt': null,
      'existenceAt': '2026-09-03T00:00:00.000Z',
      'body': {
        'id': 'd1',
        'title': 'A Dance',
        'rating': 4,
        'mixer': false,
        'tagIds': ['t1'],
        'figures': <Object?>[],
        'provenance': null,
        'links': [
          {'id': 'l1', 'label': 'Video'},
        ],
      },
    };
    List<int> encoded(Map<String, Object?> changes) =>
        utf8.encode(jsonEncode({...valid, ...changes}));
    List<int> withBody(Map<String, Object?> changes) => encoded({
      'body': {...valid['body']! as Map<String, Object?>, ...changes},
    });
    List<int> without(String key) =>
        utf8.encode(jsonEncode({...valid}..remove(key)));

    final cases = <String, (int, List<int>)>{
      'the record itself': (201, encoded(const {})),
      'the record at a newer v': (201, encoded(const {'v': 99})),
      'a tombstone': (
        201,
        encoded(const {'deletedAt': '2026-09-04T00:00:00.000Z'}),
      ),

      'an image': (422, [0xff, 0xd8, 0xff, 0xe0, 0, 1, 2, 255]),
      'plain text': (422, utf8.encode('hello')),
      'nothing': (422, const []),
      'JSON that is not a record': (422, utf8.encode('{"photo":"AAAA"}')),
      'deeply nested JSON that is not a record': (
        422,
        utf8.encode(
          '{"payload":${'[' * (maxJsonDepth + 1)}0${']' * (maxJsonDepth + 1)}}',
        ),
      ),
      'a list holding a record': (422, utf8.encode('[${jsonEncode(valid)}]')),
      'a record followed by other bytes': (422, [...encoded(const {}), 1, 2]),
      for (final key in valid.keys) 'no $key': (422, without(key)),

      'v as text': (422, encoded(const {'v': 'AAAA'})),
      'v below 1': (422, encoded(const {'v': 0})),
      'an empty id': (422, encoded(const {'id': ''})),
      'updatedAt as free text': (422, encoded(const {'updatedAt': 'AAAA'})),
      'updatedAt with data in its fraction': (
        422,
        encoded({'updatedAt': '2026-09-03T00:00:00.000000${'7' * 5000}Z'}),
      ),
      'deletedAt as free text': (422, encoded(const {'deletedAt': 'AAAA'})),
      'existenceAt as free text': (422, encoded(const {'existenceAt': 'AAAA'})),
      'a body for another id': (422, withBody(const {'id': 'd2'})),
      'a setting with no value': (
        422,
        encoded(const {
          'kind': 'setting',
          'id': 'theme_mode',
          'body': <String, Object?>{},
        }),
      ),

      'text in a number field': (422, withBody(const {'rating': 'AAAA'})),
      'text in a yes/no field': (422, withBody(const {'mixer': 'AAAA'})),
      'an object in a text field': (
        422,
        withBody(const {
          'title': {'x': 'AAAA'},
        }),
      ),
      'an object in a list of ids': (
        422,
        withBody(const {
          'tagIds': [
            {'x': 'AAAA'},
          ],
        }),
      ),
      'text for the figures': (422, withBody(const {'figures': 'AAAA'})),
      'text for an object': (422, withBody(const {'provenance': 'AAAA'})),
      'an object inside a list item\'s text field': (
        422,
        withBody(const {
          'links': [
            {
              'id': 'l1',
              'label': {'x': 'AAAA'},
            },
          ],
        }),
      ),
      'a mistyped field at a newer v': (
        422,
        encoded({
          'v': 99,
          'body': {...valid['body']! as Map<String, Object?>, 'rating': 'AAAA'},
        }),
      ),
    };
    final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    final epoch = app.store.lookup(idKey)!.epoch;
    for (final MapEntry(key: name, value: (status, bytes)) in cases.entries) {
      final hash = sha256.convert(bytes).toString();
      final response = await _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: Uint8List.fromList(bytes),
        contentType: 'application/octet-stream',
      );
      expect(response.statusCode, status, reason: name);
      await response.drain<void>();
      expect(
        app.store.blobRef(idKey, epoch, hash),
        status == 201 ? isNotNull : isNull,
        reason: name,
      );
    }
  });

  test(
    'blob allow-list resolves settings keys through the shared registry',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      settingsPrefixClassifications['test_shareable:'] =
          const DataClassification(
            term: DpvTerm.nonPersonal,
            subject: DataSubject.appUser,
            egress: EgressClass.shareable,
          );
      addTearDown(
        () => settingsPrefixClassifications.remove('test_shareable:'),
      );

      Future<HttpClientResponse> putSetting(String id, String value) {
        final body = _recordBlob(
          kind: 'setting',
          id: id,
          body: {'value': value},
        );
        final hash = sha256.convert(body).toString();
        return _send(
          'PUT',
          '/v1/blobs/$hash',
          syncId: syncId,
          body: body,
          contentType: 'application/octet-stream',
        );
      }

      expect((await putSetting('custom_dialects', 'exact')).statusCode, 201);
      expect(
        (await putSetting('test_shareable:one', 'prefix')).statusCode,
        201,
      );
      final unknown = await putSetting('unknown_runtime_key', 'secret');
      expect(unknown.statusCode, 422);
      await unknown.drain<void>();
    },
  );

  test('GET and POST store lifecycle remain distinct', () async {
    final missingOne = await _send('GET', '/v1/store', syncId: syncId);
    final missingTwo = await _send('GET', '/v1/store', syncId: syncId);
    expect(missingOne.statusCode, 404);
    expect(missingTwo.statusCode, 404);
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final before = jsonDecode(await created.body()) as Map<String, Object?>;
    final duplicate = await _send('POST', '/v1/store', syncId: syncId);
    expect(duplicate.statusCode, 409);
    final after = await _send('GET', '/v1/store', syncId: syncId);
    final afterBody = jsonDecode(await after.body()) as Map<String, Object?>;
    expect(afterBody['epoch'], before['epoch']);
    expect(afterBody['devices'], isEmpty);
  });

  test('weak structurally valid sync IDs are accepted', () async {
    final response = await _send(
      'POST',
      '/v1/store',
      syncId: 'one-two-three-four',
    );
    expect(response.statusCode, 201);
  });

  test('normalized sync IDs resolve to the same store', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    final before = jsonDecode(await created.body()) as Map<String, Object?>;
    for (final equivalent in [
      ' CAFÉ-HORSE-BATTERY-STAPLE ',
      ' cafe\u0301-horse-battery-staple ',
    ]) {
      final response = await _send('GET', '/v1/store', syncId: equivalent);
      final body = jsonDecode(await response.body()) as Map<String, Object?>;
      expect(response.statusCode, 200);
      expect(body['epoch'], before['epoch']);
    }
  });

  test(
    'concurrent creators share one epoch and reset creates a new one',
    () async {
      const concurrentId = 'concurrent-café-horse-staple';
      final responses = await Future.wait(
        List.generate(
          8,
          (_) => _send('POST', '/v1/store', syncId: concurrentId),
        ),
      );
      final statuses = responses
          .map((response) => response.statusCode)
          .toList();
      for (final response in responses) {
        await response.drain<void>();
      }
      expect(statuses.where((status) => status == 201), hasLength(1));
      expect(statuses.where((status) => status == 409), hasLength(7));
      final before = await _send('GET', '/v1/store', syncId: concurrentId);
      final beforeBody =
          jsonDecode(await before.body()) as Map<String, Object?>;
      expect(
        (await _send('DELETE', '/v1/store', syncId: concurrentId)).statusCode,
        204,
      );
      final recreated = await _send('POST', '/v1/store', syncId: concurrentId);
      final recreatedBody =
          jsonDecode(await recreated.body()) as Map<String, Object?>;
      expect(recreated.statusCode, 201);
      expect(recreatedBody['epoch'], isNot(beforeBody['epoch']));
      expect(recreatedBody['epoch'], hasLength(32));
    },
  );

  test(
    'credential, path, media type, and request boundary failures are typed',
    () async {
      final malformed = await _send(
        'GET',
        '/v1/store',
        credential: '%%%invalid',
      );
      expect(malformed.statusCode, 401);
      final malformedUtf8 = await _send(
        'GET',
        '/v1/store',
        credential: base64Url.encode([0xc3, 0x28]).replaceAll('=', ''),
      );
      expect(malformedUtf8.statusCode, 401);
      final invalidPath = await _send(
        'GET',
        '/v1/blobs/${'a' * 63}',
        syncId: syncId,
      );
      expect(invalidPath.statusCode, 400);
      final created = await _send('POST', '/v1/store', syncId: syncId);
      expect(created.statusCode, 201);
      final wrongType = await _send(
        'PUT',
        '/v1/blobs/${'a' * 64}',
        syncId: syncId,
        body: Uint8List(0),
        contentType: 'text/plain',
      );
      expect(wrongType.statusCode, 415);
      final missingType = await _send(
        'POST',
        '/v1/store',
        syncId: 'new-café-horse-staple',
      );
      expect(missingType.statusCode, 201);
      final tooLarge = await _send(
        'PUT',
        '/v1/blobs/${'a' * 64}',
        syncId: syncId,
        body: Uint8List(maxBlobBytes + 1),
        contentType: 'application/octet-stream',
      );
      expect(tooLarge.statusCode, 413);

      final oversizedManifest = Uint8List(maxManifestBytes + 1);
      final manifestTooLarge = await _send(
        'PUT',
        '/v1/manifests/device-one',
        syncId: syncId,
        body: oversizedManifest,
        contentType: 'application/json',
      );
      expect(manifestTooLarge.statusCode, 413);

      // These reject while the body is still streaming, so the server cancels
      // it and dart:io destroys the socket. On Windows the resulting RST can
      // discard the response before the client reads it; call the handler
      // in-process to assert the response without depending on socket teardown.
      Future<Response> streamedReject(
        String method,
        String path,
        List<int> body, {
        String contentType = 'application/json',
        Map<String, String> headers = const {},
      }) => app.call(
        Request(
          method,
          Uri.parse('http://127.0.0.1$path'),
          headers: {
            'authorization': 'Bearer ${encodeSyncCredential(syncId)}',
            'content-type': contentType,
            ...headers,
          },
          body: body,
        ),
      );
      final deepJson = utf8.encode(
        '[' * (maxJsonDepth + 2) + ']' * (maxJsonDepth + 2),
      );
      final tooDeep = await streamedReject(
        'POST',
        '/v1/blobs/missing',
        deepJson,
      );
      expect(tooDeep.statusCode, 413);

      final tooManyHashes = Uint8List.fromList(
        utf8.encode(
          jsonEncode({'hashes': List<int>.filled(maxMissingHashes + 1, 0)}),
        ),
      );
      final tooMany = await streamedReject(
        'POST',
        '/v1/blobs/missing',
        tooManyHashes,
      );
      expect(tooMany.statusCode, 413);

      final expanded = Uint8List.fromList(List<int>.filled(1024, 0x61));
      final compressed = Uint8List.fromList(gzip.encode(expanded));
      final expansion = await streamedReject(
        'PUT',
        '/v1/blobs/${'b' * 64}',
        compressed,
        contentType: 'application/octet-stream',
        headers: {'content-encoding': 'gzip'},
      );
      expect(expansion.statusCode, 413);
      final malformedSource = Uint8List.fromList(
        List<int>.generate(1024, (index) => index % 251),
      );
      final malformedCompressed = Uint8List.fromList(
        gzip.encode(malformedSource),
      );
      malformedCompressed[10] ^= 0xff;
      final malformedGzip = await streamedReject(
        'PUT',
        '/v1/blobs/${'c' * 64}',
        malformedCompressed.sublist(0, malformedCompressed.length - 1),
        contentType: 'application/octet-stream',
        headers: {'content-encoding': 'gzip'},
      );
      expect(malformedGzip.statusCode, 400);
      expect(
        await malformedGzip.readAsString(),
        contains('malformed compressed body'),
      );
    },
  );

  test('stale epochs are rejected and blobs are store-isolated', () async {
    final first = await _send('POST', '/v1/store', syncId: syncId);
    final firstBody = jsonDecode(await first.body()) as Map<String, Object?>;
    final stale = SyncManifest(
      deviceId: 'device-one',
      epoch: 'b' * 32,
      writtenAt: DateTime.utc(2026, 9, 3),
      records: const {},
    );
    final staleResponse = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: encodeSyncManifestUtf8(stale),
      contentType: 'application/json',
    );
    expect(staleResponse.statusCode, 409);
    expect(firstBody['epoch'], isNot('b' * 32));

    final bytes = testRecord('one');
    final hash = sha256.convert(bytes).toString();
    final upload = await _send(
      'PUT',
      '/v1/blobs/$hash',
      syncId: syncId,
      body: bytes,
      contentType: 'application/octet-stream',
    );
    expect(upload.statusCode, 201);
    final otherStore = await _send(
      'POST',
      '/v1/store',
      syncId: 'other-café-horse-staple',
    );
    expect(otherStore.statusCode, 201);
    final hidden = await _send(
      'GET',
      '/v1/blobs/$hash',
      syncId: 'other-café-horse-staple',
    );
    expect(hidden.statusCode, 404);
  });

  test('a manifest naming an unknown record kind is still rejected (#709): '
      'only clients skip kinds they do not know (spec §4.5)', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final epoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    final known = SyncManifest(
      deviceId: 'device-one',
      epoch: epoch,
      writtenAt: DateTime.utc(2026, 9, 3),
      records: {
        SyncRecordKind.dance: {'dance-one': 'a' * 64},
      },
    ).toJson();
    final body = utf8.encode(
      jsonEncode({
        ...known,
        'records': {
          ...(known['records']! as Map<String, Object?>),
          'futureKind': {'future-one': 'b' * 64},
        },
      }),
    );
    final response = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: Uint8List.fromList(body),
      contentType: 'application/json; charset=utf-8',
    );
    expect(response.statusCode, 400);
    final stored = await _send(
      'GET',
      '/v1/manifests/device-one',
      syncId: syncId,
    );
    expect(stored.statusCode, 404);
  });

  test('a manifest with an unknown v, or a v:1 manifest with an extra '
      'top-level key, is rejected and not stored (spec §9)', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final epoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    final valid = SyncManifest(
      deviceId: 'device-one',
      epoch: epoch,
      writtenAt: DateTime.utc(2026, 9, 3),
      records: {
        SyncRecordKind.dance: {'dance-one': 'a' * 64},
      },
    ).toJson();
    Future<int> put(Map<String, Object?> manifest) async {
      final response = await _send(
        'PUT',
        '/v1/manifests/device-one',
        syncId: syncId,
        body: Uint8List.fromList(utf8.encode(jsonEncode(manifest))),
        contentType: 'application/json; charset=utf-8',
      );
      await response.drain<void>();
      return response.statusCode;
    }

    for (final (name, manifest) in [
      ('a newer v', {...valid, 'v': syncWireVersion + 1}),
      ('an older v', {...valid, 'v': 0}),
      ('a v that is not a number', {...valid, 'v': '$syncWireVersion'}),
      ('no v', {...valid}..remove('v')),
      ('an extra top-level key', {...valid, 'extra': true}),
    ]) {
      expect(await put(manifest), 400, reason: name);
      final stored = await _send(
        'GET',
        '/v1/manifests/device-one',
        syncId: syncId,
      );
      await stored.drain<void>();
      expect(stored.statusCode, 404, reason: '$name was stored');
    }
    // The same manifest without the fault is accepted, so each `400` above is
    // about the fault.
    expect(await put(valid), 201);
  });

  test('a device id outside the allowed form is rejected on GET, PUT and '
      'DELETE (spec §7.1)', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final epoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    Future<int> send(String method, String deviceId) async {
      final manifest = {
        ...SyncManifest(
          deviceId: 'device-one',
          epoch: epoch,
          writtenAt: DateTime.utc(2026, 9, 3),
          records: const {},
        ).toJson(),
        'deviceId': deviceId,
      };
      final response = await app.call(
        Request(
          method,
          Uri.parse(
            'http://127.0.0.1/v1/manifests/${Uri.encodeComponent(deviceId)}',
          ),
          headers: {
            'authorization': 'Bearer ${encodeSyncCredential(syncId)}',
            if (method == 'PUT') 'content-type': 'application/json',
          },
          body: method == 'PUT' ? jsonEncode(manifest) : null,
        ),
      );
      await response.read().drain<void>();
      return response.statusCode;
    }

    for (final deviceId in [
      'a' * 65,
      'device.one',
      'device one',
      'device/one',
      '../device-one',
      'device-one\n',
      'dévice',
    ]) {
      for (final method in ['GET', 'PUT', 'DELETE']) {
        expect(
          await send(method, deviceId),
          400,
          reason: '$method ${jsonEncode(deviceId)}',
        );
      }
    }
    // The longest and the widest id the form allows still work.
    for (final deviceId in ['a' * 64, 'Az09_-']) {
      expect(await send('PUT', deviceId), 201, reason: deviceId);
      expect(await send('GET', deviceId), 200, reason: deviceId);
      expect(await send('DELETE', deviceId), 204, reason: deviceId);
    }
  });

  test('deleting a manifest answers 204 whether or not one existed, and 404 '
      'only without a store (spec §5.3)', () async {
    Future<int> delete(String deviceId) async {
      final response = await _send(
        'DELETE',
        '/v1/manifests/$deviceId',
        syncId: syncId,
      );
      await response.drain<void>();
      return response.statusCode;
    }

    expect(await delete('device-one'), 404, reason: 'no store');

    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final epoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    expect(await delete('device-one'), 204, reason: 'never had a manifest');

    final put = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: encodeSyncManifestUtf8(
        SyncManifest(
          deviceId: 'device-one',
          epoch: epoch,
          writtenAt: DateTime.utc(2026, 9, 3),
          records: const {},
        ),
      ),
      contentType: 'application/json',
    );
    expect(put.statusCode, 201);
    expect(await delete('device-one'), 204, reason: 'had a manifest');
    expect(await delete('device-one'), 204, reason: 'a retried delete');
  });

  test('a malformed hash anywhere in a missing-blobs request is rejected '
      '(spec §7.1)', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final valid = 'a' * 64;
    Future<HttpClientResponse> missing(List<Object?> hashes) => _send(
      'POST',
      '/v1/blobs/missing',
      syncId: syncId,
      body: Uint8List.fromList(utf8.encode(jsonEncode({'hashes': hashes}))),
      contentType: 'application/json',
    );

    for (final malformed in <Object?>[
      'a' * 63,
      'a' * 65,
      'A' * 64,
      'g' * 64,
      '../${'a' * 61}',
      '${'a' * 32}/${'a' * 31}',
      '$valid\n',
      '',
      7,
      null,
    ]) {
      // After a valid one, so a check of the first hash alone is not enough.
      final response = await missing([valid, malformed]);
      await response.drain<void>();
      expect(response.statusCode, 400, reason: jsonEncode(malformed));
    }
    final accepted = await missing([valid]);
    expect(accepted.statusCode, 200);
    expect(jsonDecode(await accepted.body()), {
      'missing': [valid],
    });
  });

  test(
    'a blob only another store holds is reported missing (spec §9)',
    () async {
      const otherSyncId = 'other-café-horse-staple';
      for (final id in [syncId, otherSyncId]) {
        expect((await _send('POST', '/v1/store', syncId: id)).statusCode, 201);
      }
      final bytes = testRecord('one');
      final hash = sha256.convert(bytes).toString();
      final upload = await _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      );
      expect(upload.statusCode, 201);

      Future<Object?> missingFrom(String id) async {
        final response = await _send(
          'POST',
          '/v1/blobs/missing',
          syncId: id,
          body: Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'hashes': [hash],
              }),
            ),
          ),
          contentType: 'application/json',
        );
        expect(response.statusCode, 200);
        return (jsonDecode(await response.body()) as Map)['missing'];
      }

      expect(await missingFrom(syncId), isEmpty);
      expect(await missingFrom(otherSyncId), [hash]);
    },
  );

  test('the glossary\'s record kinds are accepted, and validated against the '
      'allow-list like every kind (#709)', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    final epoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    Future<int> put(Uint8List blob) async {
      final response = await _send(
        'PUT',
        '/v1/blobs/${sha256.convert(blob)}',
        syncId: syncId,
        body: blob,
        contentType: 'application/octet-stream',
      );
      await response.drain<void>();
      return response.statusCode;
    }

    final entryBody = {
      'id': 'entry-one',
      'kind': 'compound',
      'name': 'Grand chain',
      'definition': 'A chain.',
      'description': 'All the way round.',
      'keywords': ['chain'],
      'notes': null,
      'payload': '{"params":[],"figures":[],"bindings":[]}',
      'createdAt': '2026-09-01T00:00:00.000Z',
    };
    expect(
      await put(
        _recordBlob(kind: 'glossaryEntry', id: 'entry-one', body: entryBody),
      ),
      201,
    );
    expect(
      await put(
        _recordBlob(
          kind: 'figureNote',
          id: 'swing',
          body: {'id': 'swing', 'notes': 'Keep it smooth.'},
        ),
      ),
      201,
    );
    expect(
      await put(
        _recordBlob(
          kind: 'glossaryEntry',
          id: 'entry-two',
          body: {...entryBody, 'id': 'entry-two', 'author': 'not shareable'},
        ),
      ),
      422,
      reason:
          'a key the allow-list does not name is refused for these kinds '
          'too',
    );

    final manifest = SyncManifest(
      deviceId: 'device-one',
      epoch: epoch,
      writtenAt: DateTime.utc(2026, 9, 3),
      records: {
        SyncRecordKind.glossaryEntry: {'entry-one': 'a' * 64},
        SyncRecordKind.figureNote: {'swing': 'b' * 64},
      },
    );
    final response = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: encodeSyncManifestUtf8(manifest),
      contentType: 'application/json',
    );
    expect(response.statusCode, 201);
  });

  test('blob uploads reject a body whose hash differs from the path', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final bytes = testRecord('one');
    final wrongHash = 'a' * 64;
    final response = await _send(
      'PUT',
      '/v1/blobs/$wrongHash',
      syncId: syncId,
      body: bytes,
      contentType: 'application/octet-stream',
    );
    expect(response.statusCode, 400);
    final missing = await _send('GET', '/v1/blobs/$wrongHash', syncId: syncId);
    expect(missing.statusCode, 404);
  });

  test('shipped request-rate limits are the ones spec §5.4 states', () {
    const limits = AthenaeumBudgetLimits();
    expect(limits.perIpRequestsPerSecond, 5);
    expect(limits.perIpRequestBurst, 300);
    expect(limits.perStoreRequestsPerSecond, 15);
    expect(limits.perStoreRequestBurst, 600);
  });

  test(
    'general client request budget limits successful sync requests',
    () async {
      final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
      final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
      app.store.create(idKey);
      final customApp = AthenaeumApp(
        config: app.config,
        store: app.store,
        clientAddressResolver: (_) => 'client',
        clock: () => DateTime.utc(2026, 9, 3),
      );
      Future<Response> request() => customApp.call(
        Request(
          'GET',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': authorization},
        ),
      );
      for (var attempt = 0; attempt < 300; attempt++) {
        final response = await request();
        expect(response.statusCode, 200);
      }
      final response = await request();
      expect(response.statusCode, 429);
      expect(response.headers['retry-after'], '60');
      final heartbeat = await customApp.call(
        Request('GET', Uri.parse('http://127.0.0.1/heartbeat')),
      );
      expect(heartbeat.statusCode, 200);
    },
  );

  test(
    'general client request budget refills at its configured rate',
    () async {
      var now = DateTime.utc(2026, 9, 3);
      final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
      app.store.create(idKey);
      final customApp = AthenaeumApp(
        config: app.config,
        store: app.store,
        clientAddressResolver: (_) => 'refill-client',
        clock: () => now,
        budgetLimits: const AthenaeumBudgetLimits(
          perIpRequestsPerSecond: 1,
          perIpRequestBurst: 2,
        ),
      );
      Future<Response> request() => customApp.call(
        Request(
          'GET',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {
            'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
          },
        ),
      );

      expect((await request()).statusCode, 200);
      expect((await request()).statusCode, 200);
      expect((await request()).statusCode, 429);
      now = now.add(const Duration(seconds: 1));
      expect((await request()).statusCode, 200);
    },
  );

  test(
    'general store request budget rejects before reading the body',
    () async {
      final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
      app.store.create(idKey);
      final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
      final customApp = AthenaeumApp(
        config: app.config,
        store: app.store,
        clientAddressResolver: (request) => request.headers['x-test-ip']!,
        clock: () => DateTime.utc(2026, 9, 3),
        budgetLimits: const AthenaeumBudgetLimits(
          perIpRequestBurst: 10,
          perStoreRequestsPerSecond: 1 / 60,
          perStoreRequestBurst: 1,
        ),
      );
      Future<Response> storeRequest(String address) => customApp.call(
        Request(
          'GET',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': authorization, 'x-test-ip': address},
        ),
      );
      expect((await storeRequest('store-client-0')).statusCode, 200);
      expect((await storeRequest('store-client-1')).statusCode, 429);

      var yielded = 0;
      Stream<List<int>> body() async* {
        yielded++;
        yield Uint8List.fromList([1]);
      }

      final response = await customApp.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/blobs/${'0' * 64}'),
          headers: {
            'authorization': authorization,
            'content-type': 'application/octet-stream',
            'x-test-ip': 'store-client-2',
          },
          body: body(),
        ),
      );
      expect(response.statusCode, 429);
      expect(response.headers['retry-after'], '60');
      expect(yielded, 0);
    },
  );

  test(
    'each failed store-resolution outcome consumes its own budget',
    () async {
      for (
        var attempt = 0;
        attempt < maxFailedResolutionsPerIpBurst;
        attempt++
      ) {
        final response = await _send('GET', '/v1/store', credential: '%%%bad');
        expect(response.statusCode, 401);
      }
      expect(
        (await _send('GET', '/v1/store', credential: '%%%bad')).statusCode,
        429,
      );
    },
  );

  test('structurally invalid credentials consume the failure budget', () async {
    final invalidCredential = base64Url
        .encode(utf8.encode('one-two-three'))
        .replaceAll('=', '');
    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      final response = await _send(
        'GET',
        '/v1/store',
        credential: invalidCredential,
      );
      expect(response.statusCode, 403);
    }
    expect(
      (await _send(
        'GET',
        '/v1/store',
        credential: invalidCredential,
      )).statusCode,
      429,
    );
  });

  test('unknown-store resolutions consume the failure budget', () async {
    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      final response = await _send(
        'GET',
        '/v1/store',
        syncId: 'unknown-$attempt-café-staple',
      );
      expect(response.statusCode, 404);
    }
    expect(
      (await _send(
        'GET',
        '/v1/store',
        syncId: 'unknown-final-café-staple',
      )).statusCode,
      429,
    );
  });

  test('duplicate creation consumes the failure budget', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        409,
      );
    }
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 429);
  });

  test('successful resolutions do not consume the failure budget', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    expect(created.statusCode, 201);
    for (
      var attempt = 0;
      attempt < maxFailedResolutionsPerIpBurst + 5;
      attempt++
    ) {
      expect((await _send('GET', '/v1/store', syncId: syncId)).statusCode, 200);
    }
  });

  test('failure-budget churn cannot reset an active address bucket', () async {
    final customApp = AthenaeumApp(
      config: app.config,
      store: app.store,
      clientAddressResolver: (request) => request.headers['x-test-ip']!,
      budgetLimits: const AthenaeumBudgetLimits(
        perIpFailureBurst: maxFailedResolutionsPerIpBurst,
        serverWideFailuresPerMinute: 2000,
      ),
    );
    Future<Response> failedRequest(String address) => customApp.call(
      Request(
        'GET',
        Uri.parse('http://127.0.0.1/v1/store'),
        headers: {'authorization': 'Bearer %%%bad', 'x-test-ip': address},
      ),
    );

    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      expect((await failedRequest('target')).statusCode, 401);
    }
    for (var attempt = 0; attempt < 999; attempt++) {
      expect((await failedRequest('other-$attempt')).statusCode, 401);
    }
    expect((await failedRequest('new-address')).statusCode, 429);
    expect((await failedRequest('target')).statusCode, 429);
  });

  test(
    'forwarded addresses create independent buckets for loopback proxy peers',
    () async {
      final productionApp = AthenaeumApp(config: app.config, store: app.store);
      Future<Response> failedRequest(String address) => productionApp.call(
        _requestWithPeer(
          InternetAddress.loopbackIPv4,
          forwardedAddress: address,
        ),
      );

      for (
        var attempt = 0;
        attempt < maxFailedResolutionsPerIpBurst;
        attempt++
      ) {
        expect((await failedRequest('192.0.2.10')).statusCode, 401);
      }
      expect((await failedRequest('192.0.2.11')).statusCode, 401);
      expect((await failedRequest('192.0.2.10')).statusCode, 429);
    },
  );

  test('forwarded addresses are ignored for non-loopback peers', () async {
    final productionApp = AthenaeumApp(config: app.config, store: app.store);
    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      final response = await productionApp.call(
        _requestWithPeer(
          InternetAddress('192.0.2.1'),
          forwardedAddress: '198.51.100.$attempt',
        ),
      );
      expect(response.statusCode, 401);
    }
    final response = await productionApp.call(
      _requestWithPeer(
        InternetAddress('192.0.2.1'),
        forwardedAddress: '203.0.113.1',
      ),
    );
    expect(response.statusCode, 429);
  });

  test(
    'the rightmost forwarded entry keys the budget, not a spoofed prefix',
    () async {
      final productionApp = AthenaeumApp(config: app.config, store: app.store);
      Future<Response> failedRequest(String forwarded) => productionApp.call(
        _requestWithPeer(
          InternetAddress.loopbackIPv4,
          forwardedAddress: forwarded,
        ),
      );

      // A client that rotates the leftmost (client-supplied) entry still lands in
      // the bucket of the address the proxy appended.
      for (
        var attempt = 0;
        attempt < maxFailedResolutionsPerIpBurst;
        attempt++
      ) {
        expect(
          (await failedRequest('198.51.100.$attempt, 192.0.2.10')).statusCode,
          401,
        );
      }
      expect((await failedRequest('203.0.113.9, 192.0.2.10')).statusCode, 429);
      // A different real client is not drained by the spoofed entries.
      expect((await failedRequest('192.0.2.10, 192.0.2.11')).statusCode, 401);
    },
  );

  test('repeated forwarded-for header lines resolve to the last entry', () async {
    final productionApp = AthenaeumApp(config: app.config, store: app.store);
    Future<Response> failedRequest(List<String> lines) => productionApp.call(
      Request(
        'GET',
        Uri.parse('http://127.0.0.1/v1/store'),
        headers: {'authorization': 'Bearer ******', 'x-forwarded-for': lines},
        context: {
          'shelf.io.connection_info': _FakeConnectionInfo(
            InternetAddress.loopbackIPv4,
          ),
        },
      ),
    );

    // dart:io (verified) presents repeated lines joined in order with ", ", so
    // a client line followed by the proxy's appended line keys on the proxy's.
    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      expect(
        (await failedRequest(['198.51.100.$attempt', '192.0.2.20'])).statusCode,
        401,
      );
    }
    expect(
      (await failedRequest(['203.0.113.9', '192.0.2.20'])).statusCode,
      429,
    );
  });

  test('an unparseable rightmost entry falls back to the socket peer', () async {
    final productionApp = AthenaeumApp(config: app.config, store: app.store);
    Future<Response> failedRequest(String forwarded) => productionApp.call(
      _requestWithPeer(
        InternetAddress.loopbackIPv4,
        forwardedAddress: forwarded,
      ),
    );

    // Varying malformed values all draw on the one socket-peer bucket. If each
    // malformed string were trusted as its own key, none would ever be limited.
    for (var attempt = 0; attempt < maxFailedResolutionsPerIpBurst; attempt++) {
      expect(
        (await failedRequest('192.0.2.12, not-an-address-$attempt')).statusCode,
        401,
      );
    }
    expect(
      (await failedRequest('192.0.2.12, another-bad-value')).statusCode,
      429,
    );
  });

  group('per-IP key for IPv6 clients', () {
    // Request row: the failure row is lifted so only the request bucket can
    // refuse, and the clock is frozen so nothing refills.
    AthenaeumApp requestRowApp() => AthenaeumApp(
      config: app.config,
      store: app.store,
      clock: () => DateTime.utc(2026, 10, 26),
      budgetLimits: const AthenaeumBudgetLimits(
        perIpRequestBurst: 3,
        perIpFailureBurst: 100000,
        perIpFailuresPerMinute: 100000,
        serverWideFailuresPerMinute: 100000,
      ),
    );

    // Failure row: the request row is lifted.
    AthenaeumApp failureRowApp() => AthenaeumApp(
      config: app.config,
      store: app.store,
      budgetLimits: const AthenaeumBudgetLimits(
        perIpRequestBurst: 100000,
        perIpRequestsPerSecond: 100000,
      ),
    );

    Future<int> status(AthenaeumApp target, String forwarded) async =>
        (await target.call(
          _requestWithPeer(
            InternetAddress.loopbackIPv4,
            forwardedAddress: forwarded,
          ),
        )).statusCode;

    Future<void> drain(AthenaeumApp target, String forwarded, int n) async {
      for (var i = 0; i < n; i++) {
        expect(await status(target, forwarded), 401);
      }
    }

    test('addresses in one /64 share a request bucket', () async {
      final target = requestRowApp();
      await drain(target, '2001:db8:1:2::1', 3);
      expect(await status(target, '2001:db8:1:2::1'), 429);
      expect(await status(target, '2001:db8:1:2:aaaa:bbbb:cccc:dddd'), 429);
    });

    test('addresses in one /64 share a failure bucket', () async {
      final target = failureRowApp();
      await drain(target, '2001:db8:1:2::1', maxFailedResolutionsPerIpBurst);
      expect(await status(target, '2001:db8:1:2::1'), 429);
      expect(await status(target, '2001:db8:1:2:aaaa:bbbb:cccc:dddd'), 429);
    });

    test('IPv6 socket peers are keyed on the /64 too', () async {
      // A non-loopback peer ignores X-Forwarded-For, so this exercises the
      // socket-peer branch rather than the forwarded one.
      final target = requestRowApp();
      Future<int> peerStatus(String peer) async => (await target.call(
        _requestWithPeer(InternetAddress(peer), forwardedAddress: '192.0.2.1'),
      )).statusCode;
      for (var i = 0; i < 3; i++) {
        expect(await peerStatus('2001:db8:1:2::1'), 401);
      }
      expect(await peerStatus('2001:db8:1:2::2'), 429);
      expect(await peerStatus('2001:db8:1:3::1'), 401);
    });

    test('addresses in different /64s stay independent', () async {
      final requests = requestRowApp();
      await drain(requests, '2001:db8:1:2::1', 3);
      expect(await status(requests, '2001:db8:1:2::1'), 429);
      expect(await status(requests, '2001:db8:1:3::1'), 401);
      expect(await status(requests, '2001:db9:1:2::1'), 401);

      final failures = failureRowApp();
      await drain(failures, '2001:db8:1:2::1', maxFailedResolutionsPerIpBurst);
      expect(await status(failures, '2001:db8:1:3::1'), 401);
      expect(await status(failures, '2001:db9:1:2::1'), 401);
    });

    test('IPv4-mapped clients are keyed per IPv4 address', () async {
      // dart:io keeps ::ffff:a.b.c.d as a 16-byte IPv6 address whose /64 is
      // 0:0:0:0 for every IPv4 client; masking it would make one global bucket.
      final requests = requestRowApp();
      await drain(requests, '::ffff:192.0.2.10', 3);
      expect(await status(requests, '::ffff:192.0.2.10'), 429);
      expect(await status(requests, '::ffff:192.0.2.11'), 401);
      expect(await status(requests, '::ffff:c000:20a'), 429);
      // A mapped client is the same client as its plain IPv4 form.
      expect(await status(requests, '192.0.2.10'), 429);

      final failures = failureRowApp();
      await drain(
        failures,
        '::ffff:192.0.2.10',
        maxFailedResolutionsPerIpBurst,
      );
      expect(await status(failures, '::ffff:192.0.2.11'), 401);
      expect(await status(failures, '::ffff:192.0.2.10'), 429);
    });

    test('only the exact ::ffff:0:0/96 prefix is unwrapped as IPv4', () async {
      // Bytes 10-11 are ffff here, but the leading bytes are not zero, so this
      // is an ordinary IPv6 address and keys on its /64.
      final target = requestRowApp();
      await drain(target, '2001:db8::ffff:c000:201', 3);
      expect(await status(target, '2001:db8::ffff:c000:202'), 429);
    });

    test('textual variants of one address share a key', () async {
      final target = requestRowApp();
      await drain(target, '2001:DB8::1', 3);
      expect(await status(target, '2001:db8:0:0:0:0:0:1'), 429);
      expect(await status(target, '2001:0db8::0:1'), 429);
      // Numeric zone IDs parse on any host; named ones only if the interface
      // exists. The key must not depend on the zone either way.
      expect(await status(target, 'fe80::1%1'), 401);
      await drain(target, 'fe80::1%1', 2);
      expect(await status(target, 'fe80::1%7'), 429);
      expect(await status(target, 'fe80::1'), 429);
    });

    test('an IPv6 key never collides with an IPv4 key', () async {
      final target = requestRowApp();
      await drain(target, '::1', 3);
      expect(await status(target, '::1'), 429);
      expect(await status(target, '127.0.0.1'), 401);
      expect(await status(target, '0.0.0.1'), 401);
    });

    test('minting addresses inside one /64 grows no table', () async {
      final target = AthenaeumApp(
        config: app.config,
        store: app.store,
        budgetLimits: const AthenaeumBudgetLimits(
          perIpRequestBurst: 100000,
          perIpRequestsPerSecond: 100000,
          serverWideFailuresPerMinute: 100000,
        ),
      );
      // Past the 1,000-entry server-wide failure table cap: were each address
      // its own entry, a new honest address would now be refused.
      for (var i = 0; i < 1100; i++) {
        await status(target, '2001:db8:1:2::${i.toRadixString(16)}');
      }
      expect(await status(target, '2001:db8:1:ffff::1'), 401);
      expect(await status(target, '192.0.2.1'), 401);
    });

    test('flooding one /64 cannot evict an honest request bucket', () async {
      final target = requestRowApp();
      await drain(target, '198.51.100.7', 3);
      for (var i = 0; i < 10100; i++) {
        await status(target, '2001:db8:1:2::${i.toRadixString(16)}');
      }
      // The honest bucket is still tracked, still empty.
      expect(await status(target, '198.51.100.7'), 429);
    });
  });

  group('encoded gzip bytes', () {
    Future<Response> gzipRequest(
      String method,
      String path,
      Stream<List<int>> body, {
      Map<String, String> headers = const {},
    }) => app.call(
      Request(
        method,
        Uri.parse('http://127.0.0.1$path'),
        headers: {
          'authorization': 'Bearer ${encodeSyncCredential(syncId)}',
          'content-type': 'application/json',
          'content-encoding': 'gzip',
          ...headers,
        },
        body: body,
      ),
    );
    final emptyMember = gzip.encode(<int>[]);

    test('empty gzip members beyond the ceiling are rejected', () async {
      // Each member decodes to zero chunks, so only the encoded count can stop it.
      final members = List<List<int>>.filled(200, emptyMember);
      final response = await gzipRequest(
        'POST',
        '/v1/store',
        Stream.fromIterable(members),
      );
      expect(response.statusCode, 413);
    });

    test(
      'a declared gzip length beyond the ceiling is rejected up front',
      () async {
        final response = await gzipRequest(
          'POST',
          '/v1/store',
          Stream.fromIterable([emptyMember]),
          headers: {'content-length': '${maxGzipBytes + 1}'},
        );
        expect(response.statusCode, 413);
      },
    );

    test('a valid gzip body within the ceiling is unaffected', () async {
      final response = await gzipRequest(
        'POST',
        '/v1/store',
        Stream.value(emptyMember),
      );
      // Empty decoded body: store creation proceeds past the body read.
      expect(response.statusCode, 201);
    });
  });

  test('quota failures emit a safe operational alert', () async {
    final customStore = AthenaeumStore(
      config: app.config,
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: const AthenaeumQuotaLimits(maxBytes: 0),
    );
    final alerts = <AthenaeumOperationalAlert>[];
    final innerApp = AthenaeumApp(
      config: app.config,
      store: customStore,
      alertSink: alerts.add,
    );
    final customApp = _AuthenticatedApp(innerApp, encodeSyncCredential(syncId));
    try {
      final credential = encodeSyncCredential(syncId);
      expect(
        (await customApp.call(
          Request(
            'POST',
            Uri.parse('http://127.0.0.1/v1/store'),
            headers: {'authorization': 'Bearer $credential'},
          ),
        )).statusCode,
        201,
      );
      final bytes = testRecord('one');
      final hash = sha256.convert(bytes).toString();
      final response = await customApp.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
          headers: {
            'authorization': 'Bearer $credential',
            'content-type': 'application/octet-stream',
          },
          body: bytes,
        ),
      );
      expect(response.statusCode, 507);
      expect(alerts.single.toJson(), {
        'kind': 'quota_exhaustion',
        'source': 'request',
        'errorType': 'StoreQuotaExceeded',
      });
      expect(
        (await customApp.call(
          Request(
            'PUT',
            Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
            headers: {
              'authorization': '******',
              'content-type': 'application/octet-stream',
            },
            body: bytes,
          ),
        )).statusCode,
        507,
      );
      expect(alerts, hasLength(1));
      final failingAlertApp = _AuthenticatedApp(
        AthenaeumApp(
          config: app.config,
          store: customStore,
          alertSink: (_) => throw StateError('injected alert failure'),
        ),
        credential,
      );
      expect(
        (await failingAlertApp.call(
          Request(
            'PUT',
            Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
            headers: {
              'authorization': '******',
              'content-type': 'application/octet-stream',
            },
            body: bytes,
          ),
        )).statusCode,
        507,
      );
    } finally {
      customStore.close();
    }
  });

  // Spec §7.1: `409` has exactly two sources — a stale-epoch manifest `PUT` and
  // a `POST /v1/store` against an id_key that already has a store. No blob
  // route may emit it. `PUT /v1/blobs/{hash}` used to answer `409 'stale blob
  // epoch'` when `StoreEpochMismatch` escaped the quota preflight or the write,
  // which the store raises only when its row has gone (a concurrent
  // `DELETE /v1/store`, or a sweep reaping it, after the handler's own lookup).
  // Two things were wrong: the status the spec reserves for resets, and the
  // §5.4 accounting — a thrown `_RequestFailure` answers directly, so the
  // store-not-found outcome was never charged to the failure budget the way
  // every other unresolved-store request is. Both guards below therefore assert
  // the status AND that the response was counted (#1359).
  for (final stage in _BlobStoreLossStage.values) {
    test(
      'a blob PUT whose store vanished during ${stage.label} is a counted 404',
      () async {
        final dataDirectory = await Directory.systemTemp.createTemp(
          'athenaeum-blob-loss-',
        );
        final lostStore = _StoreLosingItsRow(
          stage,
          config: app.config,
          database: sqlite3.openInMemory(),
          breakGlassDatabase: sqlite3.openInMemory(),
          diagnosticDatabase: sqlite3.openInMemory(),
        );
        final credential = encodeSyncCredential(syncId);
        // A burst of 2 makes the third failure the one that proves counting:
        // an uncounted response would leave the budget untouched and answer
        // 404 forever.
        final customApp = _AuthenticatedApp(
          AthenaeumApp(
            config: app.config,
            store: lostStore,
            budgetLimits: const AthenaeumBudgetLimits(
              perIpFailureBurst: 2,
              perIpFailuresPerMinute: 2,
            ),
          ),
          credential,
        );
        try {
          expect(
            (await customApp.call(
              Request(
                'POST',
                Uri.parse('http://127.0.0.1/v1/store'),
                headers: {'authorization': 'Bearer $credential'},
              ),
            )).statusCode,
            201,
          );
          // A well-formed, allow-list-clean record: the `putBlob` stage is only
          // reached by a body that passes validation, so the same payload
          // exercises both stages.
          final bytes = _recordBlob(
            kind: 'choreographer',
            id: 'c1',
            body: {'id': 'c1', 'name': 'Alice Choreo'},
          );
          final hash = sha256.convert(bytes).toString();
          Future<Response> upload() => customApp.call(
            Request(
              'PUT',
              Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
              headers: {
                'authorization': 'Bearer $credential',
                'content-type': 'application/octet-stream',
              },
              body: bytes,
            ),
          );

          final first = await upload();
          expect(
            first.statusCode,
            404,
            reason: 'a vanished store is not a conflict',
          );
          expect(jsonDecode(await first.readAsString()), {
            'error': 'store not found',
          });
          expect((await upload()).statusCode, 404);
          // Counted: the budget is now spent, so the next one sheds. A `409`
          // raised through `_RequestFailure` never reaches the failure budget
          // and this would still be 404.
          expect(
            (await upload()).statusCode,
            429,
            reason: 'the 404 must consume the §5.4 failure budget',
          );
        } finally {
          lostStore.close();
          await dataDirectory.delete(recursive: true);
        }
      },
    );
  }

  // The manifest `PUT` had the same defect (#1925): `StoreEpochMismatch` meant
  // both "row gone" and "different epoch", and both answered an uncounted 409.
  // A gone store is now `StoreMissing` and a counted 404; a store recreated
  // under a new epoch is still the 409 §7.1 reserves.
  for (final stage in _ManifestStoreLossStage.values) {
    test('a manifest PUT whose store vanished during ${stage.label} is a '
        'counted 404', () async {
      final lostStore = _StoreLosingManifestRow(
        stage,
        const StoreMissing(),
        config: app.config,
        database: sqlite3.openInMemory(),
        breakGlassDatabase: sqlite3.openInMemory(),
        diagnosticDatabase: sqlite3.openInMemory(),
      );
      final credential = encodeSyncCredential(syncId);
      final customApp = _AuthenticatedApp(
        AthenaeumApp(
          config: app.config,
          store: lostStore,
          budgetLimits: const AthenaeumBudgetLimits(
            perIpFailureBurst: 2,
            perIpFailuresPerMinute: 2,
          ),
        ),
        credential,
      );
      try {
        final created = await customApp.call(
          Request(
            'POST',
            Uri.parse('http://127.0.0.1/v1/store'),
            headers: {'authorization': 'Bearer $credential'},
          ),
        );
        expect(created.statusCode, 201);
        final epoch =
            (jsonDecode(await created.readAsString())
                    as Map<String, Object?>)['epoch']!
                as String;
        final bytes = encodeSyncManifestUtf8(
          SyncManifest(
            deviceId: 'device-one',
            epoch: epoch,
            writtenAt: DateTime.utc(2026, 9, 3),
            records: const {},
          ),
        );
        Future<Response> upload() => customApp.call(
          Request(
            'PUT',
            Uri.parse('http://127.0.0.1/v1/manifests/device-one'),
            headers: {
              'authorization': 'Bearer $credential',
              'content-type': 'application/json',
            },
            body: bytes,
          ),
        );

        final first = await upload();
        expect(
          first.statusCode,
          404,
          reason: 'a vanished store is not a stale epoch',
        );
        expect(jsonDecode(await first.readAsString()), {
          'error': 'store not found',
        });
        expect((await upload()).statusCode, 404);
        expect(
          (await upload()).statusCode,
          429,
          reason: 'the 404 must consume the §5.4 failure budget',
        );
      } finally {
        lostStore.close();
      }
    });
  }

  // The store-raised mismatch is the 409 §7.1 reserves. Unlike the vanished
  // store it is a reset the client must see, not an unresolved-store request,
  // so it answers directly and is NOT charged to the failure budget: a third
  // request with a burst of 2 is still a 409, not a 429.
  for (final stage in _ManifestStoreLossStage.values) {
    test(
      'a manifest PUT whose epoch is stale at ${stage.label} is an uncounted '
      '409',
      () async {
        final staleStore = _StoreLosingManifestRow(
          stage,
          const StoreEpochMismatch(),
          config: app.config,
          database: sqlite3.openInMemory(),
          breakGlassDatabase: sqlite3.openInMemory(),
          diagnosticDatabase: sqlite3.openInMemory(),
        );
        final credential = encodeSyncCredential(syncId);
        final customApp = _AuthenticatedApp(
          AthenaeumApp(
            config: app.config,
            store: staleStore,
            budgetLimits: const AthenaeumBudgetLimits(
              perIpFailureBurst: 2,
              perIpFailuresPerMinute: 2,
            ),
          ),
          credential,
        );
        try {
          final created = await customApp.call(
            Request(
              'POST',
              Uri.parse('http://127.0.0.1/v1/store'),
              headers: {'authorization': 'Bearer $credential'},
            ),
          );
          expect(created.statusCode, 201);
          final epoch =
              (jsonDecode(await created.readAsString())
                      as Map<String, Object?>)['epoch']!
                  as String;
          final bytes = encodeSyncManifestUtf8(
            SyncManifest(
              deviceId: 'device-one',
              epoch: epoch,
              writtenAt: DateTime.utc(2026, 9, 3),
              records: const {},
            ),
          );
          Future<Response> upload() => customApp.call(
            Request(
              'PUT',
              Uri.parse('http://127.0.0.1/v1/manifests/device-one'),
              headers: {
                'authorization': 'Bearer $credential',
                'content-type': 'application/json',
              },
              body: bytes,
            ),
          );

          final first = await upload();
          expect(first.statusCode, 409);
          expect(jsonDecode(await first.readAsString()), {
            'error': 'stale manifest epoch',
          });
          expect((await upload()).statusCode, 409);
          expect((await upload()).statusCode, 409);
        } finally {
          staleStore.close();
        }
      },
    );
  }

  // Pins the handler's own body-epoch check (`manifest.epoch != current.epoch`),
  // which a recreated store reaches before the store is called. The
  // store-raised mismatch at the two catches is pinned by the injection tests
  // above.
  test('a manifest PUT into a recreated store is still a 409', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    final oldEpoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    expect(
      (await _send('DELETE', '/v1/store', syncId: syncId)).statusCode,
      204,
    );
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final response = await _send(
      'PUT',
      '/v1/manifests/device-one',
      syncId: syncId,
      body: encodeSyncManifestUtf8(
        SyncManifest(
          deviceId: 'device-one',
          epoch: oldEpoch,
          writtenAt: DateTime.utc(2026, 9, 3),
          records: const {},
        ),
      ),
      contentType: 'application/json',
    );
    expect(response.statusCode, 409);
  });

  test('the store raises StoreMissing for a gone row, not a mismatch', () {
    final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    expect(
      () => app.store.manifestUploadPreflight(
        idKey: idKey,
        epoch: 'a' * 32,
        deviceId: 'device-one',
      ),
      throwsA(isA<StoreMissing>()),
    );
    expect(
      () => app.store.putManifest(
        idKey: idKey,
        epoch: 'a' * 32,
        deviceId: 'device-one',
        etag: 'e',
        writtenAt: 0,
        body: Uint8List(0),
        referencedHashes: const [],
      ),
      throwsA(isA<StoreMissing>()),
    );
  });

  test('no blob route answers 409', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final bytes = _recordBlob(
      kind: 'choreographer',
      id: 'c1',
      body: {'id': 'c1', 'name': 'Alice Choreo'},
    );
    final hash = sha256.convert(bytes).toString();
    final otherHash = sha256.convert(Uint8List.fromList([9])).toString();

    // Every blob-route outcome this suite can reach, externally and by
    // injection. The external requests alone are NOT sufficient and this test
    // was briefly wrong for exactly that reason: a `DELETE /v1/store` followed
    // by an upload is caught by the handler's own `store.lookup` and answers
    // 404 whether or not the `StoreEpochMismatch` branches below it say 409, so
    // an external-only sweep stayed green against the unfixed code. The two
    // store-loss stages are the only requests that reach those branches, so
    // they are part of the sweep rather than a separate concern.
    final statuses = <String, int>{};
    Future<void> record(
      String label,
      Future<HttpClientResponse> response,
    ) async => statuses[label] = (await response).statusCode;

    await record(
      'put',
      _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      ),
    );
    await record(
      'put again',
      _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      ),
    );
    await record('get', _send('GET', '/v1/blobs/$hash', syncId: syncId));
    await record(
      'get absent',
      _send('GET', '/v1/blobs/$otherHash', syncId: syncId),
    );
    await record(
      'put mismatched body',
      _send(
        'PUT',
        '/v1/blobs/$otherHash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      ),
    );
    expect(
      (await _send('DELETE', '/v1/store', syncId: syncId)).statusCode,
      204,
    );
    await record(
      'put into a deleted store',
      _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      ),
    );

    for (final stage in _BlobStoreLossStage.values) {
      final lostStore = _StoreLosingItsRow(
        stage,
        config: app.config,
        database: sqlite3.openInMemory(),
        breakGlassDatabase: sqlite3.openInMemory(),
        diagnosticDatabase: sqlite3.openInMemory(),
      );
      final credential = encodeSyncCredential(syncId);
      final lossApp = _AuthenticatedApp(
        AthenaeumApp(config: app.config, store: lostStore),
        credential,
      );
      try {
        expect(
          (await lossApp.call(
            Request(
              'POST',
              Uri.parse('http://127.0.0.1/v1/store'),
              headers: {'authorization': 'Bearer $credential'},
            ),
          )).statusCode,
          201,
        );
        statuses['put losing the store at ${stage.label}'] =
            (await lossApp.call(
              Request(
                'PUT',
                Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
                headers: {
                  'authorization': 'Bearer $credential',
                  'content-type': 'application/octet-stream',
                },
                body: bytes,
              ),
            )).statusCode;
      } finally {
        lostStore.close();
      }
    }

    expect(statuses, {
      'put': 201,
      'put again': 200,
      'get': 200,
      'get absent': 404,
      'put mismatched body': 400,
      'put into a deleted store': 404,
      'put losing the store at the quota preflight': 404,
      'put losing the store at the write': 404,
    });
    expect(
      statuses.values,
      everyElement(isNot(409)),
      reason: '§7.1 reserves 409 for manifest PUT and POST /v1/store',
    );
  });

  test(
    'server-wide shedding preserves existing-store and resource behavior',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      for (
        var attempt = 0;
        attempt < maxFailedResolutionsServerWide;
        attempt++
      ) {
        final response = await _send(
          'GET',
          '/v1/store',
          syncId: 'global-$attempt-café-staple',
          headers: {'x-test-ip': 'address-$attempt'},
        );
        expect(response.statusCode, 404);
      }
      expect(
        (await _send(
          'GET',
          '/v1/store',
          syncId: 'global-final-café-staple',
          headers: {'x-test-ip': 'address-final'},
        )).statusCode,
        429,
      );
      expect((await _send('GET', '/v1/store', syncId: syncId)).statusCode, 200);
      final missingBlob = await _send(
        'GET',
        '/v1/blobs/${'c' * 64}',
        syncId: syncId,
      );
      expect(missingBlob.statusCode, 404);
    },
  );

  test('creation cap does not hide an existing-store conflict', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    // One creation per address, so the server-wide row is what refuses the
    // last one and not the per-address row in front of it (spec §5.4).
    for (var attempt = 0; attempt < maxStoreCreationsPerMinute - 1; attempt++) {
      expect(
        (await _send(
          'POST',
          '/v1/store',
          syncId: 'creation-$attempt-café-staple',
          headers: {'x-test-ip': 'creator-$attempt'},
        )).statusCode,
        201,
      );
    }
    expect(
      (await _send(
        'POST',
        '/v1/store',
        syncId: 'over-cap-café-staple',
        headers: {'x-test-ip': 'creator-over-cap'},
      )).statusCode,
      429,
    );
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 409);
  });

  test('failed store creation does not consume the creation budget', () async {
    final database = sqlite3.openInMemory();
    final customStore = AthenaeumStore(config: app.config, database: database);
    final customApp = AthenaeumApp(
      config: app.config,
      store: customStore,
      budgetLimits: const AthenaeumBudgetLimits(creationsPerMinute: 1),
    );
    addTearDown(customStore.close);
    database.execute(
      'CREATE TRIGGER fail_store_create BEFORE INSERT ON stores '
      "BEGIN SELECT RAISE(ABORT, 'injected create failure'); END",
    );
    Future<Response> createRequest() => customApp.call(
      Request(
        'POST',
        Uri.parse('http://127.0.0.1/v1/store'),
        headers: {
          'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
        },
      ),
    );

    expect((await createRequest()).statusCode, 500);
    database.execute('DROP TRIGGER fail_store_create');
    expect((await createRequest()).statusCode, 201);
  });

  test('concurrent identical blob uploads are idempotent', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final bytes = testRecord('one');
    final hash = sha256.convert(bytes).toString();
    // Each upload comes from its own address: one address may hold only
    // [defaultMaxLargeBodiesInFlightPerIp] uploads at once, and whether eight
    // from one address overlap depends on how the platform schedules them.
    final responses = await Future.wait(
      List.generate(
        8,
        (i) => _send(
          'PUT',
          '/v1/blobs/$hash',
          syncId: syncId,
          body: bytes,
          contentType: 'application/octet-stream',
          headers: {'x-test-ip': 'uploader-$i'},
        ),
      ),
    );
    expect(
      responses.where((response) => response.statusCode == 201),
      hasLength(1),
    );
    expect(
      responses.where((response) => response.statusCode == 200),
      hasLength(7),
    );
    for (final response in responses) {
      await response.drain<void>();
    }
    final fetched = await _send('GET', '/v1/blobs/$hash', syncId: syncId);
    expect(await fetched.bodyBytes(), equals(bytes));
  });

  test('epoch changes are rejected at the write boundary', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    final createdBody =
        jsonDecode(await created.body()) as Map<String, Object?>;
    final epoch = createdBody['epoch']! as String;
    final manifest = SyncManifest(
      deviceId: 'device-one',
      epoch: epoch,
      writtenAt: DateTime.utc(2026, 9, 3),
      records: const {},
    );
    expect(
      (await _send('DELETE', '/v1/store', syncId: syncId)).statusCode,
      204,
    );
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    final body = encodeSyncManifestUtf8(manifest);
    expect(
      () => app.store.putManifest(
        idKey: idKey,
        epoch: epoch,
        deviceId: manifest.deviceId,
        etag: rawBodyHash(body),
        writtenAt: manifest.writtenAt.millisecondsSinceEpoch ~/ 1000,
        body: body,
        referencedHashes: const [],
      ),
      throwsA(isA<StoreEpochMismatch>()),
    );
    expect(
      () => app.store.putBlob(
        idKey: idKey,
        epoch: epoch,
        hash: 'a' * 64,
        body: Uint8List(0),
      ),
      returnsNormally,
    );
    expect(app.store.blobFile(idKey, epoch, 'a' * 64).existsSync(), isTrue);
  });

  test('method-not-allowed responses advertise the route methods', () async {
    final store = await _send('PUT', '/v1/store', syncId: syncId);
    expect(store.statusCode, 405);
    expect(store.headers.value('allow'), 'GET, POST, DELETE');
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final blob = await _send('POST', '/v1/blobs/${'a' * 64}', syncId: syncId);
    expect(blob.statusCode, 405);
    expect(blob.headers.value('allow'), 'GET, PUT');
    final missing = await _send('GET', '/v1/blobs/missing', syncId: syncId);
    expect(missing.statusCode, 405);
    expect(missing.headers.value('allow'), 'POST');
  });

  test(
    'streaming body limits cancel input at the first oversized chunk',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      var yielded = 0;
      Stream<List<int>> oversizedBody() async* {
        yielded++;
        yield Uint8List(maxBlobBytes + 1);
        yielded++;
        yield Uint8List(1);
      }

      final request = Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/${'d' * 64}'),
        headers: {
          'authorization': 'Bearer ${encodeSyncCredential(syncId)}',
          'content-type': 'application/octet-stream',
        },
        body: oversizedBody(),
      );
      final response = await app.call(request);
      expect(response.statusCode, 413);
      expect(yielded, 1);
    },
  );

  test(
    'missing-hash limits cancel input before retaining later chunks',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      var yielded = 0;
      final firstChunk = utf8.encode(
        '{"hashes":[${List<int>.filled(maxMissingHashes + 1, 0).join(',')}]',
      );
      Stream<List<int>> oversizedHashes() async* {
        yielded++;
        yield Uint8List.fromList(firstChunk);
        yielded++;
        yield Uint8List.fromList([0x7d]);
      }

      final response = await app.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/blobs/missing'),
          headers: {
            'authorization': 'Bearer ${encodeSyncCredential(syncId)}',
            'content-type': 'application/json',
          },
          body: oversizedHashes(),
        ),
      );
      expect(response.statusCode, 413);
      expect(yielded, 1);
    },
  );

  test(
    'JSON depth limits cancel input before retaining later chunks',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      var yielded = 0;
      Stream<List<int>> overlyDeepJson() async* {
        yielded++;
        yield Uint8List.fromList(
          utf8.encode('{"hashes":${'[' * maxJsonDepth}'),
        );
        yielded++;
        yield Uint8List.fromList(utf8.encode("0${']' * maxJsonDepth}"));
      }

      final response = await app.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/blobs/missing'),
          headers: {
            'authorization': 'Bearer ${encodeSyncCredential(syncId)}',
            'content-type': 'application/json',
          },
          body: overlyDeepJson(),
        ),
      );
      expect(response.statusCode, 413);
      expect(yielded, 1);
    },
  );

  test(
    'manifest JSON depth limits cancel input before retaining later chunks',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      var yielded = 0;
      Stream<List<int>> overlyDeepManifest() async* {
        yielded++;
        yield Uint8List.fromList(utf8.encode('[' * (maxJsonDepth + 1)));
        yielded++;
        yield Uint8List.fromList(utf8.encode(']' * (maxJsonDepth + 1)));
      }

      final response = await app.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/manifests/device-one'),
          headers: {
            'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
            'content-type': 'application/json',
          },
          body: overlyDeepManifest(),
        ),
      );
      expect(response.statusCode, 413);
      expect(yielded, 1);
    },
  );

  test(
    'escaped duplicate hashes keys are rejected before later chunks are read',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      var yielded = 0;
      Stream<List<int>> duplicateHashes() async* {
        yielded++;
        yield Uint8List.fromList(utf8.encode(r'{"hashes":[],"hash\u0065s":['));
        yielded++;
        yield Uint8List.fromList(utf8.encode('0' * (maxMissingHashes + 1)));
      }

      final response = await app.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/blobs/missing'),
          headers: {
            'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
            'content-type': 'application/json',
          },
          body: duplicateHashes(),
        ),
      );
      expect(response.statusCode, 400);
      expect(yielded, 1);
    },
  );

  test(
    'nested hashes extension fields remain opaque to the request scanner',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      final response = await _send(
        'POST',
        '/v1/blobs/missing',
        syncId: syncId,
        contentType: 'application/json',
        body: Uint8List.fromList(
          utf8.encode(
            '{"extension":{"hashes":[${List.filled(10001, '0').join(',')}]},'
            '"hashes":[]}',
          ),
        ),
      );
      expect(response.statusCode, 200);
      expect(await response.body(), '{"missing":[]}');
    },
  );

  test('ordinary requests retry queued filesystem cleanup', () async {
    final customDirectory = await Directory.systemTemp.createTemp(
      'athenaeum-request-retry-',
    );
    var failDelete = true;
    final customConfig = AthenaeumConfig(
      dataDirectory: customDirectory.path,
      pepper: List<int>.filled(32, 0x42),
    );
    final customStore = AthenaeumStore(
      config: customConfig,
      deleteDirectory: (directory) {
        if (failDelete) {
          throw const FileSystemException('injected filesystem failure');
        }
        directory.deleteSync(recursive: true);
      },
    );
    final customApp = AthenaeumApp(config: customConfig, store: customStore);
    addTearDown(() async {
      customStore.close();
      await customDirectory.delete(recursive: true);
    });

    final idKey = deriveIncomingSyncIdKey(syncId, customConfig.pepper);
    final created = customStore.create(idKey);
    customStore.putBlob(
      idKey: idKey,
      epoch: created.epoch,
      hash: 'f' * 64,
      body: Uint8List.fromList([5]),
    );
    final blobFile = customStore.blobFile(idKey, created.epoch, 'f' * 64);
    customStore.deleteStore(idKey);
    expect(blobFile.existsSync(), isTrue);

    failDelete = false;
    final response = await customApp.call(
      Request(
        'GET',
        Uri.parse('http://127.0.0.1/v1/store'),
        headers: {'authorization': 'Bearer ${encodeSyncCredential(syncId)}'},
      ),
    );
    expect(response.statusCode, 404);
    expect(blobFile.existsSync(), isFalse);
  });

  test('a request drains as many cleanup jobs as its time budget allows, '
      'not a fixed few', () async {
    final customDirectory = await Directory.systemTemp.createTemp(
      'athenaeum-request-retry-budget-',
    );
    final customConfig = AthenaeumConfig(
      dataDirectory: customDirectory.path,
      pepper: List<int>.filled(32, 0x42),
    );
    // A clock that never advances: the budget is never spent.
    final customStore = AthenaeumStore(
      config: customConfig,
      elapsed: () => Duration.zero,
    );
    final customApp = AthenaeumApp(config: customConfig, store: customStore);
    addTearDown(() async {
      customStore.close();
      await customDirectory.delete(recursive: true);
    });
    const queued = 4 * maxPendingDeletionRetriesPerRequest;
    for (var index = 0; index < queued; index++) {
      customStore.database.execute(
        'INSERT INTO blob_deletion_jobs (id_key, epoch, hash, queued_at) '
        'VALUES (?, ?, ?, ?)',
        ['e' * 64, 'f' * 32, index.toRadixString(16).padLeft(64, '0'), 0],
      );
    }

    final response = await customApp.call(
      Request(
        'GET',
        Uri.parse('http://127.0.0.1/v1/store'),
        headers: {'authorization': 'Bearer ${encodeSyncCredential(syncId)}'},
      ),
    );
    expect(response.statusCode, 404);
    expect(
      customStore.database.select('SELECT 1 FROM blob_deletion_jobs'),
      isEmpty,
    );
  });

  group('request cleanup', () {
    late Directory directory;
    late AthenaeumConfig config;
    setUp(() async {
      directory = await Directory.systemTemp.createTemp(
        'athenaeum-request-retry-bounds-',
      );
      config = AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      );
    });
    tearDown(() => directory.delete(recursive: true));

    Future<void> request(AthenaeumStore store) async {
      final response = await AthenaeumApp(config: config, store: store).call(
        Request(
          'GET',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': 'Bearer ${encodeSyncCredential(syncId)}'},
        ),
      );
      expect(response.statusCode, 404);
    }

    void queue(AthenaeumStore store, int count) {
      for (var index = 0; index < count; index++) {
        final hash = index.toRadixString(16).padLeft(64, '0');
        store.blobFile('e' * 64, 'f' * 32, hash)
          ..createSync(recursive: true)
          ..writeAsBytesSync([1]);
        store.database.execute(
          'INSERT INTO blob_deletion_jobs (id_key, epoch, hash, queued_at) '
          'VALUES (?, ?, ?, ?)',
          ['e' * 64, 'f' * 32, hash, 0],
        );
      }
    }

    int queued(AthenaeumStore store) =>
        store.database
                .select('SELECT COUNT(*) AS n FROM blob_deletion_jobs')
                .single['n']
            as int;

    test('stops once its time budget is spent', () async {
      // Every job takes longer than the whole budget.
      var elapsed = Duration.zero;
      final store = AthenaeumStore(
        config: config,
        elapsed: () => elapsed += requestPendingDeletionBudget,
      );
      addTearDown(store.close);
      queue(store, 10);
      await request(store);
      expect(queued(store), 9);
    });

    test('stops at the first job that fails, which keeps failing', () async {
      var attempts = 0;
      final store = AthenaeumStore(
        config: config,
        elapsed: () => Duration.zero,
        deleteFile: (_) {
          attempts++;
          throw const FileSystemException('injected');
        },
      );
      addTearDown(store.close);
      queue(store, 10);
      attempts = 0;
      await request(store);
      expect(attempts, 1);
      expect(queued(store), 10);
    });
  });

  test(
    'blob PUT reports 404 when the store is deleted during body read',
    () async {
      final created = await _send('POST', '/v1/store', syncId: syncId);
      expect(created.statusCode, 201);
      final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
      final bytes = testRecord('one');
      final hash = sha256.convert(bytes).toString();
      final response = await app.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
          headers: {
            'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
            'content-type': 'application/octet-stream',
          },
          body: Stream<List<int>>.multi((controller) {
            app.store.deleteStore(idKey);
            controller
              ..add(bytes)
              ..close();
          }),
        ),
      );
      expect(response.statusCode, 404);
    },
  );

  test('request cleanup failures do not abort the request', () async {
    final directory = await Directory.systemTemp.createTemp(
      'athenaeum-request-cleanup-failure-',
    );
    final database = sqlite3.openInMemory();
    final customStore = AthenaeumStore(
      config: AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      ),
      database: database,
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
    );
    final customApp = AthenaeumApp(
      config: customStore.config,
      store: customStore,
    );
    addTearDown(() async {
      customStore.close();
      await directory.delete(recursive: true);
    });

    final idKey = deriveIncomingSyncIdKey(syncId, customStore.config.pepper);
    customStore.create(idKey);
    database.execute(
      'CREATE TRIGGER fail_request_cleanup '
      'BEFORE DELETE ON deletion_jobs '
      "BEGIN SELECT RAISE(ABORT, 'injected cleanup failure'); END",
    );
    customStore.deleteStore(idKey);

    final response = await customApp.call(
      Request(
        'GET',
        Uri.parse('http://127.0.0.1/v1/store'),
        headers: {
          'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
        },
      ),
    );
    expect(response.statusCode, 404);
  });

  test('manifest PUT collects old unreferenced blobs', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    final createdBody =
        jsonDecode(await created.body()) as Map<String, Object?>;
    final epoch = createdBody['epoch']! as String;
    final bytes = testRecord('one');
    final hash = sha256.convert(bytes).toString();
    expect(
      (await _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      )).statusCode,
      201,
    );
    final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    final blobFile = app.store.blobFile(idKey, epoch, hash);
    app.store.database.execute(
      'UPDATE blob_refs SET uploaded_at = ? '
      'WHERE id_key = ? AND epoch = ? AND hash = ?',
      [
        DateTime.utc(2026, 9, 1).millisecondsSinceEpoch ~/ 1000,
        idKey,
        epoch,
        hash,
      ],
    );
    expect(blobFile.existsSync(), isTrue);

    final manifest = SyncManifest(
      deviceId: 'device-one',
      epoch: epoch,
      writtenAt: DateTime.utc(2026, 9, 3),
      records: const {},
    );
    expect(
      (await _send(
        'PUT',
        '/v1/manifests/device-one',
        syncId: syncId,
        body: encodeSyncManifestUtf8(manifest),
        contentType: 'application/json',
      )).statusCode,
      201,
    );
    expect(blobFile.existsSync(), isFalse);
  });

  test('manifest PUT collects stale-epoch unreferenced blobs', () async {
    final created = await _send('POST', '/v1/store', syncId: syncId);
    final currentEpoch =
        (jsonDecode(await created.body()) as Map<String, Object?>)['epoch']!
            as String;
    final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    final staleEpoch = 'd' * 32;
    final bytes = Uint8List.fromList([6, 5, 4]);
    final hash = sha256.convert(bytes).toString();
    app.store.putBlob(idKey: idKey, epoch: staleEpoch, hash: hash, body: bytes);
    app.store.database.execute(
      'UPDATE blob_refs SET uploaded_at = ? '
      'WHERE id_key = ? AND epoch = ? AND hash = ?',
      [
        DateTime.now()
                .subtract(const Duration(days: 2))
                .millisecondsSinceEpoch ~/
            1000,
        idKey,
        staleEpoch,
        hash,
      ],
    );
    final staleBlobFile = app.store.blobFile(idKey, staleEpoch, hash);

    final manifest = SyncManifest(
      deviceId: 'device-stale-epoch',
      epoch: currentEpoch,
      writtenAt: DateTime.now(),
      records: const {},
    );
    expect(
      (await _send(
        'PUT',
        '/v1/manifests/device-stale-epoch',
        syncId: syncId,
        body: encodeSyncManifestUtf8(manifest),
        contentType: 'application/json',
      )).statusCode,
      201,
    );
    expect(staleBlobFile.existsSync(), isFalse);
  });

  test(
    'manifest publication succeeds when post-publication GC fails',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'athenaeum-manifest-gc-failure-',
      );
      final customStore = AthenaeumStore(
        config: AthenaeumConfig(
          dataDirectory: directory.path,
          pepper: List<int>.filled(32, 0x42),
        ),
        database: sqlite3.openInMemory(),
        breakGlassDatabase: sqlite3.openInMemory(),
        diagnosticDatabase: sqlite3.openInMemory(),
      );
      final customApp = AthenaeumApp(
        config: customStore.config,
        store: customStore,
      );
      addTearDown(() async {
        customStore.close();
        await directory.delete(recursive: true);
      });

      final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
      expect(
        (await customApp.call(
          Request(
            'POST',
            Uri.parse('http://127.0.0.1/v1/store'),
            headers: {'authorization': authorization},
          ),
        )).statusCode,
        201,
      );
      final idKey = deriveIncomingSyncIdKey(syncId, customStore.config.pepper);
      final epoch = customStore.lookup(idKey)!.epoch;
      customStore.database.execute(
        'INSERT INTO blob_refs (id_key, epoch, hash, size, uploaded_at) '
        'VALUES (?, ?, ?, ?, ?)',
        [idKey, epoch, 'b' * 64, 1, 0],
      );
      customStore.database.execute(
        'INSERT INTO manifests '
        '(id_key, epoch, device_id, etag, written_at, body) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          idKey,
          epoch,
          'poisoned',
          'a' * 64,
          0,
          Uint8List.fromList([0]),
        ],
      );
      final manifest = SyncManifest(
        deviceId: 'device-one',
        epoch: epoch,
        writtenAt: DateTime.utc(2026, 9, 3),
        records: const {},
      );

      final response = await customApp.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/manifests/device-one'),
          headers: {
            'authorization': authorization,
            'content-type': 'application/json',
          },
          body: encodeSyncManifestUtf8(manifest),
        ),
      );

      expect(response.statusCode, 201);
      expect(customStore.manifest(idKey, epoch, 'device-one'), isNotNull);
    },
  );

  test('DELETE /v1/store removes a grace-protected blob immediately', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final bytes = testRecord('one');
    final hash = sha256.convert(bytes).toString();
    expect(
      (await _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      )).statusCode,
      201,
    );
    final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    final epoch = app.store.lookup(idKey)!.epoch;
    final file = app.store.blobFile(idKey, epoch, hash);
    expect(file.existsSync(), isTrue);
    expect(
      (await _send('DELETE', '/v1/store', syncId: syncId)).statusCode,
      204,
    );
    expect(file.existsSync(), isFalse);
    expect(app.store.lookup(idKey), isNull);
  });

  test(
    'aggregate store quotas return 507 before persistent allocation',
    () async {
      final created = await _send('POST', '/v1/store', syncId: syncId);
      final createdBody =
          jsonDecode(await created.body()) as Map<String, Object?>;
      final epoch = createdBody['epoch']! as String;
      final idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
      app.store.database.execute(
        'UPDATE stores SET bytes_used = ? WHERE id_key = ?',
        [maxStoreBytes, idKey],
      );
      final bytes = testRecord('one');
      final hash = sha256.convert(bytes).toString();
      final response = await _send(
        'PUT',
        '/v1/blobs/$hash',
        syncId: syncId,
        body: bytes,
        contentType: 'application/octet-stream',
      );
      expect(response.statusCode, 507);
      expect(app.store.blobFile(idKey, epoch, hash).existsSync(), isFalse);

      app.store.database.execute(
        'UPDATE stores SET bytes_used = 0 WHERE id_key = ?',
        [idKey],
      );
      for (var index = 0; index < maxStoreDevices; index++) {
        final manifest = SyncManifest(
          deviceId: 'quota-device-$index',
          epoch: epoch,
          writtenAt: DateTime.utc(2026, 9, 3),
          records: const {},
        );
        expect(
          (await _send(
            'PUT',
            '/v1/manifests/quota-device-$index',
            syncId: syncId,
            body: encodeSyncManifestUtf8(manifest),
            contentType: 'application/json',
          )).statusCode,
          201,
        );
      }
      final overDeviceLimit = SyncManifest(
        deviceId: 'quota-device-over-cap',
        epoch: epoch,
        writtenAt: DateTime.utc(2026, 9, 3),
        records: const {},
      );
      expect(
        (await _send(
          'PUT',
          '/v1/manifests/quota-device-over-cap',
          syncId: syncId,
          body: encodeSyncManifestUtf8(overDeviceLimit),
          contentType: 'application/json',
        )).statusCode,
        507,
      );
    },
  );

  test(
    'manifest PUT over the byte quota returns 507 without storing',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'athenaeum-manifest-byte-quota-',
      );
      final customStore = AthenaeumStore(
        config: AthenaeumConfig(
          dataDirectory: directory.path,
          pepper: List<int>.filled(32, 0x42),
        ),
        database: sqlite3.openInMemory(),
        breakGlassDatabase: sqlite3.openInMemory(),
        diagnosticDatabase: sqlite3.openInMemory(),
        quotaLimits: const AthenaeumQuotaLimits(maxBytes: 10),
      );
      final customApp = AthenaeumApp(
        config: customStore.config,
        store: customStore,
      );
      addTearDown(() async {
        customStore.close();
        await directory.delete(recursive: true);
      });
      final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
      var pulled = 0;
      Stream<List<int>> chunks(Uint8List body) async* {
        for (final byte in body) {
          pulled++;
          yield [byte];
        }
      }

      Future<Response> request(
        String method,
        String path, {
        Uint8List? body,
        bool declareLength = true,
      }) => customApp.call(
        Request(
          method,
          Uri.parse('http://127.0.0.1$path'),
          headers: {
            'authorization': authorization,
            if (body != null) 'content-type': 'application/json',
            if (body != null && declareLength)
              'content-length': '${body.length}',
          },
          body: body == null ? null : chunks(body),
        ),
      );

      final created = await request('POST', '/v1/store');
      expect(created.statusCode, 201);
      final epoch =
          (jsonDecode(await created.readAsString())
                  as Map<String, Object?>)['epoch']!
              as String;
      final body = encodeSyncManifestUtf8(
        SyncManifest(
          deviceId: 'device-a',
          epoch: epoch,
          writtenAt: DateTime.utc(2026, 9, 3),
          records: const {},
        ),
      );
      expect(body.length, greaterThan(20));
      for (final declareLength in [true, false]) {
        pulled = 0;
        expect(
          (await request(
            'PUT',
            '/v1/manifests/device-a',
            body: body,
            declareLength: declareLength,
          )).statusCode,
          507,
          reason: 'declareLength=$declareLength',
        );
        // The over-quota body must be refused before it is buffered: a
        // declared length is refused unread, a streamed one is cut off at
        // the quota rather than read to the end.
        expect(
          pulled,
          declareLength ? 0 : lessThan(body.length),
          reason: 'declareLength=$declareLength',
        );
      }
      final idKey = deriveIncomingSyncIdKey(syncId, customApp.config.pepper);
      expect(customStore.manifest(idKey, epoch, 'device-a'), isNull);
    },
  );

  test('blob-count quota rejects the next unique upload', () async {
    final directory = await Directory.systemTemp.createTemp(
      'athenaeum-blob-quota-',
    );
    final customStore = AthenaeumStore(
      config: AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      ),
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: const AthenaeumQuotaLimits(maxBlobs: 1),
    );
    final customApp = AthenaeumApp(
      config: customStore.config,
      store: customStore,
    );
    addTearDown(() async {
      customStore.close();
      await directory.delete(recursive: true);
    });
    final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
    Future<Response> request(String method, String path, {Uint8List? body}) =>
        customApp.call(
          Request(
            method,
            Uri.parse('http://127.0.0.1$path'),
            headers: {
              'authorization': authorization,
              if (body != null) 'content-type': 'application/octet-stream',
            },
            body: body,
          ),
        );

    expect((await request('POST', '/v1/store')).statusCode, 201);
    final firstBody = testRecord('one');
    final firstHash = sha256.convert(firstBody).toString();
    expect(
      (await request(
        'PUT',
        '/v1/blobs/$firstHash',
        body: firstBody,
      )).statusCode,
      201,
    );
    final secondBody = testRecord('two');
    final secondHash = sha256.convert(secondBody).toString();
    expect(
      (await request(
        'PUT',
        '/v1/blobs/$secondHash',
        body: secondBody,
      )).statusCode,
      507,
    );
    final idKey = deriveIncomingSyncIdKey(syncId, customStore.config.pepper);
    final epoch = customStore.lookup(idKey)!.epoch;
    expect(
      customStore.blobFile(idKey, epoch, secondHash).existsSync(),
      isFalse,
    );
  });

  test('streaming byte quota rejects before buffering later chunks', () async {
    final directory = await Directory.systemTemp.createTemp(
      'athenaeum-stream-quota-',
    );
    final customStore = AthenaeumStore(
      config: AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      ),
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: const AthenaeumQuotaLimits(maxBytes: 3),
    );
    final customApp = AthenaeumApp(
      config: customStore.config,
      store: customStore,
    );
    addTearDown(() async {
      customStore.close();
      await directory.delete(recursive: true);
    });
    final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
    expect(
      (await customApp.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': authorization},
        ),
      )).statusCode,
      201,
    );
    final firstChunk = Uint8List.fromList([1, 2, 3, 4]);
    final hash = sha256.convert(firstChunk).toString();
    var yielded = 0;
    Stream<List<int>> body() async* {
      yielded++;
      yield firstChunk;
      yielded++;
      yield Uint8List.fromList([5]);
    }

    final response = await customApp.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
        headers: {
          'authorization': authorization,
          'content-type': 'application/octet-stream',
        },
        body: body(),
      ),
    );
    expect(response.statusCode, 507);
    expect(yielded, 1);
    final idKey = deriveIncomingSyncIdKey(syncId, customStore.config.pepper);
    final epoch = customStore.lookup(idKey)!.epoch;
    expect(customStore.blobFile(idKey, epoch, hash).existsSync(), isFalse);
  });

  test('device quota rejects before buffering the manifest body', () async {
    final directory = await Directory.systemTemp.createTemp(
      'athenaeum-device-quota-',
    );
    final customStore = AthenaeumStore(
      config: AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      ),
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: const AthenaeumQuotaLimits(maxDevices: 1),
    );
    final customApp = AthenaeumApp(
      config: customStore.config,
      store: customStore,
    );
    addTearDown(() async {
      customStore.close();
      await directory.delete(recursive: true);
    });
    final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
    expect(
      (await customApp.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': authorization},
        ),
      )).statusCode,
      201,
    );
    final idKey = deriveIncomingSyncIdKey(syncId, customStore.config.pepper);
    final epoch = customStore.lookup(idKey)!.epoch;
    customStore.putManifest(
      idKey: idKey,
      epoch: epoch,
      deviceId: 'device-one',
      etag: 'a' * 64,
      writtenAt: 0,
      body: Uint8List.fromList([1]),
      referencedHashes: const [],
    );
    var yielded = 0;
    Stream<List<int>> body() async* {
      yielded++;
      yield Uint8List.fromList([1]);
      yielded++;
      yield Uint8List.fromList([2]);
    }

    final response = await customApp.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/manifests/device-two'),
        headers: {
          'authorization': authorization,
          'content-type': 'application/json',
        },
        body: body(),
      ),
    );
    expect(response.statusCode, 507);
    expect(yielded, 0);
  });

  test('per-request size errors precede aggregate quota errors', () async {
    final directory = await Directory.systemTemp.createTemp(
      'athenaeum-size-quota-',
    );
    final customStore = AthenaeumStore(
      config: AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      ),
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: const AthenaeumQuotaLimits(maxBytes: 0),
    );
    final customApp = AthenaeumApp(
      config: customStore.config,
      store: customStore,
    );
    addTearDown(() async {
      customStore.close();
      await directory.delete(recursive: true);
    });
    final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
    expect(
      (await customApp.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': authorization},
        ),
      )).statusCode,
      201,
    );
    final response = await customApp.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/${'a' * 64}'),
        headers: {
          'authorization': authorization,
          'content-type': 'application/octet-stream',
          'content-length': '${maxBlobBytes + 1}',
        },
      ),
    );
    expect(response.statusCode, 413);
  });

  test('gzip blob quota uses decompressed size', () async {
    // Stored uncompressed, so the encoded body is larger than the quota and
    // only counting the decoded size admits it.
    final body = testRecord('one');
    final directory = await Directory.systemTemp.createTemp(
      'athenaeum-gzip-quota-',
    );
    final customStore = AthenaeumStore(
      config: AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      ),
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: AthenaeumQuotaLimits(maxBytes: body.length),
    );
    final customApp = AthenaeumApp(
      config: customStore.config,
      store: customStore,
    );
    addTearDown(() async {
      customStore.close();
      await directory.delete(recursive: true);
    });
    final authorization = ['Bearer', encodeSyncCredential(syncId)].join(' ');
    expect(
      (await customApp.call(
        Request(
          'POST',
          Uri.parse('http://127.0.0.1/v1/store'),
          headers: {'authorization': authorization},
        ),
      )).statusCode,
      201,
    );

    final compressed = Uint8List.fromList(GZipCodec(level: 0).encode(body));
    final hash = sha256.convert(body).toString();
    final response = await customApp.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
        headers: {
          'authorization': authorization,
          'content-type': 'application/octet-stream',
          'content-encoding': 'gzip',
          'content-length': '${compressed.length}',
        },
        body: compressed,
      ),
    );
    expect(response.statusCode, 201);
  });

  test('production diagnostics persist and expire safely', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final hash = 'a' * 64;
    final response = await _send(
      'PUT',
      '/v1/blobs/$hash',
      syncId: syncId,
      body: Uint8List.fromList([1, 2, 3]),
      contentType: 'application/octet-stream',
    );
    expect(response.statusCode, 400);
    final rows = app.store.diagnosticDatabase.select(
      'SELECT status, id_key, hash, recorded_at FROM diagnostic_events',
    );
    expect(rows, hasLength(1));
    expect(rows.single['status'], 400);
    expect(rows.single['id_key'], isNot(syncId));
    expect(rows.single['hash'], hash);
    app.store.diagnosticDatabase
        .execute('UPDATE diagnostic_events SET recorded_at = ?', [
          DateTime.now()
                  .subtract(const Duration(days: 31))
                  .millisecondsSinceEpoch ~/
              1000,
        ]);
    app.store.purgeExpiredDiagnostics();
    expect(
      app.store.diagnosticDatabase.select('SELECT * FROM diagnostic_events'),
      isEmpty,
    );
  });

  test('declared oversized bodies produce safe diagnostics', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final hash = 'b' * 64;
    final response = await app.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
        headers: {
          'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
          'content-type': 'application/octet-stream',
          'content-length': '${maxBlobBytes + 1}',
        },
      ),
    );
    expect(response.statusCode, 413);
    final rows = app.store.diagnosticDatabase.select(
      'SELECT status, id_key, hash FROM diagnostic_events',
    );
    expect(rows, hasLength(1));
    expect(rows.single['status'], 413);
    expect(
      rows.single['id_key'],
      deriveIncomingSyncIdKey(syncId, app.config.pepper),
    );
    expect(rows.single['hash'], hash);
  });

  test('rejection diagnostics contain only derived identifiers', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final events = <AthenaeumDiagnosticEvent>[];
    final customApp = AthenaeumApp(
      config: app.config,
      store: app.store,
      diagnosticLogger: events.add,
    );
    final hash = 'a' * 64;
    final response = await customApp.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/$hash'),
        headers: {
          'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
          'content-type': 'application/octet-stream',
        },
        body: Uint8List.fromList([1, 2, 3]),
      ),
    );
    expect(response.statusCode, 400);
    expect(events, hasLength(1));
    expect(events.single.status, 400);
    expect(
      events.single.idKey,
      deriveIncomingSyncIdKey(syncId, app.config.pepper),
    );
    expect(events.single.hash, hash);
    expect(events.single.retention, const Duration(days: 30));
    final serialized = jsonEncode(events.single.toJson());
    expect(serialized, isNot(contains(encodeSyncCredential(syncId))));
    expect(serialized, isNot(contains(syncId)));
    expect(serialized, isNot(contains('1,2,3')));
  });

  test('diagnostic sink failures do not replace protocol responses', () async {
    expect((await _send('POST', '/v1/store', syncId: syncId)).statusCode, 201);
    final customApp = AthenaeumApp(
      config: app.config,
      store: app.store,
      diagnosticLogger: (_) {
        throw StateError('injected logger failure');
      },
    );
    final response = await customApp.call(
      Request(
        'PUT',
        Uri.parse('http://127.0.0.1/v1/blobs/${'c' * 64}'),
        headers: {
          'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
          'content-type': 'application/octet-stream',
        },
        body: Uint8List.fromList([1, 2, 3]),
      ),
    );
    expect(response.statusCode, 400);
  });

  test(
    'manifest path device identifiers are absent from diagnostics',
    () async {
      expect(
        (await _send('POST', '/v1/store', syncId: syncId)).statusCode,
        201,
      );
      final rawDeviceId = 'a' * 64;
      final response = await app.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/manifests/$rawDeviceId'),
          headers: {
            'authorization': ['Bearer', encodeSyncCredential(syncId)].join(' '),
            'content-type': 'text/plain',
          },
        ),
      );
      expect(response.statusCode, 415);
      final rows = app.store.diagnosticDatabase.select(
        'SELECT status, id_key, hash FROM diagnostic_events',
      );
      expect(rows, hasLength(1));
      expect(rows.single['status'], 415);
      expect(rows.single['hash'], isNull);
      expect(jsonEncode(rows.single), isNot(contains(rawDeviceId)));
    },
  );

  test('unauthenticated request failures do not create diagnostics', () async {
    final response = await app.call(
      Request('GET', Uri.parse('http://127.0.0.1/v1/blobs/not-a-hash')),
    );
    expect(response.statusCode, 400);
    expect(
      app.store.diagnosticDatabase.select('SELECT * FROM diagnostic_events'),
      isEmpty,
    );
  });

  test(
    'unknown stores do not create diagnostics from valid credentials',
    () async {
      final response = await app.call(
        Request(
          'GET',
          Uri.parse('http://127.0.0.1/v1/blobs/not-a-hash'),
          headers: {
            'authorization': [
              'Bearer',
              encodeSyncCredential('café-horse-battery-other'),
            ].join(' '),
          },
        ),
      );
      expect(response.statusCode, 400);
      expect(
        app.store.diagnosticDatabase.select('SELECT * FROM diagnostic_events'),
        isEmpty,
      );
    },
  );

  test('sweep controller cancels its hourly callback on shutdown', () async {
    final timer = _FakeTimer();
    late void Function() fire;
    var sweeps = 0;
    final expiredIdKey = '9' * 64;
    app.store.create(expiredIdKey);
    app.store.database
        .execute('UPDATE stores SET last_seen = ? WHERE id_key = ?', [
          DateTime.now()
                  .subtract(const Duration(days: 31))
                  .millisecondsSinceEpoch ~/
              1000,
          expiredIdKey,
        ]);
    final controller = AthenaeumSweepController(
      app.store,
      schedule: (interval, callback) {
        expect(interval, const Duration(hours: 1));
        fire = () {
          if (timer.isActive) {
            sweeps++;
            callback(timer);
          }
        };
        return timer;
      },
    );
    controller.start();
    fire();
    await controller.running;
    expect(sweeps, 1);
    expect(app.store.lookup(expiredIdKey), isNull);
    await controller.stop();
    expect(timer.isActive, isFalse);
    fire();
    expect(sweeps, 1);
  });

  test(
    'sweep controller contains callback failures and emits an alert',
    () async {
      final timer = _FakeTimer();
      late void Function() fire;
      var attempts = 0;
      final alerts = <AthenaeumOperationalAlert>[];
      final controller = AthenaeumSweepController(
        app.store,
        sweep: () {
          attempts++;
          if (attempts == 1) throw StateError('injected sweep failure');
        },
        alertSink: alerts.add,
        schedule: (interval, callback) {
          fire = () {
            if (timer.isActive) callback(timer);
          };
          return timer;
        },
      );
      controller.start();
      fire();
      await controller.running;
      fire();
      await controller.running;
      expect(attempts, 2);
      expect(alerts.single.toJson(), {
        'kind': 'sweep_failure',
        'source': 'hourly_sweep',
        'errorType': 'StateError',
      });
      await controller.stop();
    },
  );

  test(
    'stopping the sweep controller stops its sweep at the next slice',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'athenaeum-sweep-stop-',
      );
      final config = AthenaeumConfig(
        dataDirectory: directory.path,
        pepper: List<int>.filled(32, 0x42),
      );
      // Every unit of the sweep spends its whole slice.
      var elapsed = Duration.zero;
      final store = AthenaeumStore(
        config: config,
        elapsed: () => elapsed += const Duration(seconds: 1),
      );
      addTearDown(() async {
        store.close();
        await directory.delete(recursive: true);
      });
      final idKeys = [for (var index = 0; index < 5; index++) '$index' * 64];
      for (final idKey in idKeys) {
        store.create(idKey);
      }
      store.database.execute('UPDATE stores SET last_seen = 0');
      final timer = _FakeTimer();
      late void Function() fire;
      final controller = AthenaeumSweepController(
        store,
        schedule: (interval, callback) {
          fire = () => callback(timer);
          return timer;
        },
      );
      controller.start();
      fire();
      await controller.stop();
      expect(idKeys.where((idKey) => store.lookup(idKey) != null), isNotEmpty);
    },
  );

  test(
    'sweep controller does not start a sweep while one is running',
    () async {
      final timer = _FakeTimer();
      late void Function() fire;
      var started = 0;
      var release = Completer<void>();
      final controller = AthenaeumSweepController(
        app.store,
        sweep: () {
          started++;
          return release.future;
        },
        schedule: (interval, callback) {
          fire = () {
            if (timer.isActive) callback(timer);
          };
          return timer;
        },
      );
      controller.start();
      fire();
      fire();
      expect(started, 1);
      release.complete();
      await controller.running;
      release = Completer<void>();
      fire();
      expect(started, 2);
      final stopped = controller.stop();
      release.complete();
      await stopped;
      expect(controller.running, isNull);
    },
  );
}

extension on HttpClientResponse {
  Future<String> body() async => utf8.decode(await bodyBytes());

  Future<Uint8List> bodyBytes() async => Uint8List.fromList(
    await fold<List<int>>(<int>[], (all, chunk) {
      all.addAll(chunk);
      return all;
    }),
  );
}

Future<HttpClientResponse> _send(
  String method,
  String path, {
  String? syncId,
  String? credential,
  Uint8List? body,
  String? contentType,
  Map<String, String> headers = const {},
}) async {
  final request = await _activeClient.openUrl(method, _uri(path));
  final token = credential ?? encodeSyncCredential(syncId!);
  request.headers.set('authorization', 'Bearer $token');
  if (contentType != null) request.headers.set('content-type', contentType);
  headers.forEach(request.headers.set);
  if (body != null) {
    request.contentLength = body.length;
    request.add(body);
  }
  return request.close();
}

late HttpClient _activeClient;
late HttpServer _activeServer;

class _FakeTimer implements Timer {
  var _cancelled = false;

  @override
  void cancel() => _cancelled = true;

  @override
  bool get isActive => !_cancelled;

  @override
  int get tick => 0;
}

Uri _uri(String path) => Uri.http('127.0.0.1:${_activeServer.port}', path);

Request _requestWithPeer(
  InternetAddress peer, {
  required String forwardedAddress,
}) => Request(
  'GET',
  Uri.parse('http://127.0.0.1/v1/store'),
  headers: {
    'authorization': 'Bearer ******',
    'x-forwarded-for': forwardedAddress,
  },
  context: {'shelf.io.connection_info': _FakeConnectionInfo(peer)},
);

class _FakeConnectionInfo implements HttpConnectionInfo {
  _FakeConnectionInfo(this.remoteAddress);

  @override
  final InternetAddress remoteAddress;

  @override
  int get localPort => 33333;

  @override
  int get remotePort => 40000;

  InternetAddress get localAddress => InternetAddress.loopbackIPv4;
}

class _AuthenticatedApp {
  _AuthenticatedApp(this._app, String credential)
    : _authorization = 'Bearer $credential';

  final AthenaeumApp _app;
  final String _authorization;

  Future<Response> call(Request request) =>
      _app.call(request.change(headers: {'authorization': _authorization}));
}

/// Which step of `PUT /v1/blobs/{hash}` loses the store row underneath it.
///
/// Both raise [StoreEpochMismatch] from a real [AthenaeumStore] method, which
/// is exactly what the store does when `lookup` finds no row
/// (`athenaeum_store.dart` `blobUploadLimit`/`putBlob`). Injecting it is the
/// only deterministic way to sit in the window between the handler's own
/// lookup and the call: the race needs a concurrent `DELETE /v1/store` or a
/// sweep reap landing mid-request.
enum _BlobStoreLossStage {
  quotaPreflight('the quota preflight'),
  write('the write');

  const _BlobStoreLossStage(this.label);

  final String label;
}

class _StoreLosingItsRow extends AthenaeumStore {
  _StoreLosingItsRow(
    this.stage, {
    required super.config,
    required super.database,
    required super.breakGlassDatabase,
    required super.diagnosticDatabase,
  });

  final _BlobStoreLossStage stage;

  @override
  int blobUploadLimit(String idKey, String epoch, String hash) =>
      stage == _BlobStoreLossStage.quotaPreflight
      ? throw const StoreEpochMismatch()
      : super.blobUploadLimit(idKey, epoch, hash);

  @override
  bool putBlob({
    required String idKey,
    required String epoch,
    required String hash,
    required Uint8List body,
  }) => stage == _BlobStoreLossStage.write
      ? throw const StoreEpochMismatch()
      : super.putBlob(idKey: idKey, epoch: epoch, hash: hash, body: body);
}

/// Which step of the manifest `PUT` the store fails at. The wrapper raises
/// [StoreMissing] (a concurrent `DELETE /v1/store` or sweep reap) or
/// [StoreEpochMismatch] (the store recreated under a new epoch) from the real
/// store's method, since only injection can sit in the window after the
/// handler's own lookup (see [_BlobStoreLossStage]).
enum _ManifestStoreLossStage {
  quotaPreflight('the quota preflight'),
  write('the write');

  const _ManifestStoreLossStage(this.label);

  final String label;
}

class _StoreLosingManifestRow extends AthenaeumStore {
  _StoreLosingManifestRow(
    this.stage,
    this.error, {
    required super.config,
    required super.database,
    required super.breakGlassDatabase,
    required super.diagnosticDatabase,
  });

  final _ManifestStoreLossStage stage;
  final Exception error;

  @override
  int manifestUploadPreflight({
    required String idKey,
    required String epoch,
    required String deviceId,
  }) => stage == _ManifestStoreLossStage.quotaPreflight
      ? throw error
      : super.manifestUploadPreflight(
          idKey: idKey,
          epoch: epoch,
          deviceId: deviceId,
        );

  @override
  bool putManifest({
    required String idKey,
    required String epoch,
    required String deviceId,
    required String etag,
    required int writtenAt,
    required Uint8List body,
    required Iterable<String> referencedHashes,
  }) => stage == _ManifestStoreLossStage.write
      ? throw error
      : super.putManifest(
          idKey: idKey,
          epoch: epoch,
          deviceId: deviceId,
          etag: etag,
          writtenAt: writtenAt,
          body: body,
          referencedHashes: referencedHashes,
        );
}

Uint8List _recordBlob({
  int version = 1,
  required String kind,
  required String id,
  required Map<String, Object?> body,
}) => Uint8List.fromList(
  utf8.encode(
    jsonEncode({
      'v': version,
      'kind': kind,
      'id': id,
      'updatedAt': '2026-09-03T00:00:00.000Z',
      'deletedAt': null,
      'existenceAt': '2026-09-03T00:00:00.000Z',
      'body': body,
    }),
  ),
);
