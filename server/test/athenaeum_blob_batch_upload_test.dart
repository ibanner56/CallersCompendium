import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:callers_compendium_server/callers_compendium_server.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// `PUT /v1/blobs/batch` (sync spec §5.2, §5.3, §5.4).
void main() {
  const syncId = 'café-horse-battery-staple';
  late Directory dataDirectory;
  late AthenaeumApp app;
  late String idKey;
  late String epoch;

  AthenaeumApp appWith({
    AthenaeumQuotaLimits quota = const AthenaeumQuotaLimits(),
  }) {
    final config = AthenaeumConfig(
      dataDirectory: dataDirectory.path,
      pepper: List<int>.filled(32, 0x42),
    );
    final store = AthenaeumStore(
      config: config,
      database: sqlite3.openInMemory(),
      breakGlassDatabase: sqlite3.openInMemory(),
      diagnosticDatabase: sqlite3.openInMemory(),
      quotaLimits: quota,
    );
    return AthenaeumApp(
      config: config,
      store: store,
      clientAddressResolver: (request) =>
          request.headers['x-test-ip'] ?? 'test',
      diagnosticLogger: (_) {},
      alertSink: (_) {},
    );
  }

  void open({AthenaeumQuotaLimits quota = const AthenaeumQuotaLimits()}) {
    app = appWith(quota: quota);
    idKey = deriveIncomingSyncIdKey(syncId, app.config.pepper);
    epoch = app.store.create(idKey).epoch;
  }

  setUp(() async {
    dataDirectory = await Directory.systemTemp.createTemp(
      'athenaeum-blob-batch-upload-',
    );
    open();
  });

  tearDown(() async {
    app.store.close();
    await dataDirectory.delete(recursive: true);
  });

  List<int> frame(String hash, List<int> body) => [
    ...encodeSyncBlobBatchFrameHead(
      SyncBlobBatchFrameStatus.blob,
      hash,
      length: body.length,
    ),
    ...body,
  ];

  List<int> frames(List<List<int>> blobs) => [
    for (final blob in blobs) ...frame(sha256Hex(blob), blob),
  ];

  Future<Response> upload(
    List<int> body, {
    String id = syncId,
    Map<String, String> headers = const {},
  }) => app.call(
    Request(
      'PUT',
      Uri.parse('http://127.0.0.1/v1/blobs/batch'),
      headers: {
        'authorization': 'Bearer ${encodeSyncCredential(id)}',
        'content-type': syncBlobBatchMediaType,
        ...headers,
      },
      body: body,
    ),
  );

  Future<List<int>> statuses(Response response) async {
    expect(response.statusCode, 200);
    final decoded =
        jsonDecode(await response.readAsString()) as Map<String, Object?>;
    return [
      for (final result in decoded['results']! as List)
        (result as Map)['status']! as int,
    ];
  }

  test('each blob gets the status a single PUT would give it, in request '
      'order', () async {
    final fresh = utf8.encode('{"fresh":true}');
    final held = utf8.encode('{"held":true}');
    app.store.putBlob(
      idKey: idKey,
      epoch: epoch,
      hash: sha256Hex(held),
      body: Uint8List.fromList(held),
    );
    // A recognisable record envelope with a key the allow-list refuses.
    final refused = utf8.encode(
      jsonEncode({
        'v': 1,
        'kind': 'tag',
        'id': 't',
        'updatedAt': '2026-10-12T00:00:00Z',
        'deletedAt': null,
        'existenceAt': '2026-10-12T00:00:00Z',
        'body': {'id': 't', 'name': 'T'},
        'extra': true,
      }),
    );
    final mislabelled = utf8.encode('{"mislabelled":true}');
    final body = [
      ...frames([fresh, held, refused]),
      ...frame(sha256Hex(utf8.encode('something else')), mislabelled),
    ];

    final response = await upload(body);

    expect(await statuses(response), [201, 200, 422, 400]);
    expect(app.store.blobRef(idKey, epoch, sha256Hex(fresh)), isNotNull);
    expect(
      app.store.blobFile(idKey, epoch, sha256Hex(fresh)).readAsBytesSync(),
      fresh,
    );
    expect(app.store.blobRef(idKey, epoch, sha256Hex(refused)), isNull);
  });

  test('past the quota every later new blob is 507, and the ones before it '
      'are stored', () async {
    app.store.close();
    await dataDirectory.delete(recursive: true);
    dataDirectory = await Directory.systemTemp.createTemp(
      'athenaeum-blob-batch-upload-',
    );
    open(quota: const AthenaeumQuotaLimits(maxBlobs: 2));
    final blobs = [for (var i = 0; i < 4; i++) utf8.encode('{"n":$i}')];

    final response = await upload(frames(blobs));

    expect(await statuses(response), [201, 201, 507, 507]);
    expect(app.store.blobRef(idKey, epoch, sha256Hex(blobs[1])), isNotNull);
    expect(app.store.blobRef(idKey, epoch, sha256Hex(blobs[2])), isNull);
    expect(
      app.store.lookup(idKey)!.bytesUsed,
      blobs[0].length + blobs[1].length,
    );
  });

  test('a held blob whose file was lost is written back, unless its size does '
      'not match the record', () async {
    final lost = utf8.encode('{"lost":true}');
    final hash = sha256Hex(lost);
    app.store.putBlob(
      idKey: idKey,
      epoch: epoch,
      hash: hash,
      body: Uint8List.fromList(lost),
    );
    final file = app.store.blobFile(idKey, epoch, hash);
    file.deleteSync();

    expect(await statuses(await upload(frame(hash, lost))), [200]);
    expect(file.readAsBytesSync(), lost);

    file.deleteSync();
    app.store.database.execute(
      'UPDATE blob_refs SET size = size + 1 WHERE hash = ?',
      [hash],
    );
    expect(await statuses(await upload(frame(hash, lost))), [400]);
    expect(file.existsSync(), isFalse);
  });

  group('refuses the whole request', () {
    test('past the frame cap, or with a blob over the size cap', () async {
      final many = [
        for (var i = 0; i <= syncBlobBatchMaxUploadBlobs; i++)
          utf8.encode('$i'),
      ];
      expect((await upload(frames(many))).statusCode, 413);
      final huge = List<int>.filled(maxBlobBytes + 1, 0x61);
      expect((await upload(frames([huge]))).statusCode, 413);
    });

    test('when it is malformed', () async {
      final blob = utf8.encode('{"a":1}');
      for (final body in [
        frames([blob, blob]),
        frame(sha256Hex(blob), blob).sublist(0, 40),
        [
          ...encodeSyncBlobBatchFrameHead(
            SyncBlobBatchFrameStatus.missing,
            sha256Hex(blob),
          ),
        ],
      ]) {
        expect((await upload(body)).statusCode, 400);
      }
      expect(app.store.blobRef(idKey, epoch, sha256Hex(blob)), isNull);
    });

    test('with the wrong media type', () async {
      final response = await upload(
        frames([utf8.encode('{}')]),
        headers: {'content-type': 'application/json'},
      );
      expect(response.statusCode, 415);
    });

    test('for a store that does not resolve, counted as a failed resolution '
        '(§5.4)', () async {
      for (
        var attempt = 0;
        attempt < maxFailedResolutionsPerIpBurst;
        attempt++
      ) {
        final response = await upload(
          frames([utf8.encode('{}')]),
          id: 'unknown-$attempt-café-staple',
        );
        expect(response.statusCode, 404);
      }
      final refused = await upload(
        frames([utf8.encode('{}')]),
        id: 'unknown-final-café-staple',
      );
      expect(refused.statusCode, 429);
    });
  });

  test('accepts a gzip body compressed past 10×', () async {
    final blobs = [
      for (var i = 0; i < 20; i++)
        utf8.encode(jsonEncode({'n': i, 'padding': 'a' * 2000})),
    ];
    final plain = frames(blobs);
    final compressed = gzip.encode(plain);
    expect(plain.length / compressed.length, greaterThan(10));

    final response = await upload(
      compressed,
      headers: {'content-encoding': 'gzip'},
    );

    expect(await statuses(response), List.filled(20, 201));
  });

  // `dart:io`'s gzip decoder, before Dart 3.15, mishandles a run of empty gzip
  // members (dart-lang/sdk#64218). The run fits under the route's
  // encoded-bytes cap.
  test('refuses a gzip body that is more than one member', () async {
    final emptyMember = [
      0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff, 3, 0, //
      0, 0, 0, 0, 0, 0, 0, 0,
    ];
    final run = [
      for (var i = 0; i < (1500 << 10) ~/ emptyMember.length; i++)
        ...emptyMember,
    ];
    final blob = utf8.encode('{"n":1}');

    final afterMember = await upload(
      [
        ...gzip.encode(frames([blob])),
        ...run,
      ],
      headers: {'content-encoding': 'gzip'},
    );
    expect(afterMember.statusCode, 400);
    expect(
      await afterMember.readAsString(),
      contains('malformed compressed body'),
    );

    // Every trailer in the run matches the first member, which holds
    // nothing, so the body reads as an empty batch, which stores nothing.
    final alone = await upload(run, headers: {'content-encoding': 'gzip'});
    expect(await statuses(alone), isEmpty);
  });

  test(
    'refuses a gzip body cut short, and reads an empty one as empty',
    () async {
      final whole = gzip.encode(frames([utf8.encode('{"n":1}')]));
      final cut = await upload(
        whole.sublist(0, whole.length - 4),
        headers: {'content-encoding': 'gzip'},
      );
      expect(cut.statusCode, 400);
      expect(await cut.readAsString(), contains('malformed compressed body'));

      final empty = await upload(
        const [],
        headers: {'content-encoding': 'gzip'},
      );
      expect(await statuses(empty), isEmpty);
    },
  );

  group('costing (spec §5.4)', () {
    var now = DateTime.utc(2026, 10, 12);
    late AthenaeumApp limited;
    final full = [
      for (var i = 0; i < syncBlobBatchMaxUploadBlobs; i++)
        utf8.encode('{"n":$i}'),
    ];

    void limit(AthenaeumBudgetLimits limits) {
      limited = AthenaeumApp(
        config: app.config,
        store: app.store,
        clientAddressResolver: (request) =>
            request.headers['x-test-ip'] ?? 'test',
        clock: () => now,
        budgetLimits: limits,
      );
    }

    Future<Response> send(
      List<List<int>> blobs, {
      String ip = 'test',
      String id = syncId,
    }) async {
      final response = await limited.call(
        Request(
          'PUT',
          Uri.parse('http://127.0.0.1/v1/blobs/batch'),
          headers: {
            'authorization': 'Bearer ${encodeSyncCredential(id)}',
            'content-type': syncBlobBatchMediaType,
            'x-test-ip': ip,
          },
          body: frames(blobs),
        ),
      );
      await response.read().drain<void>();
      return response;
    }

    setUp(() => now = DateTime.utc(2026, 10, 12));

    test('a full batch costs 6 tokens of the per-IP bucket, and one that '
        'overdraws it is refused whole, storing nothing, with the wait it '
        'needs', () async {
      limit(
        const AthenaeumBudgetLimits(
          perIpRequestsPerSecond: 1,
          perIpRequestBurst: 15,
        ),
      );
      // 15 → 9 → 3: each batch takes its request token and 5 more.
      // Blobs already held cost the same as new ones.
      expect((await send(full)).statusCode, 200);
      expect((await send(full)).statusCode, 200);
      final fresh = [
        for (var i = 0; i < syncBlobBatchMaxUploadBlobs; i++)
          utf8.encode('{"fresh":$i}'),
      ];
      // The request token leaves 2; the batch needs 5 more.
      final refused = await send(fresh);
      expect(refused.statusCode, 429);
      expect(app.store.blobRef(idKey, epoch, sha256Hex(fresh[0])), isNull);
      // 2 left, and the same batch again needs 6: 4 seconds at 1 a second.
      expect(refused.headers['retry-after'], '4');
      now = now.add(const Duration(seconds: 3));
      expect((await send(fresh)).statusCode, 429);
      now = now.add(const Duration(seconds: 4));
      expect((await send(fresh)).statusCode, 200);
      expect(app.store.blobRef(idKey, epoch, sha256Hex(fresh[0])), isNotNull);
    });

    test('the per-store bucket is charged too', () async {
      limit(
        const AthenaeumBudgetLimits(
          perStoreRequestsPerSecond: 1,
          perStoreRequestBurst: 15,
        ),
      );
      expect((await send(full, ip: 'a')).statusCode, 200);
      expect((await send(full, ip: 'b')).statusCode, 200);
      final refused = await send(full, ip: 'c');
      expect(refused.statusCode, 429);
      expect(refused.headers['retry-after'], '4');
    });

    test('the cost rises one token per 10 blobs', () async {
      limit(
        const AthenaeumBudgetLimits(
          perIpRequestsPerSecond: 1 / 60,
          perIpRequestBurst: 6,
        ),
      );
      // 10 blobs cost 2 and 11 cost 3: 6 → 4 → 1, then 10 more is refused.
      expect((await send(full.sublist(0, 10))).statusCode, 200);
      expect((await send(full.sublist(0, 11))).statusCode, 200);
      expect((await send(full.sublist(0, 10))).statusCode, 429);
    });

    test('a store that does not resolve pays only its request token', () async {
      limit(
        const AthenaeumBudgetLimits(
          perIpRequestsPerSecond: 1 / 60,
          perIpRequestBurst: 7,
        ),
      );
      final guessed = await send(full, id: 'unknown-horse-battery-staple');
      expect(guessed.statusCode, 404);
      // 6 left: exactly one full batch.
      expect((await send(full)).statusCode, 200);
      expect((await send(full)).statusCode, 429);
    });
  });

  test('a GET on the batch route lists both methods it serves', () async {
    final response = await app.call(
      Request(
        'GET',
        Uri.parse('http://127.0.0.1/v1/blobs/batch'),
        headers: {'authorization': 'Bearer ${encodeSyncCredential(syncId)}'},
      ),
    );
    expect(response.statusCode, 405);
    expect(response.headers['allow'], 'POST, PUT');
  });
}
