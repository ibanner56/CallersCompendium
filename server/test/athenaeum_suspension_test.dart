import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:callers_compendium_server/callers_compendium_server.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import 'support/test_record.dart';

/// Suspending a sync ID (spec §7.6): every request for it is refused, what its
/// store held is kept, and only the operator can lift it or delete the store.
///
/// Real files throughout, as `--suspension` runs: a second connection to the
/// running server's volume.
void main() {
  late Directory dataDirectory;
  late AthenaeumConfig config;
  late AthenaeumStore server;
  late AthenaeumApp app;
  late DateTime now;
  late String epoch;
  const syncId = 'suspended-horse-battery-staple';
  const otherSyncId = 'untouched-horse-battery-staple';
  final kept = testRecord('kept');
  final keptHash = rawBodyHash(kept);
  final loose = testRecord('loose');
  final looseHash = rawBodyHash(loose);

  String keyOf(String id) => deriveIncomingSyncIdKey(id, config.pepper);

  Future<Response> send(
    String method,
    String path, {
    String id = syncId,
    Object? body,
    String type = 'application/json',
  }) async => app.handler(
    Request(
      method,
      Uri.parse('http://localhost$path'),
      headers: {
        'authorization':
            'Bearer ${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}',
        if (body != null) 'content-type': type,
      },
      body: body,
    ),
  );

  Uint8List manifest(List<String> hashes) => utf8.encode(
    jsonEncode({
      'v': 1,
      'epoch': epoch,
      'deviceId': 'device-one',
      'writtenAt': '2026-12-01T00:00:00Z',
      'records': {
        'tag': {for (final (i, hash) in hashes.indexed) 'tag-$i': hash},
      },
    }),
  );

  Future<({int code, Map<String, Object?>? json, String errors})> run(
    SuspensionAction action, {
    String? input = syncId,
    int? number,
  }) async {
    final outFile = File('${dataDirectory.path}/out.json');
    final errFile = File('${dataDirectory.path}/err.txt');
    final out = outFile.openWrite();
    final err = errFile.openWrite();
    final code = runSuspension(
      config,
      action: action,
      syncIdLine: input,
      number: number,
      output: out,
      errors: err,
    );
    await out.close();
    await err.close();
    final output = outFile.readAsStringSync();
    final errors = errFile.readAsStringSync();
    for (final text in [output, errors]) {
      expect(text, isNot(contains(syncId)));
      expect(text, isNot(contains(keyOf(syncId))));
    }
    return (
      code: code,
      json: output.isEmpty ? null : jsonDecode(output) as Map<String, Object?>,
      errors: errors,
    );
  }

  bool fileExists(String hash) =>
      server.blobFile(keyOf(syncId), epoch, hash).existsSync();

  setUp(() async {
    dataDirectory = Directory.systemTemp.createTempSync('athenaeum-suspend-');
    config = AthenaeumConfig(
      dataDirectory: dataDirectory.path,
      pepper: List<int>.filled(32, 0x42),
    );
    now = DateTime.now().toUtc();
    server = AthenaeumStore(config: config, clock: () => now);
    app = AthenaeumApp(
      config: config,
      store: server,
      clientAddressResolver: (_) => '192.0.2.1',
    );
    expect((await send('POST', '/v1/store')).statusCode, 201);
    epoch = server.lookup(keyOf(syncId))!.epoch;
    for (final (hash, body) in [(keptHash, kept), (looseHash, loose)]) {
      final response = await send(
        'PUT',
        '/v1/blobs/$hash',
        body: body,
        type: 'application/octet-stream',
      );
      expect(response.statusCode, 201);
    }
    final put = await send(
      'PUT',
      '/v1/manifests/device-one',
      body: manifest([keptHash]),
    );
    expect(put.statusCode, 201, reason: await put.readAsString());
  });

  tearDown(() {
    server.close();
    dataDirectory.deleteSync(recursive: true);
  });

  final routes = <(String, String, Object? Function(), String)>[
    ('GET', '/v1/store', () => null, ''),
    ('POST', '/v1/store', () => null, ''),
    ('DELETE', '/v1/store', () => null, ''),
    ('GET', '/v1/manifests/device-one', () => null, ''),
    ('PUT', '/v1/manifests/device-one', () => manifest([]), 'application/json'),
    ('DELETE', '/v1/manifests/device-one', () => null, ''),
    ('GET', '/v1/blobs/$keptHash', () => null, ''),
    ('PUT', '/v1/blobs/$keptHash', () => kept, 'application/octet-stream'),
    (
      'POST',
      '/v1/blobs/missing',
      () => jsonEncode({
        'hashes': [keptHash],
      }),
      'application/json',
    ),
    (
      'POST',
      '/v1/blobs/batch',
      () => jsonEncode({
        'hashes': [keptHash],
      }),
      'application/json',
    ),
    ('PUT', '/v1/blobs/batch', () => <int>[1], syncBlobBatchMediaType),
  ];

  for (final (method, path, body, type) in routes) {
    test('$method ${path.replaceAll(RegExp('[0-9a-f]{64}'), '{hash}')} is '
        'refused as a malformed ID is, and changes nothing', () async {
      expect((await run(SuspensionAction.start)).code, 0);
      final refused = await send(method, path, body: body(), type: type);
      final malformed = await send('GET', '/v1/store', id: 'not-an-id');
      expect(refused.statusCode, 403);
      expect(malformed.statusCode, 403);
      expect(await refused.readAsString(), await malformed.readAsString());

      final state = await run(SuspensionAction.status);
      final store = state.json!['store']! as Map;
      expect(store['epoch'], epoch);
      expect(store['devices'], ['device-one']);
      expect((store['quota'] as Map)['blobs'], 2);
      expect(fileExists(keptHash), isTrue);
    });
  }

  test('another store is unaffected', () async {
    await run(SuspensionAction.start);
    expect((await send('POST', '/v1/store', id: otherSyncId)).statusCode, 201);
    expect((await send('GET', '/v1/store', id: otherSyncId)).statusCode, 200);
  });

  for (final (name, method, path, bytes, type) in [
    (
      'blob upload',
      'PUT',
      '/v1/blobs/${rawBodyHash(testRecord('late'))}',
      () => testRecord('late'),
      'application/octet-stream',
    ),
    (
      'manifest upload',
      'PUT',
      '/v1/manifests/device-two',
      () => utf8.encode(
        utf8
            .decode(manifest([keptHash]))
            .replaceAll('device-one', 'device-two'),
      ),
      'application/json',
    ),
    (
      'batch upload',
      'PUT',
      '/v1/blobs/batch',
      () => Uint8List.fromList([
        ...encodeSyncBlobBatchFrameHead(
          SyncBlobBatchFrameStatus.blob,
          rawBodyHash(testRecord('late')),
          length: testRecord('late').length,
        ),
        ...testRecord('late'),
      ]),
      syncBlobBatchMediaType,
    ),
  ]) {
    test('a $name let in before the suspension stores nothing', () async {
      final body = StreamController<List<int>>();
      final listening = Completer<void>();
      body.onListen = listening.complete;
      final response = send(method, path, body: body.stream, type: type);
      await listening.future;
      await run(SuspensionAction.start);
      body.add(bytes());
      await body.close();

      expect((await response).statusCode, 403);
      final store = (await run(SuspensionAction.status)).json!['store']! as Map;
      expect(store['devices'], ['device-one']);
      expect((store['quota'] as Map)['blobs'], 2);
      final late = rawBodyHash(testRecord('late'));
      expect(fileExists(late), isFalse);
    });
  }

  for (final (path, bytes) in [
    ('/v1/store', ''),
    for (final path in ['/v1/blobs/batch', '/v1/blobs/missing'])
      (
        path,
        jsonEncode({
          'hashes': [keptHash],
        }),
      ),
  ]) {
    test('a POST $path let in before the suspension is refused', () async {
      final body = StreamController<List<int>>();
      final listening = Completer<void>();
      body.onListen = listening.complete;
      final response = send('POST', path, body: body.stream);
      await listening.future;
      await run(SuspensionAction.start);
      body.add(utf8.encode(bytes));
      await body.close();
      expect((await response).statusCode, 403);
    });
  }

  /// Sweeps, suspending through a second connection between the first two
  /// steps at which [when] holds, as the operator's process does.
  Future<void> sweepSuspending(
    bool Function() when,
    String Function() suspendKey,
  ) async {
    var suspended = false;
    await server.sweepInSlices(
      sliceBudget: Duration.zero,
      shouldStop: () {
        if (!suspended && when()) {
          suspended = true;
          final operator = AthenaeumStore.suspensionOperator(config: config);
          try {
            expect(operator.suspend(suspendKey()), isTrue);
          } finally {
            operator.close();
          }
        }
        return false;
      },
    );
    expect(suspended, isTrue);
  }

  test('a sweep that has listed the store spares it once suspended', () async {
    server
      ..create(keyOf(otherSyncId))
      ..database.execute('UPDATE stores SET last_seen = 0');
    List<String> left() => [
      for (final id in [syncId, otherSyncId])
        if (server.lookup(keyOf(id)) != null) keyOf(id),
    ];
    late String survivor;
    await sweepSuspending(() => left().length == 1, () => survivor = left()[0]);
    expect(left(), [survivor]);
  });

  test(
    'a sweep that has listed a queued blob spares it once suspended',
    () async {
      final hash = '7' * 64;
      final file = server.blobFile(keyOf(syncId), epoch, hash)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('queued');
      for (final (id, queuedAt) in [(otherSyncId, 0), (syncId, 1)]) {
        server.database.execute(
          'INSERT INTO blob_deletion_jobs (id_key, epoch, hash, queued_at) '
          'VALUES (?, ?, ?, ?)',
          [keyOf(id), epoch, hash, queuedAt],
        );
      }
      await sweepSuspending(
        () =>
            server.database.select('SELECT 1 FROM blob_deletion_jobs').length ==
            1,
        () => keyOf(syncId),
      );
      expect(file.existsSync(), isTrue);
    },
  );

  test('a sweep that has listed a queued directory spares it once '
      'suspended', () async {
    final oldEpoch = 'b' * 32;
    final file = server.blobFile(keyOf(syncId), oldEpoch, '7' * 64)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('queued');
    for (final (id, queuedAt) in [(otherSyncId, 0), (syncId, 1)]) {
      server.database.execute(
        'INSERT INTO deletion_jobs (id_key, epoch, queued_at) VALUES (?, ?, ?)',
        [keyOf(id), oldEpoch, queuedAt],
      );
    }
    await sweepSuspending(
      () => server.database.select('SELECT 1 FROM deletion_jobs').length == 1,
      () => keyOf(syncId),
    );
    expect(file.existsSync(), isTrue);
  });

  test('a store recreated after an operator deletion is still charged for the '
      'files not yet removed', () async {
    expect(server.metadata(server.lookup(keyOf(syncId))!).blobs, 2);
    await run(SuspensionAction.start);
    await run(SuspensionAction.deleteStore);
    await run(SuspensionAction.lift);
    expect(server.metadata(server.create(keyOf(syncId))).blobs, 2);
  });

  test('the command waits for a write longer than a request would', () async {
    final ready = ReceivePort();
    addTearDown(ready.close);
    await Isolate.spawn(_holdLock, (
      ready.sendPort,
      '${dataDirectory.path}/athenaeum.sqlite',
      const Duration(milliseconds: athenaeumSqliteBusyTimeoutMs * 3),
    ));
    await ready.first;
    expect((await run(SuspensionAction.start)).code, 0);
  });

  test(
    'a suspension can be ended by its number, without the sync ID',
    () async {
      Future<int> start(String id) async =>
          (await run(SuspensionAction.start, input: id)).json!['number']!
              as int;
      final number = await start(syncId);
      final other = await start(otherSyncId);
      expect(other, isNot(number));

      final deleted = await run(
        SuspensionAction.deleteStore,
        input: null,
        number: number,
      );
      expect(deleted.json!['changed'], isTrue);
      expect(deleted.json!['number'], number);
      expect(server.lookup(keyOf(syncId)), isNull);
      final lifted = await run(
        SuspensionAction.lift,
        input: null,
        number: number,
      );
      expect(lifted.json!['changed'], isTrue);
      expect((await send('POST', '/v1/store')).statusCode, 201);
      expect((await send('GET', '/v1/store', id: otherSyncId)).statusCode, 403);

      // A number is never given out again, so a stale one names nothing, even
      // when it was the highest.
      await run(SuspensionAction.lift, input: null, number: other);
      expect(await start(syncId), greaterThan(other));
      final stale = await run(
        SuspensionAction.deleteStore,
        input: null,
        number: other,
      );
      expect(stale.code, 1);
      expect(stale.errors, contains('not suspended'));
      expect(server.lookup(keyOf(syncId)), isNotNull);
    },
  );

  test('a number is refused where it means nothing', () async {
    for (final action in [SuspensionAction.start, SuspensionAction.list]) {
      expect((await run(action, number: 1)).code, 2);
    }
    expect((await send('GET', '/v1/store')).statusCode, 200);
  });

  test('list works on a database from before suspensions', () async {
    server.database.execute('DROP TABLE suspended_stores');
    final result = await run(SuspensionAction.list, input: null);
    expect(result.code, 0);
    expect(result.json!['suspensions'], isEmpty);
  });

  test('list counts suspensions without a sync ID', () async {
    Future<Object?> list() async {
      final result = await run(SuspensionAction.list, input: null);
      expect(result.code, 0);
      return [
        for (final entry in result.json!['suspensions']! as List)
          (entry as Map)['hasStore'],
      ];
    }

    expect(await list(), isEmpty);
    await run(SuspensionAction.start);
    await run(SuspensionAction.start, input: otherSyncId);
    expect(await list(), unorderedEquals([true, false]));
  });

  test('nothing in a suspended store expires or is collected', () async {
    // Queued before the suspension: a file the store no longer refers to.
    server.database.execute(
      'INSERT INTO blob_deletion_jobs (id_key, epoch, hash, queued_at) '
      'VALUES (?, ?, ?, 0)',
      [keyOf(syncId), epoch, '7' * 64],
    );
    final queued = server.blobFile(keyOf(syncId), epoch, '7' * 64)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('unreferenced');
    await run(SuspensionAction.start);

    now = now.add(const Duration(days: 400));
    server.sweep();
    server.retryPendingDeletions();
    server.retryPendingBlobDeletions();

    expect(server.lookup(keyOf(syncId)), isNotNull);
    expect(fileExists(keptHash), isTrue);
    expect(fileExists(looseHash), isTrue, reason: 'no manifest names it');
    expect(server.blobRef(keyOf(syncId), epoch, looseHash), isNotNull);
    expect(queued.existsSync(), isTrue);

    // A restart reconciles and retries too.
    server.close();
    server = AthenaeumStore(config: config, clock: () => now);
    expect(fileExists(looseHash), isTrue);
    expect(queued.existsSync(), isTrue);

    // The same sweep does all of it once lifted, but the store itself gets its
    // 30 days again.
    expect((await run(SuspensionAction.lift)).json!['changed'], isTrue);
    now = DateTime.now().toUtc().add(const Duration(days: 2));
    server.sweep();
    expect(server.lookup(keyOf(syncId)), isNotNull);
    expect(fileExists(keptHash), isTrue);
    expect(fileExists(looseHash), isFalse);
    expect(queued.existsSync(), isFalse);
  });

  test('a suspended store\'s queued deletions hold up no other store\'s', () {
    const other = 'other-epoch';
    server.create(keyOf(otherSyncId));
    for (final (id, queuedAt) in [(syncId, 0), (otherSyncId, 1)]) {
      server.database.execute(
        'INSERT INTO blob_deletion_jobs (id_key, epoch, hash, queued_at) '
        'VALUES (?, ?, ?, ?)',
        [keyOf(id), other, '7' * 64, queuedAt],
      );
    }
    List<Object?> queued(String table) => [
      for (final row in server.database.select('SELECT id_key FROM $table'))
        row['id_key'],
    ];
    server.suspend(keyOf(syncId));
    server.retryPendingBlobDeletions(maxJobs: 1);
    expect(queued('blob_deletion_jobs'), [keyOf(syncId)]);

    for (final (id, queuedAt) in [(syncId, 0), (otherSyncId, 1)]) {
      server.database.execute(
        'INSERT INTO deletion_jobs (id_key, epoch, queued_at) VALUES (?, ?, ?)',
        [keyOf(id), other, queuedAt],
      );
    }
    server.retryPendingDeletions(maxJobs: 1);
    expect(queued('deletion_jobs'), [keyOf(syncId)]);
  });

  test('the store itself refuses every write to a suspended ID', () {
    // The operator's process can suspend an ID between any request's
    // authentication and its write.
    server.suspend(keyOf(syncId));
    for (final write in <void Function()>[
      () => server.create(keyOf(syncId)),
      () => server.deleteStore(keyOf(syncId)),
      () => server.deleteManifest(keyOf(syncId), epoch, 'device-one'),
    ]) {
      expect(write, throwsA(isA<StoreSuspended>()));
    }
    expect(server.manifest(keyOf(syncId), epoch, 'device-one'), isNotNull);
    // No refused write left its transaction open.
    server.create(keyOf(otherSyncId));
  });

  test(
    'a store long suspended is not reaped as soon as it is lifted',
    () async {
      server.database.execute('UPDATE stores SET last_seen = 0');
      await run(SuspensionAction.start);
      await run(SuspensionAction.lift);
      server.sweep();
      expect(server.lookup(keyOf(syncId)), isNotNull);
      expect((await send('GET', '/v1/store')).statusCode, 200);
    },
  );

  test('deleting the store keeps the ID refused until it is lifted', () async {
    await run(SuspensionAction.start);
    final deleted = await run(SuspensionAction.deleteStore);
    expect(deleted.code, 0);
    expect(deleted.json!['changed'], isTrue);
    expect(deleted.json!['store'], isNull);
    expect(deleted.json!['suspendedSince'], isNotNull);

    // The running server removes the files, although the ID is suspended.
    server.sweep();
    expect(fileExists(keptHash), isFalse);
    expect((await send('POST', '/v1/store')).statusCode, 403);
    now = now.add(const Duration(days: 400));
    server.sweep();
    expect((await send('POST', '/v1/store')).statusCode, 403);

    // A second delete finds nothing, and says so.
    expect((await run(SuspensionAction.deleteStore)).json!['changed'], isFalse);

    await run(SuspensionAction.lift);
    expect((await send('POST', '/v1/store')).statusCode, 201);
  });

  test('a store that is not suspended is never deleted', () async {
    final result = await run(SuspensionAction.deleteStore);
    expect(result.code, 1);
    expect(result.json, isNull);
    expect(result.errors, contains('not suspended'));
    expect((await send('GET', '/v1/store')).statusCode, 200);
  });

  test('status changes nothing, and repeating a command says so', () async {
    var state = await run(SuspensionAction.status);
    expect(state.json!['suspendedSince'], isNull);
    expect(state.json!['store'], isNotNull);
    expect((await send('GET', '/v1/store')).statusCode, 200);

    final first = await run(SuspensionAction.start);
    expect(first.json!['changed'], isTrue);
    final again = await run(SuspensionAction.start);
    expect(again.json!['changed'], isFalse);
    expect(again.json!['suspendedSince'], first.json!['suspendedSince']);
    await run(SuspensionAction.lift);
    state = await run(SuspensionAction.lift);
    expect(state.code, 0);
    expect(state.json!['changed'], isFalse);
  });

  test('an ID with no store can be refused in advance', () async {
    final result = await run(SuspensionAction.start, input: otherSyncId);
    expect(result.json!['changed'], isTrue);
    expect(result.json!['store'], isNull);
    expect((await send('POST', '/v1/store', id: otherSyncId)).statusCode, 403);
  });

  test('the content stays readable through break-glass', () async {
    await run(SuspensionAction.start);
    final outFile = File('${dataDirectory.path}/blob.bin');
    final out = outFile.openWrite();
    final code = runBreakGlass(
      config,
      read: BreakGlassRead.blob(hash: keptHash),
      syncIdLine: syncId,
      output: out,
      errors: stderr,
    );
    await out.close();
    expect(code, 0);
    expect(outFile.readAsBytesSync(), kept);
  });

  test(
    'bad input and a missing database are refused, creating nothing',
    () async {
      expect((await run(SuspensionAction.start, input: null)).code, 2);
      expect((await run(SuspensionAction.start, input: ' ')).code, 2);
      expect((await run(SuspensionAction.start, input: 'one-two')).code, 1);
      final empty = Directory('${dataDirectory.path}/empty')..createSync();
      final out = File('${dataDirectory.path}/x').openWrite();
      final code = runSuspension(
        AthenaeumConfig(dataDirectory: empty.path, pepper: config.pepper),
        action: SuspensionAction.start,
        syncIdLine: syncId,
        output: out,
        errors: out,
      );
      await out.close();
      expect(code, 1);
      expect(empty.listSync(), isEmpty);
    },
  );
}

void _holdLock((SendPort, String, Duration) args) {
  final (port, path, hold) = args;
  final database = sqlite3.open(path)..execute('BEGIN IMMEDIATE');
  port.send('locked');
  sleep(hold);
  database
    ..execute('ROLLBACK')
    ..close();
}
