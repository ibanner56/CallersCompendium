import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:compendium_app/src/sync/sync_http_client.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

Future<HttpServer> _startServer(
  FutureOr<void> Function(HttpRequest request) handler,
) async {
  final server = await HttpServer.bind('127.0.0.1', 0);
  server.listen(handler);
  return server;
}

/// A raw HTTP/1.1 server, for checking that the client cuts a connection.
///
/// The first request on each connection is answered, as soon as its headers
/// arrive, with the bytes `respond` gives for its request line: a status
/// line, headers and as much body as the test wants sent, or nothing at all
/// for a request left unanswered. Nothing after it
/// is: each test here leaves the connection mid-response, where a client
/// cannot send another. A response that declares more body than it sends
/// leaves the connection waiting for the rest, so only a client that gives up
/// on it ends it, unless `hangUp` is set: then the server closes its side once
/// the response is sent, as a dropped connection would end it.
///
/// A raw socket, not an [HttpServer]: an [HttpResponse]'s writes report
/// nothing after the client has gone, so a handler cannot see the cut from
/// them. Here the client's end shows as the end of what the server reads, and
/// [ended] completes then, however fast either side is.
final class _CutServer {
  _CutServer._(this._server);

  static Future<_CutServer> start(
    List<int> Function(String requestLine) respond, {
    bool hangUp = false,
  }) async {
    final server = _CutServer._(await ServerSocket.bind('127.0.0.1', 0));
    server._server.listen((socket) => server._serve(socket, respond, hangUp));
    return server;
  }

  final ServerSocket _server;
  final _sockets = <Socket>[];
  final _ended = <int, Completer<void>>{};

  int get port => _server.port;

  /// How many requests have arrived.
  int requests = 0;

  /// Completes when the client's side of the connection that carried request
  /// number [request], counting from 1, has ended.
  Future<void> ended(int request) =>
      _ended.putIfAbsent(request, Completer<void>.new).future;

  void _serve(Socket socket, List<int> Function(String) respond, bool hangUp) {
    _sockets.add(socket);
    final received = <int>[];
    var request = 0;
    void end() {
      if (request > 0) {
        final ended = _ended.putIfAbsent(request, Completer<void>.new);
        if (!ended.isCompleted) ended.complete();
      }
      socket.destroy();
    }

    socket.listen(
      (data) {
        if (request > 0) return;
        received.addAll(data);
        final head = latin1.decode(received);
        if (!head.contains('\r\n\r\n')) return;
        request = ++requests;
        socket.add(respond(head.substring(0, head.indexOf('\r\n'))));
        // The client may be gone before this lands; that is what is tested.
        // Closing sends what was added first, then ends this side only, so
        // the client reads all of it before it sees the end.
        (hangUp ? socket.close() : socket.flush()).ignore();
      },
      onDone: end,
      onError: (Object _) => end(),
      cancelOnError: true,
    );
  }

  Future<void> close() async {
    for (final socket in _sockets) {
      socket.destroy();
    }
    await _server.close();
  }
}

/// A status line and headers ([head]), then [body].
List<int> _response(String head, List<int> body) =>
    (BytesBuilder(copy: false)
          ..add(latin1.encode(head))
          ..add(body))
        .takeBytes();

/// Expects [call] to fail with [error], then the client to end the connection
/// that carried request number [request] on [server] rather than keep it.
///
/// The deadline matters only on failure. It is short enough that a client
/// that throws [error] as late as a 10-second request deadline and then keeps
/// the connection fails here, not at the runner's 30-second limit.
Future<void> _expectCut(
  Future<Object?> call,
  Matcher error,
  _CutServer server, {
  int request = 1,
}) async {
  await expectLater(call, throwsA(error));
  await server
      .ended(request)
      .timeout(
        const Duration(seconds: 15),
        onTimeout: () => fail(
          'the client did not end the connection that carried request '
          '$request (${server.requests} arrived)',
        ),
      );
}

/// A gzip member of no bytes, its one deflate block stored and empty. A run of
/// them is a body that dart:io's gzip decoder mishandles before Dart 3.15 (see
/// `strictGzipDecoder`).
const _emptyGzipMember = [
  ...[0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff], // header
  ...[1, 0, 0, 0xff, 0xff], // the last deflate block, stored and empty
  ...[0, 0, 0, 0, 0, 0, 0, 0], // the CRC-32 and the length of no bytes
];

/// A run of [_emptyGzipMember]s at least [bytes] long.
List<int> _emptyGzipMembers(int bytes) => [
  for (var i = 0; i * _emptyGzipMember.length < bytes; i++) ..._emptyGzipMember,
];

/// The client's answer to a response over its size limit.
final _overLimit = isA<SyncEndpointException>().having(
  (e) => e.message,
  'message',
  'sync response exceeds size limit',
);

void main() {
  group('SyncHttpClient transport', () {
    test('issues non-ASCII credentials with the Bearer scheme', () async {
      final requestSeen = Completer<HttpHeaders>();
      final server = await _startServer((request) async {
        if (!requestSeen.isCompleted) requestSeen.complete(request.headers);
        request.response.statusCode = HttpStatus.ok;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'CAF\u0045\u0301-horse-battery-staple',
      );
      addTearDown(client.close);

      final result = await client.getStore(previouslyUsed: false);
      expect(result.response.kind, SyncResponseKind.success);
      expect(
        (await requestSeen.future).value('authorization'),
        'Bearer ${encodeSyncCredential('café-horse-battery-staple')}',
      );
    });

    test(
      'refuses a foreign redirect before issuing a second request',
      () async {
        var requests = 0;
        final server = await _startServer((request) async {
          requests++;
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set('location', 'https://foreign.example/v1/store');
          await request.response.close();
        });
        addTearDown(() => server.close(force: true));

        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
        );
        addTearDown(client.close);

        final result = await client.getStore(previouslyUsed: false);

        expect(result.response.kind, SyncResponseKind.redirectRefused);
        expect(requests, 1);
      },
    );

    test('refuses malformed redirect locations as typed outcomes', () async {
      final server = await _startServer((request) async {
        request.response
          ..statusCode = HttpStatus.found
          ..headers.set('location', '%not-a-uri');
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      final result = await client.getStore(previouslyUsed: false);

      expect(result.response.kind, SyncResponseKind.redirectRefused);
    });

    test(
      'refuses an untrusted certificate before sending authorization',
      () async {
        final context = SecurityContext()
          ..useCertificateChain('test/sync/fixtures/untrusted_sync_cert.pem')
          ..usePrivateKey('test/sync/fixtures/untrusted_sync_key.pem');
        // A raw secure socket, not HttpServer.bindSecure: that one drops a
        // failed handshake silently, where this reports it, so the test can
        // wait for the server to be done with the connection.
        final server = await SecureServerSocket.bind('localhost', 0, context);
        addTearDown(server.close);
        var connections = 0;
        final handshakeFailed = Completer<void>();
        final otherErrors = <Object>[];
        server.listen(
          (socket) {
            connections++;
            socket.destroy();
          },
          onError: (Object error) {
            if (error is! HandshakeException) {
              otherErrors.add(error);
            } else if (!handshakeFailed.isCompleted) {
              handshakeFailed.complete();
            }
          },
        );

        final client = SyncHttpClient(
          endpoint: Uri.parse('https://localhost:${server.port}/'),
          syncId: 'one-two-three-four',
        );
        addTearDown(client.close);

        await expectLater(
          client.request('GET', 'store'),
          throwsA(isA<HandshakeException>()),
        );
        await handshakeFailed.future.timeout(
          const Duration(seconds: 20),
          onTimeout: () => fail(
            'the server saw no failed handshake; other errors: $otherErrors',
          ),
        );
        expect(
          connections,
          0,
          reason: 'no connection, so no Authorization header, got through',
        );
      },
    );

    test('requires exact local HTTP endpoint exemptions', () {
      for (final uri in [
        Uri.parse('http://localhost.example.com/'),
        Uri.parse('http://[::1]/'),
        Uri.parse('http://127.0.0.2/'),
        Uri.parse('http://2130706433/'),
        Uri.parse('http://0x7f000001/'),
      ]) {
        expect(
          () => validateSyncEndpoint(uri),
          throwsA(isA<SyncEndpointException>()),
          reason: uri.toString(),
        );
      }
      expect(
        validateSyncEndpoint(Uri.parse('https://sync.example/')).host,
        'sync.example',
      );
      expect(
        validateSyncEndpoint(Uri.parse('http://LOCALHOST:8080/')).host,
        'localhost',
      );
    });

    test('does not allow transport limits above protocol maxima', () {
      final endpoint = Uri.parse('http://localhost/');
      expect(
        () => SyncHttpClient(
          endpoint: endpoint,
          syncId: 'one-two-three-four',
          maxRedirects: syncMaxRedirects + 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SyncHttpClient(
          endpoint: endpoint,
          syncId: 'one-two-three-four',
          maxResponseBytes: syncMaxResponseBytes + 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SyncHttpClient(
          endpoint: endpoint,
          syncId: 'one-two-three-four',
          requestTimeout: syncRequestTimeout + const Duration(seconds: 1),
        ),
        throwsArgumentError,
      );
    });

    test(
      'cancels stalled header and body waits at the request deadline',
      () async {
        // The first request gets no answer at all; the second gets its
        // headers and one byte of a two-byte body.
        var answered = 0;
        final server = await _CutServer.start(
          (_) => ++answered == 1
              ? const <int>[]
              : _response(
                  'HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\n',
                  const [0x61],
                ),
        );
        addTearDown(server.close);

        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
          // Real time, since the deadline is what is tested. Long enough that
          // a slow connect is unlikely to spend it before the stall starts:
          // the test would then fail, or pass without reaching the body wait.
          requestTimeout: const Duration(milliseconds: 500),
        );
        addTearDown(client.close);

        final timedOut = isA<SyncTransportException>().having(
          (e) => e.message,
          'message',
          'sync request timed out',
        );
        await _expectCut(
          client.getStore(previouslyUsed: false),
          timedOut,
          server,
        );
        await _expectCut(
          client.getStore(previouslyUsed: false),
          timedOut,
          server,
          request: 2,
        );
        expect(server.requests, 2);
      },
    );

    test('enforces the absolute decoded response-size cap', () async {
      // Twice the 100-byte cap arrives; a megabyte more is declared and never
      // sent, so only a client that gives up ends the connection.
      final server = await _CutServer.start(
        (_) => _response(
          'HTTP/1.1 200 OK\r\nContent-Length: ${200 + 1000000}\r\n\r\n',
          List<int>.filled(200, 0x61),
        ),
      );
      addTearDown(server.close);

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
        maxResponseBytes: 100,
        // Below the runner's 30 s, so a client that waits for the rest fails
        // on its own deadline instead.
        requestTimeout: const Duration(seconds: 10),
      );
      addTearDown(client.close);

      await _expectCut(client.request('GET', 'store'), _overLimit, server);
    });

    test('buffers plain and gzip response bodies as Uint8List', () async {
      // Incompressible, so the gzip expansion guard stays out of the way.
      final random = Random(1941);
      final payload = [for (var i = 0; i < 4096; i++) random.nextInt(256)];
      final server = await _startServer((request) async {
        if (request.uri.path.endsWith('/gzip')) {
          request.response.headers.set('content-encoding', 'gzip');
          request.response.add(gzip.encode(payload));
        } else {
          request.response.add(payload);
        }
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      for (final path in ['plain', 'gzip']) {
        final response = await client.request('GET', path);
        expect(response.body, isA<Uint8List>(), reason: path);
        expect(response.body, payload, reason: path);
      }
    });

    test('reads a run of empty gzip members as nothing, and refuses one after '
        'a member with data', () async {
      final run = _emptyGzipMembers(3 << 19);
      final server = await _startServer((request) async {
        request.response.headers.set('content-encoding', 'gzip');
        if (request.uri.path.endsWith('/after-data')) {
          request.response.add(gzip.encode(utf8.encode('{"n":1}')));
        }
        request.response.add(run);
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      expect((await client.request('GET', 'alone')).body, isEmpty);
      await expectLater(
        client.request('GET', 'after-data'),
        throwsA(isA<FormatException>()),
      );
    });

    test('aborts a gzip response exceeding the decompression ratio', () async {
      // A mebibyte of one byte compresses about a thousandfold, far past the
      // tenfold the client allows; a megabyte more is declared and never sent.
      final compressed = gzip.encode(List<int>.filled(1024 * 1024, 0x61));
      final server = await _CutServer.start(
        (_) => _response(
          'HTTP/1.1 200 OK\r\n'
          'Content-Encoding: gzip\r\n'
          'Content-Length: ${compressed.length + 1000000}\r\n\r\n',
          compressed,
        ),
      );
      addTearDown(server.close);

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
        requestTimeout: const Duration(seconds: 10),
      );
      addTearDown(client.close);

      await _expectCut(client.request('GET', 'store'), _overLimit, server);
    });

    test('refuses every redirect from a configured non-default port', () async {
      var requests = 0;
      final server = await _startServer((request) async {
        requests++;
        request.response
          ..statusCode = HttpStatus.found
          ..headers.set('location', '/v1/store');
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      final result = await client.getStore(previouslyUsed: false);

      expect(result.response.kind, SyncResponseKind.redirectRefused);
      expect(requests, 1);
    });
  });

  group('SyncHttpClient outcomes', () {
    test(
      'distinguishes first-time and previously used missing stores',
      () async {
        final methods = <String>[];
        final server = await _startServer((request) async {
          methods.add(request.method);
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
        addTearDown(() => server.close(force: true));

        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
        );
        addTearDown(client.close);

        final first = await client.getStore(previouslyUsed: false);
        final prior = await client.getStore(previouslyUsed: true);

        expect(first.missingKind, SyncStoreMissingKind.firstTime);
        expect(prior.missingKind, SyncStoreMissingKind.replacementRequired);
        expect(methods, ['GET', 'GET']);
      },
    );

    test('types conflicts, rejection, and Retry-After', () async {
      final responses = <(int, Map<String, String>)>[
        (HttpStatus.conflict, const {}),
        (HttpStatus.unprocessableEntity, const {}),
        (HttpStatus.tooManyRequests, const {'retry-after': '7'}),
        (
          HttpStatus.tooManyRequests,
          const {'retry-after': 'Wed, 01 Jan 2020 00:00:00 GMT'},
        ),
        (HttpStatus.tooManyRequests, const {'retry-after': 'not a date'}),
      ];
      final server = await _startServer((request) async {
        final (status, headers) = responses.removeAt(0);
        request.response.statusCode = status;
        headers.forEach(request.response.headers.set);
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      expect((await client.createStore()).kind, SyncResponseKind.conflict);
      expect(
        (await client.request('PUT', 'manifests/device')).kind,
        SyncResponseKind.rejected,
      );
      final limited = await client.request('GET', 'store');
      expect(limited.kind, SyncResponseKind.rateLimited);
      expect(limited.retryAfter, const Duration(seconds: 7));
      final expired = await client.request('GET', 'store');
      expect(expired.retryAfter, Duration.zero);
      final malformed = await client.request('GET', 'store');
      expect(malformed.retryAfter, isNull);
    });

    test('types transient and unexpected statuses separately', () async {
      final statuses = [HttpStatus.serviceUnavailable, 418];
      final server = await _startServer((request) async {
        request.response.statusCode = statuses.removeAt(0);
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      expect(
        (await client.request('GET', 'store')).kind,
        SyncResponseKind.serverError,
      );
      expect(
        (await client.request('GET', 'store')).kind,
        SyncResponseKind.unexpectedStatus,
      );
    });

    test('reads an empty response labelled as gzip as an empty body', () async {
      // HTTP sends no content with a 304, and a proxy may still label it gzip.
      final server = await _startServer((request) async {
        request.response
          ..statusCode = request.uri.path.contains('manifests')
              ? HttpStatus.notModified
              : HttpStatus.ok
          ..headers.set('content-encoding', 'gzip');
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      final notModified = await client.getManifest('device', etag: '"hash"');
      expect(notModified.kind, SyncResponseKind.notModified);
      expect(notModified.body, isEmpty);
      final empty = await client.request('GET', 'store');
      expect(empty.kind, SyncResponseKind.success);
      expect(empty.body, isEmpty);
    });

    test('sends ETags and blob content types on the correct paths', () async {
      final requests = <HttpRequest>[];
      final server = await _startServer((request) async {
        requests.add(request);
        request.response.statusCode = requests.length == 1
            ? HttpStatus.notModified
            : HttpStatus.created;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      final response = await client.getManifest('device/id', etag: '"hash"');
      expect(response.kind, SyncResponseKind.notModified);
      expect(requests.single.uri.path, '/v1/manifests/device%2Fid');
      expect(requests.single.headers.value('if-none-match'), '"hash"');
      expect(
        requests.single.headers.value('authorization'),
        'Bearer ${encodeSyncCredential('one-two-three-four')}',
      );

      final blobResponse = await client.putBlob('hash', [1, 2, 3]);
      expect(blobResponse.kind, SyncResponseKind.created);
      expect(requests, hasLength(2));
      expect(requests[1].uri.path, '/v1/blobs/hash');
      expect(
        requests[1].headers.value('content-type'),
        'application/octet-stream',
      );
    });

    test('treats 304 outside conditional manifest GET as unexpected', () async {
      final server = await _startServer((request) async {
        request.response.statusCode = HttpStatus.notModified;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      expect(
        (await client.putBlob('hash', [1, 2, 3])).kind,
        SyncResponseKind.unexpectedStatus,
      );
      expect(
        (await client.getManifest('device')).kind,
        SyncResponseKind.unexpectedStatus,
      );
      expect(
        (await client.getManifest('device', etag: '"hash"')).kind,
        SyncResponseKind.notModified,
      );
    });

    test('carries the manifest epoch only in its body', () async {
      final requests = <HttpRequest>[];
      final server = await _startServer((request) async {
        requests.add(request);
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      await client.putManifest('device', utf8.encode('{"epoch":"epoch-1"}'));

      expect(requests.single.headers.value('x-sync-epoch'), isNull);
    });

    test('removes one device manifest with a single DELETE at the encoded '
        'path', () async {
      final requests = <HttpRequest>[];
      final server = await _startServer((request) async {
        requests.add(request);
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      // A device id is server-minted base64url, but it arrives here as an
      // opaque string the user picked off a list, so the path segment is
      // encoded rather than trusted: an unencoded `/` would address a
      // different route entirely.
      final response = await client.deleteManifest('peer/a b');

      expect(response.kind, SyncResponseKind.success);
      expect(requests, hasLength(1));
      expect(requests.single.method, 'DELETE');
      expect(requests.single.uri.path, '/v1/manifests/peer%2Fa%20b');
      expect(
        requests.single.headers.value('authorization'),
        isNotNull,
        reason: 'a removal is authenticated like every other request',
      );

      // `Uri.encodeComponent` leaves dots alone, so a traversal attempt
      // survives encoding as literal `..` — and `_uri`'s whole-path check
      // rejects it before anything is sent. A server-minted id is base64url
      // and can never contain a dot, so this costs nothing real.
      await expectLater(
        client.deleteManifest('peer/../store'),
        throwsArgumentError,
      );
      expect(requests, hasLength(1), reason: 'nothing more was sent');
    });

    test('deletes the whole store with a single DELETE', () async {
      final requests = <HttpRequest>[];
      final server = await _startServer((request) async {
        requests.add(request);
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      final response = await client.deleteStore();

      expect(response.kind, SyncResponseKind.success);
      expect(requests, hasLength(1));
      expect(requests.single.method, 'DELETE');
      expect(requests.single.uri.path, '/v1/store');
    });

    test(
      'a wipe against a store that is already gone reads as notFound',
      () async {
        final server = await _startServer((request) async {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
        addTearDown(() => server.close(force: true));

        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
        );
        addTearDown(client.close);

        expect(
          (await client.deleteStore()).kind,
          SyncResponseKind.notFound,
          reason: 'the controller treats this as the end state, not a failure',
        );
      },
    );

    test('posts the bounded missing-blob request as JSON', () async {
      final requests = <HttpRequest>[];
      final bodies = <Object?>[];
      final server = await _startServer((request) async {
        requests.add(request);
        final bytes = await request.fold<List<int>>(
          <int>[],
          (all, chunk) => all..addAll(chunk),
        );
        bodies.add(jsonDecode(utf8.decode(bytes)));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json;
        request.response.write('{"missing":[]}');
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final hash = List.filled(64, 'a').join();
      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);

      final response = await client.postMissing([hash]);

      expect(response.kind, SyncResponseKind.success);
      expect(requests.single.uri.path, '/v1/blobs/missing');
      expect(requests.single.headers.contentType?.mimeType, 'application/json');
      expect(bodies.single, {
        'hashes': [hash],
      });
    });

    test(
      'enforces manifest and blob response limits before allocation',
      () async {
        // One byte over each limit arrives, and a megabyte more is declared
        // and never sent. A client that read the whole body before checking
        // would wait for the rest until its deadline; only one that stops at
        // the limit fails on it and ends the connection.
        final server = await _CutServer.start((line) {
          final limit = line.contains('/manifests/')
              ? syncMaxManifestResponseBytes
              : syncMaxBlobResponseBytes;
          return _response(
            'HTTP/1.1 200 OK\r\n'
            'Content-Length: ${limit + 1 + 1000000}\r\n\r\n',
            List<int>.filled(limit + 1, 0x61),
          );
        });
        addTearDown(server.close);

        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
          requestTimeout: const Duration(seconds: 10),
        );
        addTearDown(client.close);

        await _expectCut(client.getManifest('device'), _overLimit, server);
        await _expectCut(
          client.getBlob('hash'),
          _overLimit,
          server,
          request: 2,
        );
      },
    );
  });

  group('SyncHttpClient.postBlobBatch (spec §5.2)', () {
    final first = sha256Hex(utf8.encode('first'));
    final second = sha256Hex(utf8.encode('second'));

    List<int> blobFrame(String hash, List<int> body) => [
      ...encodeSyncBlobBatchFrameHead(
        SyncBlobBatchFrameStatus.blob,
        hash,
        length: body.length,
      ),
      ...body,
    ];

    Future<SyncHttpClient> clientFor(
      FutureOr<void> Function(HttpRequest request) handler,
    ) async {
      final server = await _startServer(handler);
      addTearDown(() => server.close(force: true));
      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);
      return client;
    }

    test(
      'asks for gzip and hands each frame on, compressed past 10×',
      () async {
        // Twenty identical-shaped records compress far past the 10× guard the
        // other routes apply; a batch must still be read.
        final hashes = [
          for (var i = 0; i < 20; i++) sha256Hex(utf8.encode('$i')),
        ];
        final body = [
          for (final hash in hashes)
            ...blobFrame(hash, utf8.encode('{"padding":"${'a' * 2000}"}')),
        ];
        final compressed = gzip.encode(body);
        expect(body.length / compressed.length, greaterThan(10));
        String? acceptEncoding;
        final client = await clientFor((request) async {
          acceptEncoding = request.headers.value('accept-encoding');
          await request.drain<void>();
          request.response.headers
            ..set('content-type', syncBlobBatchMediaType)
            ..set('content-encoding', 'gzip');
          request.response.add(compressed);
          await request.response.close();
        });
        final frames = <SyncBlobBatchFrame>[];

        final response = await client.postBlobBatch(
          hashes,
          onFrame: frames.add,
        );

        expect(response.kind, SyncResponseKind.success);
        expect(acceptEncoding, contains('gzip'));
        expect([for (final f in frames) f.hash], hashes);
      },
    );

    test('a 200 that is not a batch comes back as unexpected', () async {
      final client = await clientFor((request) async {
        await request.drain<void>();
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html>captive portal</html>');
        await request.response.close();
      });
      final frames = <SyncBlobBatchFrame>[];

      final response = await client.postBlobBatch([first], onFrame: frames.add);

      expect(response.statusCode, 200);
      expect(response.kind, SyncResponseKind.unexpectedStatus);
      expect(frames, isEmpty);
    });

    test('a response that ends cleanly before every hash is answered throws '
        'as a network failure, after handing on what arrived', () async {
      final client = await clientFor((request) async {
        await request.drain<void>();
        request.response.headers.set('content-type', syncBlobBatchMediaType);
        request.response.add(blobFrame(first, utf8.encode('one')));
        await request.response.close();
      });
      final frames = <SyncBlobBatchFrame>[];

      await expectLater(
        client.postBlobBatch([first, second], onFrame: frames.add),
        throwsA(isA<HttpException>()),
      );
      expect([for (final f in frames) f.hash], [first]);
    });

    test('a malformed frame throws as a malformed reply', () async {
      final client = await clientFor((request) async {
        await request.drain<void>();
        request.response.headers.set('content-type', syncBlobBatchMediaType);
        request.response.add(blobFrame(second, utf8.encode('two')));
        await request.response.close();
      });

      await expectLater(
        client.postBlobBatch([first], onFrame: (_) {}),
        throwsA(isA<SyncEndpointException>()),
      );
    });

    test('a corrupt gzip body throws as a malformed reply, so the caller '
        'falls back', () async {
      final client = await clientFor((request) async {
        await request.drain<void>();
        request.response.headers
          ..set('content-type', syncBlobBatchMediaType)
          ..set('content-encoding', 'gzip');
        request.response.add(utf8.encode('this is not gzip at all'));
        await request.response.close();
      });

      await expectLater(
        client.postBlobBatch([first], onFrame: (_) {}),
        throwsA(isA<SyncEndpointException>()),
      );
    });

    test('reads a run of empty gzip members as no frames, and one after a '
        'member of frames as a malformed reply', () async {
      final run = _emptyGzipMembers(3 << 19);
      var requests = 0;
      final client = await clientFor((request) async {
        await request.drain<void>();
        request.response.headers
          ..set('content-type', syncBlobBatchMediaType)
          ..set('content-encoding', 'gzip');
        if (++requests == 2) {
          request.response.add(
            gzip.encode(blobFrame(first, utf8.encode('{"n":1}'))),
          );
        }
        request.response.add(run);
        await request.response.close();
      });

      await expectLater(
        client.postBlobBatch([first], onFrame: (_) {}),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            'blob batch response ended early',
          ),
        ),
      );
      await expectLater(
        client.postBlobBatch([first], onFrame: (_) {}),
        throwsA(
          isA<SyncEndpointException>().having(
            (e) => e.message,
            'message',
            'malformed blob batch response',
          ),
        ),
      );
    });

    test('a response cut off just before its gzip trailer hands on every '
        'frame first', () async {
      // Two frames, then the connection ends where the gzip member's 8-byte
      // trailer would begin: every byte of both frames has arrived, the last
      // ones in the last 8 bytes received.
      final body = gzip.encode([
        ...blobFrame(first, utf8.encode('first')),
        ...blobFrame(second, utf8.encode('second')),
      ]);
      final server = await _CutServer.start(
        (_) => _response(
          'HTTP/1.1 200 OK\r\n'
          'Content-Type: $syncBlobBatchMediaType\r\n'
          'Content-Encoding: gzip\r\n'
          'Content-Length: ${body.length}\r\n\r\n',
          body.sublist(0, body.length - 8),
        ),
        hangUp: true,
      );
      addTearDown(server.close);
      final client = SyncHttpClient(
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
        syncId: 'one-two-three-four',
      );
      addTearDown(client.close);
      final frames = <String>[];

      await expectLater(
        client.postBlobBatch([
          first,
          second,
        ], onFrame: (frame) => frames.add(frame.hash)),
        // The cut, not a malformed reply: the caller keeps what arrived.
        throwsA(isA<http.ClientException>()),
      );

      expect(frames, [first, second]);
    });

    test('caps the decoded response, and the encoded one', () async {
      // Blob frames of 1 MB each, more of them than the cap allows.
      final hashes = [
        for (var i = 0; i < 3; i++) sha256Hex(utf8.encode('big $i')),
      ];
      final body = [
        for (final hash in hashes)
          ...blobFrame(hash, List<int>.filled(syncMaxBlobResponseBytes, 0x61)),
      ];
      expect(body.length, greaterThan(syncMaxBlobBatchResponseBytes));
      // Each response declares a megabyte more than it sends, so only a client
      // that stops at the cap ends the connection.
      Future<SyncHttpClient> cutClient(_CutServer server) async {
        addTearDown(server.close);
        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
          requestTimeout: const Duration(seconds: 10),
        );
        addTearDown(client.close);
        return client;
      }

      // One byte over the decoded cap, plain. The encoded cap is a little
      // above it, so only the decoded cap can stop this, however the bytes
      // arrive.
      final overCap = body.sublist(0, syncMaxBlobBatchResponseBytes + 1);
      final plainServer = await _CutServer.start(
        (_) => _response(
          'HTTP/1.1 200 OK\r\n'
          'Content-Type: $syncBlobBatchMediaType\r\n'
          'Content-Length: ${overCap.length + 1000000}\r\n\r\n',
          overCap,
        ),
      );
      final plain = await cutClient(plainServer);
      await _expectCut(
        plain.postBlobBatch(hashes, onFrame: (_) {}),
        _overLimit,
        plainServer,
      );

      // A gzip header, then stored blocks of no bytes, none of them final:
      // this decodes to nothing however it is split, so only the encoded cap
      // stops it.
      const gzipHeader = [0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff];
      const emptyStoredBlock = [0, 0, 0, 0xff, 0xff];
      final emptyBlocks = [
        ...gzipHeader,
        for (
          var i = 0;
          i * emptyStoredBlock.length <= syncMaxBlobBatchResponseBytes * 2;
          i++
        )
          ...emptyStoredBlock,
      ];
      final bombServer = await _CutServer.start(
        (_) => _response(
          'HTTP/1.1 200 OK\r\n'
          'Content-Type: $syncBlobBatchMediaType\r\n'
          'Content-Encoding: gzip\r\n'
          'Content-Length: ${emptyBlocks.length + 1000000}\r\n\r\n',
          emptyBlocks,
        ),
      );
      final bomb = await cutClient(bombServer);
      await _expectCut(
        bomb.postBlobBatch([first], onFrame: (_) {}),
        _overLimit,
        bombServer,
      );

      // A run of empty gzip members decodes to nothing too, so again only
      // the encoded cap stops it.
      final emptyMembers = _emptyGzipMembers(syncMaxBlobBatchResponseBytes * 2);
      final membersServer = await _CutServer.start(
        (_) => _response(
          'HTTP/1.1 200 OK\r\n'
          'Content-Type: $syncBlobBatchMediaType\r\n'
          'Content-Encoding: gzip\r\n'
          'Content-Length: ${emptyMembers.length + 1000000}\r\n\r\n',
          emptyMembers,
        ),
      );
      final members = await cutClient(membersServer);
      await _expectCut(
        members.postBlobBatch([first], onFrame: (_) {}),
        _overLimit,
        membersServer,
      );
    });
  });

  group('SyncHttpClient.putBlobBatch (spec §5.2)', () {
    test(
      'sends gzip-compressed blob frames with the batch media type',
      () async {
        final blobs = [for (var i = 0; i < 3; i++) utf8.encode('{"n":$i}')];
        final received = <SyncBlobBatchFrame>[];
        String? contentType;
        String? encoding;
        final server = await _startServer((request) async {
          contentType = request.headers.value('content-type');
          encoding = request.headers.value('content-encoding');
          final body = await request.fold<List<int>>(
            <int>[],
            (all, chunk) => all..addAll(chunk),
          );
          SyncBlobBatchFrameReader.upload(
              maxBlobBytes: syncMaxBlobResponseBytes,
            )
            ..add(gzip.decode(body), received.add)
            ..close();
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'results': [
                for (final frame in received)
                  {'hash': frame.hash, 'status': 201},
              ],
            }),
          );
          await request.response.close();
        });
        addTearDown(() => server.close(force: true));
        final client = SyncHttpClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
          syncId: 'one-two-three-four',
        );
        addTearDown(client.close);

        final response = await client.putBlobBatch([
          for (final blob in blobs) (hash: sha256Hex(blob), body: blob),
        ]);

        expect(response.kind, SyncResponseKind.success);
        expect(contentType, startsWith(syncBlobBatchMediaType));
        expect(encoding, 'gzip');
        expect([for (final frame in received) frame.body], blobs);
      },
    );
  });
}
