// The update check's User-Agent contract (ADR-002 §5, decision sheet
// question 78): the manifest, its signature and the desktop artifact download
// each send exactly `User-Agent: CallersCompendium` — the app's name, with no
// version, OS or architecture — and no other header of the app's own.
//
// Two layers are checked:
//  * the injected-client seam, with a MockClient, on every request including
//    redirect hops; and
//  * the default path (no client injected), on the wire: `http.Client()` is
//    routed by an [HttpOverrides] to a loopback server, so the test sees the
//    header Dart's own HttpClient actually sends, not just the request object.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/src/update/artifact_downloader.dart';
import 'package:compendium_app/src/update/update_config.dart';
import 'package:compendium_app/src/update/update_fetcher.dart';
import 'package:compendium_app/src/update/update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Written out rather than read from the app's constant, so a change to the
/// shipped value fails here.
const _expectedUserAgent = 'CallersCompendium';

const _artifactUrl =
    'https://github.com/ibanner56/CallersCompendium/releases/download/v0.2.0/CallersCompendium-0.2.0-linux-x64.AppImage';

UpdateArtifact _artifact({int size = 4}) => UpdateArtifact(
  platform: UpdatePlatform.linux,
  arch: UpdateArch.x64,
  url: _artifactUrl,
  sha256: 'abcd',
  size: size,
);

/// A MockClient that answers the first request with a 302 to [redirectTo]
/// (on an allowed host) and every later one with [body], recording the
/// headers of every request it receives.
MockClient _redirectOnceClient(
  List<Map<String, String>> seen, {
  required String redirectTo,
  required String body,
}) {
  return MockClient((request) async {
    // Keys lowercased: header names are case-insensitive on the wire.
    seen.add({
      for (final e in request.headers.entries) e.key.toLowerCase(): e.value,
    });
    if (seen.length == 1) {
      return http.Response('', 302, headers: {'location': redirectTo});
    }
    return http.Response(body, 200);
  });
}

/// Routes every `HttpClient()` created in its zone to a plaintext loopback
/// server, whatever host and scheme the request names.
class _LoopbackOverrides extends HttpOverrides {
  _LoopbackOverrides(this.port);
  final int port;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..findProxy = ((_) => 'DIRECT')
      ..connectionFactory = (uri, proxyHost, proxyPort) =>
          Socket.startConnect(InternetAddress.loopbackIPv4, port);
  }
}

void main() {
  group('injected client: every request carries only the app-name UA', () {
    test('manifest, including a redirect hop', () async {
      final seen = <Map<String, String>>[];
      final client = _redirectOnceClient(
        seen,
        redirectTo: 'https://callerscompendium.com/hop/stable.json',
        body: '{"x":1}',
      );
      final bytes = await fetchUpdateManifest(
        UpdateChannel.stable,
        client: client,
      );
      expect(bytes, isNotNull);
      expect(seen, hasLength(2));
      for (final headers in seen) {
        expect(headers, {'user-agent': _expectedUserAgent});
      }
    });

    test('manifest signature, including a redirect hop', () async {
      final seen = <Map<String, String>>[];
      final client = _redirectOnceClient(
        seen,
        redirectTo: 'https://callerscompendium.com/hop/stable.json.sig',
        body: 'c2ln',
      );
      final sig = await fetchUpdateManifestSignature(
        UpdateChannel.stable,
        client: client,
      );
      expect(sig, 'c2ln');
      expect(seen, hasLength(2));
      for (final headers in seen) {
        expect(headers, {'user-agent': _expectedUserAgent});
      }
    });

    test('artifact download, including the release-asset redirect', () async {
      final tempDir = Directory.systemTemp.createTempSync('ua_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final seen = <Map<String, String>>[];
      final client = _redirectOnceClient(
        seen,
        redirectTo:
            'https://release-assets.githubusercontent.com/asset.AppImage',
        body: 'ABCD',
      );
      final outcome = await downloadArtifact(
        _artifact(),
        destination: File('${tempDir.path}/a.AppImage'),
        client: client,
      );
      expect(outcome.kind, DownloadResultKind.success);
      expect(seen, hasLength(2));
      for (final headers in seen) {
        expect(headers, {'user-agent': _expectedUserAgent});
      }
    });
  });

  group('default client: the wire carries exactly one app-name UA', () {
    late HttpServer server;
    late List<List<String>?> userAgents;
    late List<String> paths;

    setUp(() async {
      userAgents = [];
      paths = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        userAgents.add(request.headers[HttpHeaders.userAgentHeader]);
        paths.add(request.uri.path);
        final body = request.uri.path.endsWith('.sig') ? 'c2ln' : 'ABCD';
        request.response
          ..statusCode = 200
          ..write(body);
        await request.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    Future<T> viaLoopback<T>(Future<T> Function() body) =>
        HttpOverrides.runZoned(
          body,
          createHttpClient: _LoopbackOverrides(server.port).createHttpClient,
        );

    test('manifest', () async {
      final bytes = await viaLoopback(
        () => fetchUpdateManifest(UpdateChannel.stable),
      );
      expect(bytes, utf8.encode('ABCD'));
      expect(paths, ['/stable.json']);
      expect(userAgents, [
        [_expectedUserAgent],
      ]);
    });

    test('manifest signature', () async {
      final sig = await viaLoopback(
        () => fetchUpdateManifestSignature(UpdateChannel.beta),
      );
      expect(sig, 'c2ln');
      expect(paths, ['/beta.json.sig']);
      expect(userAgents, [
        [_expectedUserAgent],
      ]);
    });

    test('artifact download', () async {
      final tempDir = Directory.systemTemp.createTempSync('ua_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final outcome = await viaLoopback(
        () => downloadArtifact(
          _artifact(),
          destination: File('${tempDir.path}/a.AppImage'),
        ),
      );
      expect(outcome.kind, DownloadResultKind.success);
      expect(paths, [Uri.parse(_artifactUrl).path]);
      expect(userAgents, [
        [_expectedUserAgent],
      ]);
    });
  });
}
