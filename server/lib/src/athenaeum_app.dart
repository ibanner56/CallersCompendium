import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/strict_gzip.dart';
import 'package:shelf/shelf.dart';

import 'athenaeum_config.dart';
import 'athenaeum_disk.dart';
import 'athenaeum_store.dart';

typedef ClientAddressResolver = String Function(Request request);
typedef AthenaeumDiagnosticLogger =
    void Function(AthenaeumDiagnosticEvent event);
typedef AthenaeumOperationalAlertSink =
    void Function(AthenaeumOperationalAlert alert);
typedef AthenaeumPeriodicTimer =
    Timer Function(Duration interval, void Function(Timer timer) callback);
typedef AthenaeumSweep = FutureOr<void> Function();

// The request-rate rows of spec §5.4, refilled per second. The failure and
// server-wide creation budgets beside them stay per minute
// (athenaeum_store.dart); the per-address creation row is per hour (below).
const double maxGeneralRequestsPerIpPerSecond = 5;
const int maxGeneralRequestsPerIpBurst = 300;
const double maxGeneralRequestsPerStorePerSecond = 15;
const int maxGeneralRequestsPerStoreBurst = 600;

/// A `POST /v1/blobs/batch` naming `n` hashes costs the request token every
/// request pays plus one per this many hashes, rounded up: `1 + ⌈n / 20⌉`, so
/// a full batch of 200 costs 11 (spec §5.4).
const int defaultBlobBatchHashesPerToken = 20;

/// A `PUT /v1/blobs/batch` of `n` blobs costs the request token every request
/// pays plus one per this many blobs, rounded up: `1 + ⌈n / 10⌉`, so a full
/// batch of 50 costs 6 (spec §5.4). Fewer per token than a read because a blob
/// costs the server far more to store than to read: 1.2–2.9 ms in a batch,
/// against well under a tenth of a millisecond.
const int defaultBlobUploadBlobsPerToken = 10;
const int _maxTrackedRequestBuckets = 10000;

/// Store creations one client address (an IPv4 address, or an IPv6 /64) may
/// make: a burst of this many, refilled at [maxStoreCreationsPerIpPerHour]
/// (spec §5.4). Charged before the server-wide row, so one address cannot
/// spend the creations every other address shares.
const int maxStoreCreationsPerIpBurst = 5;
const double maxStoreCreationsPerIpPerHour = 5;

/// The `Retry-After` on a large-body request refused because too many are
/// already in flight (spec §5.4). Short, because a slot frees as soon as a
/// request ahead of it has been read and stored.
const Duration largeBodyRetryAfter = Duration(seconds: 5);

/// How many bytes of a stored manifest one read takes while a manifest `GET`
/// streams it. Each read loads the row's body inside SQLite, so smaller chunks
/// cost more time per byte: a 14 MiB manifest streamed in 1 MiB chunks cost
/// about 50 ms of reads, in 64 KiB chunks about 530 ms, against 10 ms read
/// whole. 1 MiB keeps what a client that stops reading can pin in memory to
/// about one chunk, where the whole body used to be held until it was sent.
const int manifestResponseChunkBytes = 1024 * 1024;

void _writeOperationalAlert(AthenaeumOperationalAlert alert) {
  stderr.writeln(jsonEncode({'alert': alert.toJson()}));
}

void _deliverOperationalAlert(
  AthenaeumOperationalAlertSink sink,
  AthenaeumOperationalAlert alert,
) {
  try {
    sink(alert);
  } on Object catch (error) {
    stderr.writeln(
      'Athenaeum operational alert delivery failed '
      '(${error.runtimeType})',
    );
  }
}

class AthenaeumDiagnosticEvent {
  const AthenaeumDiagnosticEvent({
    required this.status,
    required this.idKey,
    required this.hash,
  });

  final int status;
  final String? idKey;
  final String? hash;
  final Duration retention = const Duration(days: 30);

  Map<String, Object?> toJson() => {
    'status': status,
    'idKey': idKey,
    'hash': hash,
    'retentionDays': retention.inDays,
  };
}

class AthenaeumOperationalAlert {
  const AthenaeumOperationalAlert({
    required this.kind,
    required this.source,
    required this.errorType,
    this.count = 1,
  });

  final String kind;
  final String source;
  final String errorType;
  final int count;

  Map<String, Object> toJson() => {
    'kind': kind,
    'source': source,
    'errorType': errorType,
    if (count > 1) 'count': count,
  };

  AthenaeumOperationalAlert withCount(int value) => AthenaeumOperationalAlert(
    kind: kind,
    source: source,
    errorType: errorType,
    count: value,
  );
}

class _OperationalAlertLimiter {
  static const _window = Duration(minutes: 1);

  _OperationalAlertLimiter(this.sink);

  final AthenaeumOperationalAlertSink sink;
  final Map<String, _AlertBucket> _buckets = {};

  void add(AthenaeumOperationalAlert alert) {
    final key = '${alert.kind}:${alert.source}:${alert.errorType}';
    final now = DateTime.now();
    final bucket = _buckets[key];
    if (bucket == null || now.difference(bucket.lastEmitted) >= _window) {
      final count = (bucket?.suppressed ?? 0) + 1;
      _buckets[key] = _AlertBucket(lastEmitted: now);
      _deliverOperationalAlert(sink, alert.withCount(count));
    } else {
      bucket.suppressed++;
    }
  }
}

class _AlertBucket {
  _AlertBucket({required this.lastEmitted});

  final DateTime lastEmitted;
  int suppressed = 0;
}

class AthenaeumSweepController {
  AthenaeumSweepController(
    this.store, {
    AthenaeumPeriodicTimer? schedule,
    this.interval = const Duration(hours: 1),
    this.sweep,
    AthenaeumOperationalAlertSink? alertSink,
  }) : _schedule = schedule ?? Timer.periodic,
       _alertLimiter = _OperationalAlertLimiter(
         alertSink ?? _writeOperationalAlert,
       );

  final AthenaeumStore store;
  final AthenaeumPeriodicTimer _schedule;

  /// Null for the store's own sweep, [AthenaeumStore.sweepInSlices], which
  /// yields between slices so requests are served while it runs.
  final AthenaeumSweep? sweep;
  final _OperationalAlertLimiter _alertLimiter;
  final Duration interval;
  Timer? _timer;
  Future<void>? _running;

  /// The sweep in progress, if any. Completes when it does; never with an
  /// error, which is reported as a `sweep_failure` alert instead.
  Future<void>? get running => _running;

  void start() {
    _timer ??= _schedule(interval, (_) {
      // A sweep that outlasts the interval is not overlapped by the next.
      if (_running != null) return;
      final running = _runSweep();
      _running = running;
      running.whenComplete(() {
        if (identical(_running, running)) _running = null;
      });
    });
  }

  Future<void> _runSweep() async {
    try {
      final sweep = this.sweep;
      await (sweep == null
          ? store.sweepInSlices(shouldStop: () => _timer == null)
          : sweep());
    } catch (error) {
      _alertLimiter.add(
        AthenaeumOperationalAlert(
          kind: 'sweep_failure',
          source: 'hourly_sweep',
          errorType: error.runtimeType.toString(),
        ),
      );
    }
  }

  /// Stops scheduling sweeps, and stops the one in progress at its next
  /// slice. The returned future completes once it has stopped, after which
  /// the store may be closed.
  Future<void> stop() {
    _timer?.cancel();
    _timer = null;
    return _running ?? Future<void>.value();
  }
}

const _blobEnvelopeKeys = <String>{
  'v',
  'kind',
  'id',
  'updatedAt',
  'deletedAt',
  'existenceAt',
  'body',
};

class AthenaeumBudgetLimits {
  const AthenaeumBudgetLimits({
    this.perIpRequestsPerSecond = maxGeneralRequestsPerIpPerSecond,
    this.perIpRequestBurst = maxGeneralRequestsPerIpBurst,
    this.perStoreRequestsPerSecond = maxGeneralRequestsPerStorePerSecond,
    this.perStoreRequestBurst = maxGeneralRequestsPerStoreBurst,
    this.perIpFailuresPerMinute = maxFailedResolutionsPerIp,
    this.perIpFailureBurst = maxFailedResolutionsPerIpBurst,
    this.serverWideFailuresPerMinute = maxFailedResolutionsServerWide,
    this.creationsPerMinute = maxStoreCreationsPerMinute,
    this.perIpCreationBurst = maxStoreCreationsPerIpBurst,
    this.perIpCreationsPerHour = maxStoreCreationsPerIpPerHour,
    this.blobBatchHashesPerToken = defaultBlobBatchHashesPerToken,
    this.blobUploadBlobsPerToken = defaultBlobUploadBlobsPerToken,
  }) : assert(blobBatchHashesPerToken > 0),
       assert(blobUploadBlobsPerToken > 0),
       assert(perIpCreationBurst > 0),
       assert(perIpCreationsPerHour > 0);

  final double perIpRequestsPerSecond;
  final int perIpRequestBurst;
  final double perStoreRequestsPerSecond;
  final int perStoreRequestBurst;
  final int perIpFailuresPerMinute;
  final int perIpFailureBurst;
  final int serverWideFailuresPerMinute;
  final int creationsPerMinute;

  /// See [maxStoreCreationsPerIpBurst].
  final int perIpCreationBurst;

  /// See [maxStoreCreationsPerIpPerHour].
  final double perIpCreationsPerHour;

  /// See [defaultBlobBatchHashesPerToken].
  final int blobBatchHashesPerToken;

  /// See [defaultBlobUploadBlobsPerToken].
  final int blobUploadBlobsPerToken;
}

class AthenaeumApp {
  AthenaeumApp({
    required AthenaeumConfig config,
    AthenaeumStore? store,
    ClientAddressResolver? clientAddressResolver,
    AthenaeumBudgetLimits budgetLimits = const AthenaeumBudgetLimits(),
    DateTime Function()? clock,
    AthenaeumDiagnosticLogger? diagnosticLogger,
    AthenaeumOperationalAlertSink? alertSink,
    this._freeSpaceProbe = statvfsAvailableBytes,
  }) : config = config,
       _largeBodies = _LargeBodySlots(
         serverWide: config.maxLargeBodiesInFlight,
         perIp: config.maxLargeBodiesInFlightPerIp,
       ),
       _clientAddressResolver =
           clientAddressResolver ??
           ((request) => _defaultClientAddress(
             request,
             trustForwardedHeaders: config.trustForwardedHeadersFromLoopback,
           )),
       _blobBatchHashesPerToken = budgetLimits.blobBatchHashesPerToken,
       _blobUploadBlobsPerToken = budgetLimits.blobUploadBlobsPerToken,
       _requestBudget = _RequestBudget(
         budgetLimits,
         clock: clock ?? DateTime.now,
       ),
       _failureBudget = _FailureBudget(budgetLimits),
       _creationBudget = _CreationBudget(
         budgetLimits,
         clock: clock ?? DateTime.now,
       ) {
    _alertSink = alertSink ?? _writeOperationalAlert;
    _alertLimiter = _OperationalAlertLimiter(_alertSink);
    this.store =
        store ??
        AthenaeumStore(
          config: config,
          operationalFailureSink: (source, error) {
            _alertLimiter.add(
              AthenaeumOperationalAlert(
                kind: 'sweep_failure',
                source: source,
                errorType: error.runtimeType.toString(),
              ),
            );
          },
        );
    _diagnosticLogger =
        diagnosticLogger ??
        (event) => this.store.recordDiagnostic(
          status: event.status,
          idKey: event.idKey,
          hash: event.hash,
        );
  }

  final AthenaeumConfig config;
  late final AthenaeumStore store;
  final ClientAddressResolver _clientAddressResolver;
  final int _blobBatchHashesPerToken;
  final int _blobUploadBlobsPerToken;
  final _RequestBudget _requestBudget;
  final _FailureBudget _failureBudget;
  final _CreationBudget _creationBudget;
  final AthenaeumFreeSpaceProbe _freeSpaceProbe;
  final _LargeBodySlots _largeBodies;
  late final AthenaeumOperationalAlertSink _alertSink;
  late final _OperationalAlertLimiter _alertLimiter;
  late final AthenaeumDiagnosticLogger _diagnosticLogger;

  Handler get handler => call;

  Future<Response> call(Request request) async {
    final segments = request.url.pathSegments;
    if (segments.length == 1 && segments.first == 'heartbeat') {
      try {
        return _healthRoute(request);
      } on Object catch (error) {
        // A failing probe stays non-200; only shelf's stack log is avoided.
        return _unexpectedFailure(error);
      }
    }
    if (segments.length < 2 || segments.first != 'v1') {
      return _jsonResponse(404, {'error': 'not found'});
    }
    final address = _clientAddressResolver(request);
    if (!_requestBudget.allowClient(address)) {
      return _rateLimitedResponse();
    }
    // Taken before the route runs and held until it has answered, so it
    // covers the body being read, decoded and stored (spec §5.4). A route that
    // refuses early, before reading the body, gives its slot straight back.
    final largeBody = _isLargeBodyRequest(request.method, segments);
    if (largeBody) {
      final refusal = _largeBodies.tryAcquire(address);
      if (refusal != null) {
        // The server-wide cap engaging is worth an operator's attention: it
        // is either load the defaults were not sized for, or clients holding
        // slots open. One client at its own share is not.
        if (refusal.statusCode == 503) _alertLimiter.add(_largeBodyCapAlert);
        return refusal;
      }
    }
    try {
      // Synchronous, so holding a slot across it lets no other request in
      // meanwhile; it only lengthens this request's hold by at most the
      // cleanup budget. A request refused a slot above skips it, as a request
      // refused by the request budget does.
      try {
        store.retryPendingDeletions(
          maxJobs: maxBudgetedPendingDeletionRetriesPerRequest,
          maxDuration: requestPendingDeletionBudget,
          stopAtFailure: true,
        );
      } on Object catch (error) {
        stderr.writeln(
          'Athenaeum request cleanup retry failed (${error.runtimeType})',
        );
      }
      try {
        return switch (segments[1]) {
          'store' => await _storeRoute(request, segments),
          'manifests' => await _manifestRoute(request, segments),
          'blobs' => await _blobRoute(request, segments),
          _ => _jsonResponse(404, {'error': 'not found'}),
        };
      } on _RequestFailure catch (error) {
        if (error.status == 507) {
          _alertLimiter.add(error.alert ?? _storeQuotaAlert);
        }
        _logFailure(request, error);
        return _jsonResponse(error.status, {'error': error.message});
      } on StoreSuspended {
        // Suspended after this request was authenticated.
        return _suspendedResponse(address);
      } on Object catch (error) {
        return _unexpectedFailure(error);
      }
    } finally {
      if (largeBody) _largeBodies.release(address);
    }
  }

  static const _storeQuotaAlert = AthenaeumOperationalAlert(
    kind: 'quota_exhaustion',
    source: 'request',
    errorType: 'StoreQuotaExceeded',
  );

  static const _largeBodyCapAlert = AthenaeumOperationalAlert(
    kind: 'capacity_exhaustion',
    source: 'large_bodies',
    errorType: 'LargeBodyCapReached',
  );

  static const _freeSpaceAlert = AthenaeumOperationalAlert(
    kind: 'quota_exhaustion',
    source: 'free_space_floor',
    errorType: 'FreeSpaceBelowFloor',
  );

  /// The requests whose body can be large enough to matter held in memory
  /// many at once (spec §5.4): a manifest `PUT` and `POST /v1/blobs/missing`
  /// (16 MiB each), a `PUT /v1/blobs/batch` (2 MB), and a blob `PUT` (1 MiB).
  /// Every other request body is capped at 64 KiB or has none.
  static bool _isLargeBodyRequest(String method, List<String> segments) {
    if (segments.length != 3) return false;
    return switch ((method, segments[1])) {
      ('PUT', 'manifests') => true,
      ('PUT', 'blobs') => true,
      ('POST', 'blobs') => segments[2] == 'missing',
      _ => false,
    };
  }

  /// Whether the free-space floor ([AthenaeumConfig.minFreeBytes]) leaves room
  /// to store a blob or manifest (spec §5.4). A reading that fails, or a
  /// platform that has none, admits the write: the floor is a margin ahead of
  /// a full disk, and refusing every upload because the margin cannot be
  /// measured would be an outage of its own.
  bool _belowFreeSpaceFloor() {
    final floor = config.minFreeBytes;
    if (floor == 0) return false;
    int? available;
    try {
      available = _freeSpaceProbe(config.dataDirectory);
    } on Object {
      available = null;
    }
    return available != null && available < floor;
  }

  /// Refuses a blob or manifest write with the free-space floor's `507`.
  Never _refuseBelowFreeSpaceFloor() => throw const _RequestFailure(
    507,
    'server storage is full',
    alert: _freeSpaceAlert,
  );

  /// The answer to an exception no route anticipated.
  ///
  /// Left to escape, shelf logs `Error thrown by handler.` with the
  /// exception's toString() and stack. A SqliteException prints the failing
  /// statement and its parameters (id_key, epoch, device id, etag) and a
  /// FileSystemException prints the blob path, which spec §7.4 keeps out of
  /// logs. Log the type alone, as every other server log site does.
  Response _unexpectedFailure(Object error) {
    stderr.writeln(
      'Athenaeum request failed unexpectedly (${error.runtimeType})',
    );
    return _jsonResponse(500, {'error': 'internal error'});
  }

  Response _healthRoute(Request request) {
    if (request.method != 'GET') return _methodNotAllowed(const ['GET']);
    store.checkHealth();
    return Response(
      200,
      body: jsonEncode({'status': 'ok'}),
      headers: {
        'cache-control': 'no-store',
        'content-type': 'application/json',
      },
    );
  }

  Future<Response> _storeRoute(Request request, List<String> segments) async {
    if (segments.length != 2) return _jsonResponse(404, {'error': 'not found'});
    final auth = await _authenticate(request);
    if (auth.response != null) return auth.response!;
    final identity = auth.identity!;
    if (request.method == 'GET') {
      final storeRow = store.lookup(identity.idKey);
      if (storeRow == null) {
        return _failedResolution(request, 404, 'store not found');
      }
      store.touch(identity.idKey);
      return _jsonResponse(200, store.metadata(storeRow).toJson());
    }
    if (request.method == 'POST') {
      final body = await _readBody(request, 1);
      if (body.isNotEmpty) {
        throw const _RequestFailure(400, 'store creation has no body');
      }
      _refuseIfSuspended(identity.idKey);
      final existing = store.lookup(identity.idKey);
      if (existing != null) {
        return _failedResolution(request, 409, 'store already exists');
      }
      final address = _clientAddressResolver(request);
      final retryAfter = _creationBudget.charge(address);
      if (retryAfter != null) return _rateLimitedResponse(retryAfter);
      var created = false;
      try {
        final storeRow = store.create(identity.idKey);
        created = true;
        return _jsonResponse(201, store.metadata(storeRow).toJson());
      } on StoreAlreadyExists {
        return _failedResolution(request, 409, 'store already exists');
      } finally {
        if (!created) _creationBudget.refund(address);
      }
    }
    if (request.method == 'DELETE') {
      final storeRow = store.lookup(identity.idKey);
      if (storeRow == null) {
        return _failedResolution(request, 404, 'store not found');
      }
      store.deleteStore(identity.idKey);
      return Response(204);
    }
    return _methodNotAllowed(const ['GET', 'POST', 'DELETE']);
  }

  Future<Response> _manifestRoute(
    Request request,
    List<String> segments,
  ) async {
    if (segments.length != 3) return _jsonResponse(404, {'error': 'not found'});
    final deviceId = segments[2];
    try {
      AthenaeumStore.validateDeviceId(deviceId);
    } on FormatException {
      throw const _RequestFailure(400, 'invalid device id');
    }
    final auth = await _authenticate(request);
    if (auth.response != null) return auth.response!;
    final identity = auth.identity!;
    final current = store.lookup(identity.idKey);
    if (current == null) {
      return _failedResolution(request, 404, 'store not found');
    }
    if (request.method == 'GET') {
      final head = store.manifestHead(identity.idKey, current.epoch, deviceId);
      if (head == null) {
        return _jsonResponse(404, {'error': 'manifest not found'});
      }
      if (request.headers['if-none-match'] == '"${head.etag}"') {
        return Response(304, headers: {'etag': '"${head.etag}"'});
      }
      return Response(
        200,
        body: _manifestChunks(identity.idKey, current.epoch, deviceId, head),
        headers: {
          'content-type': 'application/json',
          'content-length': '${head.size}',
          'etag': '"${head.etag}"',
        },
      );
    }
    if (request.method == 'PUT') {
      _requireContentType(request, 'application/json');
      if (_declaredLengthExceeds(request, maxManifestBytes)) {
        throw const _RequestFailure(413, 'request body exceeds limit');
      }
      late final int quotaLimit;
      try {
        quotaLimit = store.manifestUploadPreflight(
          idKey: identity.idKey,
          epoch: current.epoch,
          deviceId: deviceId,
        );
      } on StoreMissing {
        // The store row was deleted or reaped after the lookup above (a
        // concurrent `DELETE /v1/store`, or a sweep). §7.1 reserves `409` for
        // a stale-epoch manifest `PUT`, which is a store that still exists
        // under another epoch; a store that no longer exists is the counted
        // `404`, as for the blob routes (#1359).
        return _failedResolution(request, 404, 'store not found');
      } on StoreEpochMismatch {
        throw const _RequestFailure(409, 'stale manifest epoch');
      } on StoreQuotaExceeded catch (error) {
        throw _RequestFailure(507, error.message);
      }
      if (_declaredLengthExceeds(request, quotaLimit)) {
        throw const _RequestFailure(507, 'byte quota exhausted');
      }
      // Below the free-space floor a manifest may still be replaced by one no
      // larger than it: a manifest that drops entries without naming a new
      // blob (imports excluded, records erased) is how a user shrinks a
      // device's share without deleting the store (spec §5.4). A device with
      // no manifest yet cannot publish one.
      int? floorAllowance;
      if (_belowFreeSpaceFloor()) {
        floorAllowance =
            store.manifestHead(identity.idKey, current.epoch, deviceId)?.size ??
            0;
        if (floorAllowance == 0 ||
            _declaredLengthExceeds(request, floorAllowance)) {
          _refuseBelowFreeSpaceFloor();
        }
      }
      final depthScanner = _MissingHashScanner();
      final body = await _readBody(
        request,
        maxManifestBytes,
        onChunk: depthScanner.add,
        quotaBytes: quotaLimit,
        deadline: config.largeBodyReadTimeout,
      );
      if (floorAllowance != null && body.length > floorAllowance) {
        _refuseBelowFreeSpaceFloor();
      }
      final manifest = _decodeManifest(body);
      if (manifest.deviceId != deviceId) {
        throw const _RequestFailure(
          400,
          'manifest device id does not match path',
        );
      }
      if (manifest.epoch != current.epoch) {
        throw const _RequestFailure(409, 'stale manifest epoch');
      }
      late final bool created;
      try {
        created = store.putManifest(
          idKey: identity.idKey,
          epoch: current.epoch,
          deviceId: deviceId,
          etag: rawBodyHash(body),
          writtenAt: manifest.writtenAt.millisecondsSinceEpoch ~/ 1000,
          body: body,
          referencedHashes: [
            for (final byId in manifest.records.values) ...byId.values,
          ],
        );
      } on StoreMissing {
        // Gone mid-write: the counted `404`, as at the preflight above.
        return _failedResolution(request, 404, 'store not found');
      } on StoreEpochMismatch {
        throw const _RequestFailure(409, 'stale manifest epoch');
      } on StoreQuotaExceeded catch (error) {
        throw _RequestFailure(507, error.message);
      }
      try {
        store.collectGarbageForStore(identity.idKey);
      } on Object catch (error) {
        stderr.writeln(
          'Athenaeum post-manifest garbage collection failed '
          '(${error.runtimeType})',
        );
      }
      return Response(
        created ? 201 : 200,
        headers: {
          'content-type': 'application/json',
          'etag': '"${rawBodyHash(body)}"',
        },
      );
    }
    if (request.method == 'DELETE') {
      store.deleteManifest(identity.idKey, current.epoch, deviceId);
      return Response(204);
    }
    return _methodNotAllowed(const ['GET', 'PUT', 'DELETE']);
  }

  Future<Response> _blobRoute(Request request, List<String> segments) async {
    if (segments.length == 3 && segments[2] == 'batch') {
      if (request.method == 'PUT') return _blobBatchUploadRoute(request);
      return _blobBatchRoute(request);
    }
    if (segments.length == 3 && segments[2] == 'missing') {
      if (request.method != 'POST') return _methodNotAllowed(const ['POST']);
      _requireContentType(request, 'application/json');
      final auth = await _authenticate(request);
      if (auth.response != null) return auth.response!;
      final identity = auth.identity!;
      final current = store.lookup(identity.idKey);
      if (current == null) {
        return _failedResolution(request, 404, 'store not found');
      }
      if (_declaredLengthExceeds(request, maxManifestBytes)) {
        throw const _RequestFailure(413, 'request body exceeds limit');
      }
      final hashScanner = _MissingHashScanner();
      final body = await _readBody(
        request,
        maxManifestBytes,
        onChunk: hashScanner.add,
        deadline: config.largeBodyReadTimeout,
      );
      final decoded = _decodeJson(body);
      if (decoded is! Map || decoded['hashes'] is! List) {
        throw const _RequestFailure(400, 'hashes must be an array');
      }
      final rawHashes = decoded['hashes'] as List;
      if (rawHashes.length > maxMissingHashes) {
        throw const _RequestFailure(413, 'too many hashes');
      }
      final hashes = <String>[];
      for (final value in rawHashes) {
        if (value is! String || !_validHash(value)) {
          throw const _RequestFailure(400, 'invalid blob hash');
        }
        hashes.add(value);
      }
      _refuseIfSuspended(identity.idKey);
      return _jsonResponse(200, {
        'missing': store.missingBlobs(identity.idKey, current.epoch, hashes),
      });
    }
    if (segments.length != 3) return _jsonResponse(404, {'error': 'not found'});
    final hash = segments[2];
    if (!_validHash(hash)) {
      throw const _RequestFailure(400, 'invalid blob hash');
    }
    final auth = await _authenticate(request);
    if (auth.response != null) return auth.response!;
    final identity = auth.identity!;
    final current = store.lookup(identity.idKey);
    if (current == null) {
      return _failedResolution(request, 404, 'store not found');
    }
    final reference = store.blobRef(identity.idKey, current.epoch, hash);
    if (request.method == 'GET') {
      if (reference == null) {
        return _jsonResponse(404, {'error': 'blob not found'});
      }
      final file = store.blobFile(identity.idKey, current.epoch, hash);
      final stat = file.statSync();
      if (stat.type != FileSystemEntityType.file) {
        return _jsonResponse(404, {'error': 'blob not found'});
      }
      return Response(
        200,
        body: _fileChunks(file, stat.size),
        headers: {
          'content-type': 'application/octet-stream',
          'content-length': '${stat.size}',
          'cache-control': 'private, max-age=31536000, immutable',
        },
      );
    }
    if (request.method == 'PUT') {
      _requireContentType(request, 'application/octet-stream');
      if (request.headers['content-encoding']?.toLowerCase() != 'gzip' &&
          _declaredLengthExceeds(request, maxBlobBytes)) {
        throw const _RequestFailure(413, 'request body exceeds limit');
      }
      late final int quotaLimit;
      try {
        quotaLimit = store.blobUploadLimit(identity.idKey, current.epoch, hash);
      } on StoreQuotaExceeded catch (error) {
        throw _RequestFailure(507, error.message);
      } on StoreEpochMismatch {
        // The store row was reaped or deleted between the lookup above and this
        // quota preflight. §7.1 reserves `409` for a stale-epoch manifest `PUT`
        // and a duplicate `POST /v1/store`, so a blob upload reports the
        // store-not-found outcome it actually had — and through
        // `_failedResolution`, so §5.4 counts it like every other unresolved
        // store request.
        return _failedResolution(request, 404, 'store not found');
      }
      if (request.headers['content-encoding']?.toLowerCase() != 'gzip' &&
          _declaredLengthExceeds(request, quotaLimit)) {
        throw const _RequestFailure(507, 'byte quota exhausted');
      }
      if (_belowFreeSpaceFloor()) _refuseBelowFreeSpaceFloor();
      final body = await _readBody(
        request,
        maxBlobBytes,
        quotaBytes: quotaLimit,
        deadline: config.largeBodyReadTimeout,
      );
      if (rawBodyHash(body) != hash) {
        throw const _RequestFailure(400, 'blob body hash does not match path');
      }

      _validateRecordBlob(body);

      late final bool created;
      try {
        created = store.putBlob(
          idKey: identity.idKey,
          epoch: current.epoch,
          hash: hash,
          body: body,
        );
      } on StoreBlobMismatch {
        throw const _RequestFailure(
          400,
          'blob body does not match the stored blob',
        );
      } on StoreQuotaExceeded catch (error) {
        throw _RequestFailure(507, error.message);
      } on StoreEpochMismatch {
        // `putBlob` raises this only when the store row was already gone as it
        // wrote. It does not compare epochs, and deliberately accepts an upload
        // into a superseded one: §7.1 namespaces blobs by epoch precisely so a
        // stale one has no reader and is reclaimed rather than rejected. So the
        // store having disappeared is the whole of this case, and it is the
        // counted `404`. Do not read it as a stale-epoch rejection — adding one
        // would change what §7.1 says blob uploads do.
        return _failedResolution(request, 404, 'store not found');
      }
      return Response(created ? 201 : 200);
    }
    return _methodNotAllowed(const ['GET', 'PUT']);
  }

  /// `POST /v1/blobs/batch` (spec §5.2): the blobs for up to
  /// [syncBlobBatchMaxHashes] hashes in one response, so a device's first
  /// download is not one request per record.
  ///
  /// The response is a frame per requested hash, in request order, streamed:
  /// each blob is looked up and read only when the frame before it has been
  /// handed on, so the response is never held whole.
  Future<Response> _blobBatchRoute(Request request) async {
    if (request.method != 'POST') {
      return _methodNotAllowed(const ['POST', 'PUT']);
    }
    _requireContentType(request, 'application/json');
    final auth = await _authenticate(request);
    if (auth.response != null) return auth.response!;
    final identity = auth.identity!;
    final current = store.lookup(identity.idKey);
    if (current == null) {
      return _failedResolution(request, 404, 'store not found');
    }
    if (_declaredLengthExceeds(request, maxBlobBatchRequestBytes)) {
      throw const _RequestFailure(413, 'request body exceeds limit');
    }
    final decoded = _decodeJson(
      await _readBody(request, maxBlobBatchRequestBytes),
    );
    if (decoded is! Map || decoded['hashes'] is! List) {
      throw const _RequestFailure(400, 'hashes must be an array');
    }
    final rawHashes = decoded['hashes'] as List;
    if (rawHashes.length > syncBlobBatchMaxHashes) {
      throw const _RequestFailure(413, 'too many hashes');
    }
    final hashes = <String>[];
    final seen = <String>{};
    for (final value in rawHashes) {
      if (value is! String || !_validHash(value)) {
        throw const _RequestFailure(400, 'invalid blob hash');
      }
      if (!seen.add(value)) {
        throw const _RequestFailure(400, 'duplicate blob hash');
      }
      hashes.add(value);
    }
    _refuseIfSuspended(identity.idKey);
    // The request token every request takes is already spent, from both
    // buckets; a batch then pays one more per [_blobBatchHashesPerToken]
    // hashes, or is refused whole (spec §5.4). Charged only now, once the
    // store has resolved: a guess at a store costs what any request costs.
    final retryAfter = _requestBudget.chargeExtra(
      address: _clientAddressResolver(request),
      idKey: identity.idKey,
      tokens:
          (hashes.length + _blobBatchHashesPerToken - 1) ~/
          _blobBatchHashesPerToken,
    );
    if (retryAfter != null) return _rateLimitedResponse(retryAfter);
    final gzipped = _acceptsGzip(request.headers['accept-encoding']);
    final frames = _blobBatchFrames(identity.idKey, current.epoch, hashes);
    return Response(
      200,
      body: gzipped ? gzip.encoder.bind(frames) : frames,
      headers: {
        'content-type': syncBlobBatchMediaType,
        'cache-control': 'no-store',
        'vary': 'accept-encoding',
        if (gzipped) 'content-encoding': 'gzip',
      },
    );
  }

  /// `PUT /v1/blobs/batch` (spec §5.2): up to [syncBlobBatchMaxUploadBlobs] blobs
  /// uploaded in one request, so a device's first publication is not one
  /// request per record.
  ///
  /// Each blob gets the status a single `PUT /v1/blobs/{hash}` would have
  /// given it, in a JSON list in request order. The whole body is read and
  /// every blob checked before anything is stored, and the blobs are then
  /// stored in one transaction with one quota computation: the store's write
  /// lock is never held while waiting on the network, and the per-blob quota
  /// scans that dominate a single upload are paid once.
  Future<Response> _blobBatchUploadRoute(Request request) async {
    _requireContentType(request, syncBlobBatchMediaType);
    final auth = await _authenticate(request);
    if (auth.response != null) return auth.response!;
    final identity = auth.identity!;
    final current = store.lookup(identity.idKey);
    if (current == null) {
      return _failedResolution(request, 404, 'store not found');
    }
    if (_declaredLengthExceeds(request, syncBlobBatchMaxResponseBytes)) {
      throw const _RequestFailure(413, 'request body exceeds limit');
    }
    // Like a batch response, an upload of real records compresses past the
    // 10× guard; the absolute cap bounds what it can cost.
    final body = await _readBody(
      request,
      syncBlobBatchMaxResponseBytes,
      expansionGuard: false,
      deadline: config.largeBodyReadTimeout,
    );
    final frames = <SyncBlobBatchFrame>[];
    final reader = SyncBlobBatchFrameReader.upload(maxBlobBytes: maxBlobBytes);
    try {
      reader.add(body, frames.add);
      reader.close();
    } on SyncBlobBatchFormatException catch (error) {
      throw _RequestFailure(error.exceedsCap ? 413 : 400, error.message);
    }
    // As for a batch read: one more token per [_blobUploadBlobsPerToken]
    // blobs, charged once the store has resolved, or the batch is refused
    // whole and stores nothing (spec §5.4).
    final retryAfter = _requestBudget.chargeExtra(
      address: _clientAddressResolver(request),
      idKey: identity.idKey,
      tokens:
          (frames.length + _blobUploadBlobsPerToken - 1) ~/
          _blobUploadBlobsPerToken,
    );
    if (retryAfter != null) return _rateLimitedResponse(retryAfter);

    final statuses = List<int?>.filled(frames.length, null);
    final accepted = <({String hash, Uint8List body})>[];
    final acceptedIndex = <int>[];
    for (final (index, frame) in frames.indexed) {
      final blob = frame.body!;
      if (rawBodyHash(blob) != frame.hash) {
        statuses[index] = 400;
        continue;
      }
      try {
        _validateRecordBlob(blob);
      } on _RequestFailure catch (error) {
        statuses[index] = error.status;
        continue;
      }
      accepted.add((hash: frame.hash, body: blob));
      acceptedIndex.add(index);
    }
    // Below the free-space floor every blob that passed its checks is `507`,
    // as its single `PUT` would be, and the batch stores nothing (spec §5.2).
    // The status of the whole request stays `200`: a client reads a batch's
    // `507` as the per-blob refusal that stops its upload, where a whole-batch
    // `507` would read as a server without the route (§5.2).
    final belowFloor = accepted.isNotEmpty && _belowFreeSpaceFloor();
    late final List<int> stored;
    if (belowFloor) {
      stored = List<int>.filled(accepted.length, 507);
      _alertLimiter.add(_freeSpaceAlert);
    } else {
      try {
        stored = store.putBlobs(
          idKey: identity.idKey,
          epoch: current.epoch,
          blobs: accepted,
        );
      } on StoreEpochMismatch {
        return _failedResolution(request, 404, 'store not found');
      }
    }
    for (final (position, index) in acceptedIndex.indexed) {
      statuses[index] = stored[position];
    }
    final results = [
      for (final (index, frame) in frames.indexed)
        {'hash': frame.hash, 'status': statuses[index]!},
    ];
    for (final result in results) {
      final status = result['status']! as int;
      if (status >= 400) {
        _logBlobFailure(identity.idKey, result['hash']! as String, status);
      }
    }
    if (!belowFloor && results.any((result) => result['status'] == 507)) {
      _alertLimiter.add(_storeQuotaAlert);
    }
    return _jsonResponse(200, {'results': results});
  }

  /// Records a refused blob in a batch upload as [_logFailure] records a
  /// refused single upload.
  void _logBlobFailure(String idKey, String hash, int status) {
    try {
      _diagnosticLogger(
        AthenaeumDiagnosticEvent(status: status, idKey: idKey, hash: hash),
      );
    } on Object catch (loggerError) {
      stderr.writeln(
        'Athenaeum diagnostic logging failed (${loggerError.runtimeType})',
      );
    }
  }

  /// The frames answering [hashes], produced one blob at a time.
  ///
  /// A hash is `missing` when the store has no reference to it in [epoch], or
  /// when its file is gone (§7.1), exactly the two cases a single-blob `GET`
  /// answers `404`. Once the blobs already sent and the next one would
  /// together pass [syncBlobBatchMaxBlobBytes], that hash and every later one
  /// is `notSent`, and the client asks for them again.
  Stream<List<int>> _blobBatchFrames(
    String idKey,
    String epoch,
    List<String> hashes,
  ) async* {
    // Headers are already sent once this is consumed, so an unexpected error
    // cannot become a 500: log its type alone (shelf's own "Asynchronous
    // error" log would print the store identifiers or blob path in its text)
    // and end the stream. The client sees a response that ends before every
    // hash is answered (cut inside a frame, its reader rejects it as
    // malformed; between frames, `SyncHttpClient` throws "blob batch response
    // ended early"), keeps what arrived, and does not count it as served.
    try {
      var sentBytes = 0;
      var full = false;
      for (final hash in hashes) {
        if (!full) {
          final reference = store.blobRef(idKey, epoch, hash);
          if (reference != null &&
              sentBytes + reference.size > syncBlobBatchMaxBlobBytes) {
            full = true;
          } else if (reference != null) {
            Uint8List? body;
            try {
              body = store.blobFile(idKey, epoch, hash).readAsBytesSync();
            } on FileSystemException {
              body = null;
            }
            // The recorded size decided whether to read it; the bytes read
            // decide whether they fit, should the file not match its record.
            if (body != null &&
                sentBytes + body.length > syncBlobBatchMaxBlobBytes) {
              full = true;
            } else if (body != null) {
              sentBytes += body.length;
              yield encodeSyncBlobBatchFrameHead(
                SyncBlobBatchFrameStatus.blob,
                hash,
                length: body.length,
              );
              yield body;
              continue;
            }
          }
        }
        yield encodeSyncBlobBatchFrameHead(
          full
              ? SyncBlobBatchFrameStatus.notSent
              : SyncBlobBatchFrameStatus.missing,
          hash,
        );
      }
    } on Object catch (error) {
      stderr.writeln(
        'Athenaeum blob batch stream failed (${error.runtimeType})',
      );
    }
  }

  /// The body of the manifest [head] describes, read
  /// [manifestResponseChunkBytes] at a time as the response is consumed, so a
  /// client that stops reading holds one chunk in memory, not the manifest
  /// (spec §5.4).
  ///
  /// Every read names [head]'s etag. If the manifest is replaced or deleted
  /// part-way, or a read fails, the stream fails with
  /// [_ResponseStreamInterrupted] rather than splicing two manifests or ending
  /// cleanly. Failing it is what makes the server drop the connection, so the
  /// client sees a body cut short and fails the request, as on any dropped
  /// connection. Ending it cleanly instead would leave dart:io to raise its own
  /// "Content size below specified contentLength" error, whose text carries
  /// the request path, device id included, into shelf's log; and a store error
  /// left to escape would put its statement and parameters there. Shelf logs
  /// the error this throws, whose text names neither.
  Stream<List<int>> _manifestChunks(
    String idKey,
    String epoch,
    String deviceId,
    ManifestHead head,
  ) async* {
    var offset = 0;
    while (offset < head.size) {
      Uint8List? chunk;
      try {
        chunk = store.manifestChunk(
          idKey,
          epoch,
          deviceId,
          etag: head.etag,
          offset: offset,
          length: min(manifestResponseChunkBytes, head.size - offset),
        );
      } on Object catch (error) {
        stderr.writeln(
          'Athenaeum manifest stream failed (${error.runtimeType})',
        );
        throw const _ResponseStreamInterrupted();
      }
      if (chunk == null || chunk.isEmpty) {
        throw const _ResponseStreamInterrupted();
      }
      offset += chunk.length;
      yield chunk;
    }
  }

  /// A blob file's [size] bytes, read [_fileChunkBytes] at a time as the
  /// response is consumed, so a client that stops reading a blob `GET` holds
  /// one chunk in memory rather than the blob (spec §5.4).
  ///
  /// The file is opened only once the response is consumed, so a request
  /// whose response is never sent leaves no file open. A file that is gone,
  /// shorter than [size], or unreadable by then fails the stream with
  /// [_ResponseStreamInterrupted], as for a manifest: a
  /// `FileSystemException` left to escape would put the blob's path, which
  /// names the store, into shelf's log.
  Stream<List<int>> _fileChunks(File file, int size) async* {
    RandomAccessFile? handle;
    try {
      var offset = 0;
      while (offset < size) {
        Uint8List chunk;
        try {
          handle ??= file.openSync();
          chunk = handle.readSync(min(_fileChunkBytes, size - offset));
        } on Object catch (error) {
          stderr.writeln('Athenaeum blob stream failed (${error.runtimeType})');
          throw const _ResponseStreamInterrupted();
        }
        if (chunk.isEmpty) throw const _ResponseStreamInterrupted();
        offset += chunk.length;
        yield chunk;
      }
    } finally {
      try {
        handle?.closeSync();
      } on Object {
        // Nothing was written through it; a failed close loses nothing.
      }
    }
  }

  static const int _fileChunkBytes = 64 * 1024;

  /// Whether an `Accept-Encoding` value admits gzip: listed, and not with
  /// `q=0`.
  static bool _acceptsGzip(String? header) {
    if (header == null) return false;
    for (final part in header.split(',')) {
      final pieces = part.split(';');
      if (pieces.first.trim().toLowerCase() != 'gzip') continue;
      for (final parameter in pieces.skip(1)) {
        final pair = parameter.split('=');
        if (pair.length == 2 &&
            pair.first.trim().toLowerCase() == 'q' &&
            (double.tryParse(pair.last.trim()) ?? 1) == 0) {
          return false;
        }
      }
      return true;
    }
    return false;
  }

  Future<_AuthResult> _authenticate(Request request) async {
    final address = _clientAddressResolver(request);
    final authorization = request.headers['authorization'];
    if (authorization == null ||
        !authorization.startsWith('Bearer ') ||
        authorization.length <= 7) {
      return _AuthResult.response(
        _failedResolution(request, 401, 'missing or malformed authorization'),
      );
    }
    final credential = authorization.substring(7);
    late final String decoded;
    try {
      decoded = decodeSyncCredential(credential);
    } on FormatException {
      return _AuthResult.response(
        _failureResponse(address, 401, 'malformed credential'),
      );
    }
    try {
      validateSyncId(decoded);
    } on FormatException {
      return _AuthResult.response(
        _failureResponse(address, 403, _refusedSyncId),
      );
    }
    final idKey = deriveIncomingSyncIdKey(decoded, config.pepper);
    if (store.suspendedSince(idKey) != null) {
      return _AuthResult.response(_suspendedResponse(address));
    }
    final current = store.lookup(idKey);
    if (current != null) {
      if (!_requestBudget.allowStore(idKey)) {
        return _AuthResult.response(_rateLimitedResponse());
      }
      store.touch(idKey);
    }
    return _AuthResult.identity(_Identity(idKey, current));
  }

  /// For a route that reads a body and then only answers from the store: the
  /// operator may have suspended the ID while the body was on its way. Writes
  /// are checked in the store, in their own transaction.
  void _refuseIfSuspended(String idKey) {
    if (store.suspendedSince(idKey) != null) throw const StoreSuspended();
  }

  /// The answer to every request for a suspended sync ID (spec §7.6). It is the
  /// one a malformed ID gets, which every app release already handles.
  Response _suspendedResponse(String address) =>
      _failureResponse(address, 403, _refusedSyncId);

  static const _refusedSyncId = 'invalid sync id structure';

  Response _failedResolution(Request request, int status, String message) =>
      _failureResponse(_clientAddressResolver(request), status, message);

  Response _failureResponse(String address, int status, String message) {
    if (!_failureBudget.allow(address)) return _rateLimitedResponse();
    return _jsonResponse(status, {'error': message});
  }

  /// Records a refused request for a known store, never throwing.
  ///
  /// The caller is inside an `on _RequestFailure` clause, which its sibling
  /// `on Object` clause does not cover: an exception escaping here would reach
  /// shelf and be logged with its toString(), which for a `SqliteException`
  /// carries the failing statement and its `id_key`. The store lookup can fault
  /// (busy past its timeout, I/O error), so the whole body is guarded and only
  /// the error's type is written.
  void _logFailure(Request request, _RequestFailure error) {
    try {
      _recordFailure(request, error);
    } on Object catch (loggerError) {
      stderr.writeln(
        'Athenaeum diagnostic logging failed (${loggerError.runtimeType})',
      );
    }
  }

  void _recordFailure(Request request, _RequestFailure error) {
    String? idKey;
    final authorization = request.headers['authorization'];
    if (authorization != null && authorization.startsWith('Bearer ')) {
      try {
        final syncId = decodeSyncCredential(authorization.substring(7));
        validateSyncId(syncId);
        idKey = deriveIncomingSyncIdKey(syncId, config.pepper);
      } on FormatException {
        idKey = null;
      }
    }
    String? hash;
    final segments = request.url.pathSegments;
    if (segments.length == 3 &&
        segments[1] == 'blobs' &&
        _validHash(segments[2])) {
      hash = segments[2];
    }
    if (idKey == null) return;
    if (store.lookup(idKey) == null) return;
    _diagnosticLogger(
      AthenaeumDiagnosticEvent(status: error.status, idKey: idKey, hash: hash),
    );
  }

  static void _requireContentType(Request request, String expected) {
    final value = request.headers['content-type'];
    if (value == null) return;
    final mediaType = value.split(';').first.trim().toLowerCase();
    if (mediaType != expected) {
      throw const _RequestFailure(415, 'unsupported content type');
    }
  }

  static Future<Uint8List> _readBody(
    Request request,
    int maxBytes, {
    void Function(List<int> chunk)? onChunk,
    int? quotaBytes,
    bool expansionGuard = true,
    Duration? deadline,
  }) async {
    final declaredLength = int.tryParse(
      request.headers['content-length'] ?? '',
    );
    final encoding = request.headers['content-encoding']?.toLowerCase();
    if (encoding != null && encoding != 'gzip') {
      throw const _RequestFailure(415, 'unsupported content encoding');
    }

    // Encoded bytes are capped independently of what the decoder yields: a
    // stream of empty gzip members decodes to no chunks at all, so the
    // decoded-size checks in the loop below would never run for it.
    final encodedCeiling = _encodedCeiling(maxBytes);
    if (encoding == 'gzip' &&
        declaredLength != null &&
        declaredLength > encodedCeiling) {
      throw const _RequestFailure(413, 'request body exceeds limit');
    }
    final compressed = _ByteCounter();
    Stream<List<int>> input = _countingStream(
      request.read(),
      compressed,
      encoding == 'gzip' ? encodedCeiling : null,
    );
    // Not dart:io's gzip decoder, which before Dart 3.15 mishandles a body of
    // several gzip members (see [strictGzipDecoder]).
    if (encoding == 'gzip') input = strictGzipDecoder.bind(input);
    final output = BytesBuilder(copy: false);
    var size = 0;
    var tooLarge =
        encoding != 'gzip' &&
        declaredLength != null &&
        declaredLength > maxBytes;
    final iterator = StreamIterator(input);
    final elapsed = Stopwatch()..start();
    // A large body must arrive whole within [deadline]: the request holds a
    // large-body slot while it is read, and a client that trickles its body,
    // or falls silent part-way, would otherwise hold one for as long as it
    // likes (spec §5.4). Past it the read gives up with `408`, which logs as
    // such; dart:io closes the connection without sending a response, because
    // the body's subscription has been cancelled.
    Future<bool> next() {
      if (deadline == null) return iterator.moveNext();
      final remaining = deadline - elapsed.elapsed;
      if (remaining <= Duration.zero) {
        throw const _RequestFailure(408, 'request body too slow');
      }
      return iterator.moveNext().timeout(
        remaining,
        onTimeout: () =>
            throw const _RequestFailure(408, 'request body too slow'),
      );
    }

    try {
      while (await next()) {
        final chunk = iterator.current;
        size += chunk.length;
        final expansionExceeded =
            expansionGuard &&
            encoding == 'gzip' &&
            compressed.value > 0 &&
            size > compressed.value * 10;
        if (size > maxBytes || size > maxGzipBytes || expansionExceeded) {
          await iterator.cancel();
          tooLarge = true;
          break;
        }
        if (quotaBytes != null && size > quotaBytes) {
          await iterator.cancel();
          throw const _RequestFailure(507, 'byte quota exhausted');
        } else if (!tooLarge) {
          onChunk?.call(chunk);
          output.add(chunk);
        }
      }
    } catch (error, stackTrace) {
      if (error is FormatException) {
        await iterator.cancel();
        throw const _RequestFailure(400, 'malformed compressed body');
      }
      if (error is _RequestFailure && error.status == 408) {
        // The client has gone quiet, so nothing guarantees a cancel that
        // waits on it completes: give up on the body without waiting.
        unawaited(iterator.cancel());
      } else {
        await iterator.cancel();
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    if (tooLarge) {
      throw const _RequestFailure(413, 'request body exceeds limit');
    }
    return output.takeBytes();
  }

  static bool _declaredLengthExceeds(Request request, int maxBytes) {
    final length = int.tryParse(request.headers['content-length'] ?? '');
    return length != null &&
        request.headers['content-encoding']?.toLowerCase() != 'gzip' &&
        length > maxBytes;
  }

  /// The most encoded (gzip) bytes a body may occupy on the wire for a route
  /// whose decoded limit is [maxBytes]: the decoded limit plus room for gzip's
  /// framing of incompressible data, never above [maxGzipBytes].
  static int _encodedCeiling(int maxBytes) =>
      min(maxGzipBytes, maxBytes + (maxBytes >> 8) + 1024);

  /// [source], counting its bytes into [counter] and failing with `413` past
  /// [ceiling].
  ///
  /// A transformer rather than an `async*` generator: cancelling a generator
  /// parked in `await for` completes only when [source] sends its next event,
  /// so a client that sent part of a body and fell silent would keep a read
  /// that had given up on it — and its large-body slot — alive indefinitely.
  /// A transformer's cancel reaches [source] at once.
  static Stream<List<int>> _countingStream(
    Stream<List<int>> source,
    _ByteCounter counter,
    int? ceiling,
  ) {
    var failed = false;
    // `bind`, not `source.transform`: a socket's body is a Stream<Uint8List>,
    // whose `transform` would reject a List<int> transformer at run time.
    return StreamTransformer<List<int>, List<int>>.fromHandlers(
      handleData: (chunk, sink) {
        if (failed) return;
        counter.value += chunk.length;
        if (ceiling != null && counter.value > ceiling) {
          failed = true;
          sink
            ..addError(const _RequestFailure(413, 'request body exceeds limit'))
            ..close();
          return;
        }
        sink.add(chunk);
      },
    ).bind(source);
  }

  static SyncManifest _decodeManifest(Uint8List body) {
    try {
      final decoded = _decodeJson(body);
      validateJsonDepth(decoded);
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('manifest must be an object');
      }
      return SyncManifest.fromJson(decoded);
    } on FormatException catch (error) {
      throw _RequestFailure(400, error.message);
    }
  }

  /// Refuses a [body] that is not a whole Device Sync record (spec §7.2): a
  /// JSON object with exactly the envelope keys, a kind this server knows, and
  /// a body holding only that kind's `shareable` fields, each of the JSON type
  /// the wire mapping declares.
  ///
  /// A key missing from that body is not refused, because older clients do not
  /// write the newer ones. `v` is checked to be a version number but not which one: a server must
  /// not refuse a blob only because its `v` is newer.
  static void _validateRecordBlob(Uint8List body) {
    final envelope = _inspectBlobEnvelope(body);
    if (!envelope.recognizable) {
      throw const _RequestFailure(422, 'blob is not a sync record');
    }
    _validateJsonDepthBytes(body);
    if (_hasDuplicateJsonKeys(body)) throw _invalidEnvelope;

    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(body, allowMalformed: false));
    } on FormatException {
      throw _invalidEnvelope;
    }
    if (decoded is! Map<String, Object?> ||
        envelope.hasDuplicateKey ||
        envelope.hasUnknownKey ||
        envelope.keys.length != _blobEnvelopeKeys.length) {
      throw _invalidEnvelope;
    }

    final {
      'v': version,
      'kind': kindValue,
      'id': id,
      'updatedAt': updatedAt,
      'deletedAt': deletedAt,
      'existenceAt': existenceAt,
      'body': recordBody,
    } = decoded;
    if (version is! int ||
        version < 1 ||
        kindValue is! String ||
        id is! String ||
        id.isEmpty ||
        !isSyncWireTimestamp(updatedAt) ||
        !(deletedAt == null || isSyncWireTimestamp(deletedAt)) ||
        !isSyncWireTimestamp(existenceAt) ||
        recordBody is! Map<String, Object?>) {
      throw _invalidEnvelope;
    }

    final kind = _recordKind(kindValue);
    if (kind == null) {
      throw const _RequestFailure(422, 'blob contains an unknown record kind');
    }
    final isSetting = kind == SyncRecordKind.setting;
    final validation = validateShareableRecordBody(
      kind,
      recordBody,
      settingsKey: isSetting ? id : null,
    );
    if (!validation.isValid) {
      throw const _RequestFailure(422, 'blob contains a non-shareable field');
    }
    if (isSetting ? !recordBody.containsKey('value') : recordBody['id'] != id) {
      throw const _RequestFailure(422, 'blob body does not match its envelope');
    }
    if (firstMistypedWirePath(kind, recordBody) != null) {
      throw const _RequestFailure(422, 'blob contains a mistyped field');
    }
  }

  static const _invalidEnvelope = _RequestFailure(
    422,
    'blob contains an invalid record envelope',
  );

  static _BlobEnvelopeShape _inspectBlobEnvelope(Uint8List body) {
    String source;
    try {
      source = utf8.decode(body, allowMalformed: false);
    } on FormatException {
      return const _BlobEnvelopeShape();
    }
    var first = 0;
    while (first < source.length &&
        _isJsonWhitespace(source.codeUnitAt(first))) {
      first++;
    }
    if (first >= source.length || source.codeUnitAt(first) != 0x7b) {
      return const _BlobEnvelopeShape();
    }

    final keys = <String>{};
    var hasDuplicateKey = false;
    var hasUnknownKey = false;
    var depth = 0;
    var inString = false;
    var escaped = false;
    var stringStart = -1;
    for (var index = first; index < source.length; index++) {
      final code = source.codeUnitAt(index);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (code == 0x5c) {
          escaped = true;
        } else if (code == 0x22) {
          inString = false;
          if (depth == 1) {
            var next = index + 1;
            while (next < source.length &&
                _isJsonWhitespace(source.codeUnitAt(next))) {
              next++;
            }
            if (next < source.length && source.codeUnitAt(next) == 0x3a) {
              try {
                final key = jsonDecode(
                  source.substring(stringStart, index + 1),
                );
                if (key is String) {
                  if (!_blobEnvelopeKeys.contains(key)) {
                    hasUnknownKey = true;
                  } else if (!keys.add(key)) {
                    hasDuplicateKey = true;
                  }
                }
              } on FormatException {
                // The complete JSON decode below handles malformed blobs.
              }
            }
          }
        }
        continue;
      }
      if (code == 0x22) {
        inString = true;
        stringStart = index;
      } else if (code == 0x7b || code == 0x5b) {
        depth++;
      } else if (code == 0x7d || code == 0x5d) {
        depth--;
      }
    }
    return _BlobEnvelopeShape(
      keys: keys,
      hasDuplicateKey: hasDuplicateKey,
      hasUnknownKey: hasUnknownKey,
    );
  }

  static bool _hasDuplicateJsonKeys(Uint8List body) {
    final source = utf8.decode(body, allowMalformed: false);
    final contexts = <Set<String>?>[];
    var inString = false;
    var escaped = false;
    var stringStart = -1;
    for (var index = 0; index < source.length; index++) {
      final code = source.codeUnitAt(index);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (code == 0x5c) {
          escaped = true;
        } else if (code == 0x22) {
          inString = false;
          final context = contexts.isNotEmpty ? contexts.last : null;
          if (context != null) {
            var next = index + 1;
            while (next < source.length &&
                _isJsonWhitespace(source.codeUnitAt(next))) {
              next++;
            }
            if (next < source.length && source.codeUnitAt(next) == 0x3a) {
              try {
                final key = jsonDecode(
                  source.substring(stringStart, index + 1),
                );
                if (key is String && !context.add(key)) return true;
              } on FormatException {
                // The complete JSON decode below handles malformed blobs.
              }
            }
          }
        }
        continue;
      }
      if (code == 0x22) {
        inString = true;
        stringStart = index;
      } else if (code == 0x7b) {
        contexts.add(<String>{});
      } else if (code == 0x5b) {
        contexts.add(null);
      } else if (code == 0x7d || code == 0x5d) {
        if (contexts.isNotEmpty) contexts.removeLast();
      }
    }
    return false;
  }

  static bool _isJsonWhitespace(int code) =>
      code == 0x20 || code == 0x09 || code == 0x0a || code == 0x0d;

  static SyncRecordKind? _recordKind(String value) {
    for (final kind in SyncRecordKind.values) {
      if (kind.name == value) return kind;
    }
    return null;
  }

  static Object? _decodeJson(Uint8List body) {
    try {
      _validateJsonDepthBytes(body);
      final value = jsonDecode(utf8.decode(body, allowMalformed: false));
      try {
        validateJsonDepth(value);
      } on FormatException catch (error) {
        throw _RequestFailure(413, error.message);
      }
      return value;
    } on FormatException catch (error) {
      throw _RequestFailure(400, error.message);
    } on JsonUnsupportedObjectError {
      throw const _RequestFailure(400, 'invalid JSON');
    }
  }

  static void _validateJsonDepthBytes(Uint8List body) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (final byte in body) {
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (byte == 0x5c) {
          escaped = true;
        } else if (byte == 0x22) {
          inString = false;
        }
        continue;
      }
      if (byte == 0x22) {
        inString = true;
      } else if (byte == 0x5b || byte == 0x7b) {
        depth++;
        if (depth > maxJsonDepth) {
          throw const _RequestFailure(413, 'JSON nesting depth exceeds limit');
        }
      } else if (byte == 0x5d || byte == 0x7d) {
        depth--;
      }
    }
  }

  static bool _validHash(String value) =>
      RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

  static Response _jsonResponse(int status, Object body) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json'},
  );

  static Response _rateLimitedResponse([
    Duration retryAfter = const Duration(seconds: 60),
  ]) => Response(
    429,
    body: jsonEncode({'error': 'rate limited'}),
    headers: {
      'content-type': 'application/json',
      'retry-after': '${retryAfter.inSeconds}',
    },
  );

  static Response _methodNotAllowed(Iterable<String> methods) =>
      Response(405, headers: {'allow': methods.join(', ')});

  static String _defaultClientAddress(
    Request request, {
    required bool trustForwardedHeaders,
  }) {
    final connection = request.context['shelf.io.connection_info'];
    final peer = connection is HttpConnectionInfo
        ? connection.remoteAddress
        : null;
    if (peer == null) return 'unknown';
    final forwarded = request.headers['x-forwarded-for'];
    if (trustForwardedHeaders && peer.isLoopback && forwarded != null) {
      // Rightmost entry: the one the trusted proxy itself wrote. The reference
      // vhost overwrites the header, so there is one; behind a proxy that
      // appends instead, earlier entries are whatever the client sent.
      final candidate = forwarded.split(',').last.trim();
      final parsed = InternetAddress.tryParse(candidate);
      if (parsed != null) return _rateLimitKey(parsed);
    }
    return _rateLimitKey(peer);
  }

  /// The per-client rate-limit key, derived from the raw address bytes so that
  /// textual variants and zone IDs of one address share a key.
  ///
  /// IPv4 clients key on the address. An IPv6 client is normally delegated a
  /// /64 and can present 2^64 addresses inside it, so IPv6 keys on the /64.
  /// `dart:io` keeps an IPv4-mapped address (`::ffff:a.b.c.d`) as IPv6, and its
  /// /64 is `0:0:0:0` for every IPv4 client, so it is unwrapped to its IPv4
  /// form before any masking. The `/64` suffix keeps IPv6 keys from colliding
  /// with IPv4 ones.
  static String _rateLimitKey(InternetAddress address) {
    final bytes = address.rawAddress;
    if (bytes.length == 4) return bytes.join('.');
    if (bytes.length != 16) return address.address;
    var mapped = bytes[10] == 0xff && bytes[11] == 0xff;
    for (var i = 0; mapped && i < 10; i++) {
      mapped = bytes[i] == 0;
    }
    if (mapped) return bytes.sublist(12).join('.');
    final groups = [
      for (var i = 0; i < 8; i += 2)
        ((bytes[i] << 8) | bytes[i + 1]).toRadixString(16),
    ];
    return '${groups.join(':')}::/64';
  }
}

class _BlobEnvelopeShape {
  const _BlobEnvelopeShape({
    this.keys = const <String>{},
    this.hasDuplicateKey = false,
    this.hasUnknownKey = false,
  });

  final Set<String> keys;
  final bool hasDuplicateKey;
  final bool hasUnknownKey;

  bool get recognizable =>
      keys.contains('kind') && keys.contains('id') && keys.contains('body');
}

class _AuthResult {
  const _AuthResult._({this.identity, this.response});

  factory _AuthResult.identity(_Identity identity) =>
      _AuthResult._(identity: identity);
  factory _AuthResult.response(Response response) =>
      _AuthResult._(response: response);

  final _Identity? identity;
  final Response? response;
}

class _Identity {
  const _Identity(this.idKey, this.store);

  final String idKey;
  final StoreRow? store;
}

class _ByteCounter {
  int value = 0;
}

class _MissingHashScanner {
  final List<_JsonContext> _contexts = [];
  var _inString = false;
  var _escaped = false;
  var _stringIsKey = false;
  var _keyAscii = true;
  var _key = StringBuffer();
  var _keyUnicodeDigits = 0;
  var _keyUnicodeValue = 0;
  var _pendingHashesKey = false;
  var _seenHashesKey = false;
  var _expectingHashValue = false;
  var _hashArrayDepth = 0;
  var _hashArrayExpectingValue = false;
  var _inPrimitive = false;
  var _count = 0;

  void add(List<int> bytes) {
    for (final byte in bytes) {
      if (_inString) {
        _consumeStringByte(byte);
        continue;
      }
      if (_inPrimitive) {
        if (_isDelimiter(byte)) {
          _inPrimitive = false;
        } else {
          continue;
        }
      }
      if (byte <= 0x20) continue;
      if (byte == 0x22) {
        _startString();
      } else if (byte == 0x7b) {
        _startContainer(object: true);
      } else if (byte == 0x5b) {
        _startContainer(object: false);
      } else if (byte == 0x7d || byte == 0x5d) {
        _endContainer();
      } else if (byte == 0x3a) {
        _consumeColon();
      } else if (byte == 0x2c) {
        _consumeComma();
      } else {
        _startPrimitive();
      }
    }
  }

  void _consumeStringByte(int byte) {
    if (_keyUnicodeDigits > 0) {
      final digit = _hexDigit(byte);
      if (digit < 0) {
        _keyAscii = false;
        _keyUnicodeDigits = 0;
        return;
      }
      _keyUnicodeValue = (_keyUnicodeValue << 4) | digit;
      _keyUnicodeDigits--;
      if (_keyUnicodeDigits == 0) {
        _appendDecodedKeyChar(_keyUnicodeValue);
      }
      return;
    }
    if (_escaped) {
      _escaped = false;
      if (_stringIsKey) {
        if (byte == 0x75) {
          _keyUnicodeDigits = 4;
          _keyUnicodeValue = 0;
        } else {
          switch (byte) {
            case 0x22:
            case 0x2f:
            case 0x5c:
              _key.writeCharCode(byte);
              break;
            default:
              _keyAscii = false;
          }
        }
      }
      return;
    }
    if (byte == 0x5c) {
      _escaped = true;
    } else if (byte == 0x22) {
      _inString = false;
      if (_stringIsKey) {
        final key = _keyAscii ? _key.toString() : null;
        _pendingHashesKey = _contexts.length == 1 && key == 'hashes';
        if (_pendingHashesKey) {
          if (_seenHashesKey) {
            throw const _RequestFailure(400, 'duplicate hashes key');
          }
          _seenHashesKey = true;
        }
      }
    } else if (_stringIsKey) {
      if (byte > 0x7f || byte < 0x20) {
        _keyAscii = false;
      } else {
        _key.writeCharCode(byte);
      }
    }
  }

  void _appendDecodedKeyChar(int charCode) {
    if (charCode > 0x7f || charCode < 0x20) {
      _keyAscii = false;
    } else {
      _key.writeCharCode(charCode);
    }
  }

  static int _hexDigit(int byte) {
    if (byte >= 0x30 && byte <= 0x39) return byte - 0x30;
    if (byte >= 0x41 && byte <= 0x46) return byte - 0x41 + 10;
    if (byte >= 0x61 && byte <= 0x66) return byte - 0x61 + 10;
    return -1;
  }

  void _startString() {
    _inString = true;
    _escaped = false;
    _stringIsKey =
        _contexts.isNotEmpty &&
        _contexts.last.object &&
        _contexts.last.expectingKey;
    _keyAscii = true;
    _key = StringBuffer();
    _keyUnicodeDigits = 0;
    _keyUnicodeValue = 0;
    _startHashValue();
  }

  void _startContainer({required bool object}) {
    if (_contexts.length >= maxJsonDepth) {
      throw const _RequestFailure(413, 'JSON nesting depth exceeds limit');
    }
    final isHashesValue = _expectingHashValue;
    _startHashValue();
    if (isHashesValue && !object) {
      _expectingHashValue = false;
      _hashArrayDepth = 1;
      _hashArrayExpectingValue = true;
    } else if (_hashArrayDepth > 0) {
      if (_hashArrayDepth == 1 && _hashArrayExpectingValue) {
        _countHashElement();
        _hashArrayExpectingValue = false;
      }
      _hashArrayDepth++;
    }
    _contexts.add(_JsonContext(object));
  }

  void _endContainer() {
    if (_hashArrayDepth > 0) {
      _hashArrayDepth--;
      if (_hashArrayDepth == 0) _hashArrayExpectingValue = false;
    }
    if (_contexts.isNotEmpty) _contexts.removeLast();
  }

  void _consumeColon() {
    if (_contexts.isEmpty || !_contexts.last.object) return;
    _contexts.last.expectingKey = false;
    if (_pendingHashesKey) {
      _expectingHashValue = true;
      _pendingHashesKey = false;
    }
  }

  void _consumeComma() {
    if (_hashArrayDepth == 1) _hashArrayExpectingValue = true;
    if (_contexts.isNotEmpty && _contexts.last.object) {
      _contexts.last.expectingKey = true;
    }
  }

  void _startPrimitive() {
    _startHashValue();
    _inPrimitive = true;
  }

  void _startHashValue() {
    if (_expectingHashValue) _expectingHashValue = false;
    if (_hashArrayDepth == 1 && _hashArrayExpectingValue) {
      _countHashElement();
      _hashArrayExpectingValue = false;
    }
  }

  void _countHashElement() {
    _count++;
    if (_count > maxMissingHashes) {
      throw const _RequestFailure(413, 'too many hashes');
    }
  }

  static bool _isDelimiter(int byte) =>
      byte <= 0x20 ||
      byte == 0x2c ||
      byte == 0x3a ||
      byte == 0x5d ||
      byte == 0x7d;
}

class _JsonContext {
  _JsonContext(this.object) : expectingKey = object;

  final bool object;
  bool expectingKey;
}

class _RequestFailure implements Exception {
  const _RequestFailure(this.status, this.message, {this.alert});

  final int status;
  final String message;

  /// The operational alert a `507` raises, when it is not a store quota's.
  final AthenaeumOperationalAlert? alert;
}

/// A manifest or blob `GET` whose body could not be sent whole: it changed or
/// could not be read part-way (see `_manifestChunks` and `_fileChunks`). Its
/// text is all shelf logs of it, so it names no store, device, path or
/// statement.
class _ResponseStreamInterrupted implements Exception {
  const _ResponseStreamInterrupted();

  @override
  String toString() =>
      'Athenaeum response stream interrupted: the stored body changed or '
      'could not be read while it was sent';
}

/// Counts the large-body requests in flight, server-wide and per client
/// address (spec §5.4).
class _LargeBodySlots {
  _LargeBodySlots({required this.serverWide, required this.perIp});

  final int serverWide;
  final int perIp;
  int _inFlight = 0;
  final Map<String, int> _byAddress = <String, int>{};

  /// Takes a slot for [address] and returns null, or returns the refusal: a
  /// `429` when [address] already holds its share, otherwise a `503` when the
  /// server holds all of them. The per-address check comes first, so a client
  /// at its own cap is told so rather than that the server is busy.
  Response? tryAcquire(String address) {
    final held = _byAddress[address] ?? 0;
    if (held >= perIp) {
      return AthenaeumApp._rateLimitedResponse(largeBodyRetryAfter);
    }
    if (_inFlight >= serverWide) {
      return Response(
        503,
        body: jsonEncode({'error': 'server busy'}),
        headers: {
          'content-type': 'application/json',
          'retry-after': '${largeBodyRetryAfter.inSeconds}',
        },
      );
    }
    _inFlight++;
    _byAddress[address] = held + 1;
    return null;
  }

  void release(String address) {
    final held = _byAddress[address];
    if (held == null) return;
    _inFlight--;
    if (held <= 1) {
      _byAddress.remove(address);
    } else {
      _byAddress[address] = held - 1;
    }
  }
}

class _FailureBudget {
  _FailureBudget(AthenaeumBudgetLimits limits) : _limits = limits;

  final AthenaeumBudgetLimits _limits;
  final Map<String, _TokenBucket> _perIp = <String, _TokenBucket>{};
  final List<DateTime> _global = [];

  bool allow(String address) {
    final now = DateTime.now();
    _prune(_global, now);
    _perIp.removeWhere((_, bucket) => bucket.isInactive(now));
    if (_global.length >= _limits.serverWideFailuresPerMinute) return false;
    var bucket = _perIp[address];
    if (bucket == null) {
      if (_perIp.length >= maxFailedResolutionsServerWide) {
        return false;
      }
      bucket = _TokenBucket(
        capacity: _limits.perIpFailureBurst,
        refillPerSecond: _limits.perIpFailuresPerMinute / 60,
      );
      _perIp[address] = bucket;
    }
    if (!bucket.tryTake(now)) {
      return false;
    }
    _global.add(now);
    return true;
  }

  static void _prune(List<DateTime> values, DateTime now) {
    values.removeWhere((value) => now.difference(value).inSeconds >= 60);
  }
}

class _TokenBucket {
  _TokenBucket({
    required this.capacity,
    required this.refillPerSecond,
    DateTime? now,
  }) : _tokens = capacity.toDouble(),
       _updatedAt = now ?? DateTime.now();

  final int capacity;
  final double refillPerSecond;
  double _tokens;
  DateTime _updatedAt;

  bool tryTake(DateTime now) {
    if (refill(now) < 1) return false;
    _tokens -= 1;
    return true;
  }

  /// Brings the bucket up to [now] and returns the tokens it holds.
  double refill(DateTime now) {
    final elapsedSeconds =
        now.difference(_updatedAt).inMicroseconds /
        Duration.microsecondsPerSecond;
    _tokens = (_tokens + elapsedSeconds * refillPerSecond)
        .clamp(0, capacity)
        .toDouble();
    _updatedAt = now;
    return _tokens;
  }

  /// Takes [count] tokens the caller has checked [refill] covers.
  void take(int count) => _tokens -= count;

  /// Returns [count] tokens taken for something that did not happen.
  void giveBack(int count) =>
      _tokens = min(capacity.toDouble(), _tokens + count);

  /// How long until the bucket holds [count] tokens, as of its last [refill].
  Duration timeUntil(int count) => Duration(
    microseconds:
        ((count - _tokens) / refillPerSecond * Duration.microsecondsPerSecond)
            .ceil(),
  );

  bool isInactive(DateTime now) =>
      now.difference(_updatedAt).inSeconds >=
      (capacity / refillPerSecond).ceil();
}

class _RequestBudget {
  _RequestBudget(AthenaeumBudgetLimits limits, {required this.clock})
    : _perIp = _RequestBucketCache(
        capacity: limits.perIpRequestBurst,
        refillPerSecond: limits.perIpRequestsPerSecond,
      ),
      _perStore = _RequestBucketCache(
        capacity: limits.perStoreRequestBurst,
        refillPerSecond: limits.perStoreRequestsPerSecond,
      );

  final DateTime Function() clock;
  final _RequestBucketCache _perIp;
  final _RequestBucketCache _perStore;

  bool allowClient(String address) {
    final now = clock();
    return _perIp.allow(address, now);
  }

  bool allowStore(String idKey) {
    final now = clock();
    return _perStore.allow(idKey, now);
  }

  /// Charges [tokens] more to both [address]'s and [idKey]'s buckets, on top
  /// of the one [allowClient] and [allowStore] already took, or nothing at
  /// all (spec §5.4).
  ///
  /// Returns null when charged. Otherwise returns how long until both buckets
  /// could pay for the same batch sent again, its request token included —
  /// the `Retry-After` — rounded up to whole seconds, at least one. The charge is capped at what a full bucket holds beside the token
  /// already taken, so a burst configured below a full batch's cost delays a
  /// batch rather than refusing it forever.
  Duration? chargeExtra({
    required String address,
    required String idKey,
    required int tokens,
  }) {
    if (tokens <= 0) return null;
    final now = clock();
    final buckets = [_perIp.bucket(address, now), _perStore.bucket(idKey, now)];
    final costs = [
      for (final bucket in buckets) min(tokens, max(0, bucket.capacity - 1)),
    ];
    var wait = Duration.zero;
    for (var index = 0; index < buckets.length; index++) {
      if (buckets[index].refill(now) < costs[index]) {
        // The retry pays its request token again before this charge.
        final until = buckets[index].timeUntil(costs[index] + 1);
        if (until > wait) wait = until;
      }
    }
    if (wait == Duration.zero) {
      for (var index = 0; index < buckets.length; index++) {
        buckets[index].take(costs[index]);
      }
      return null;
    }
    final seconds = (wait.inMicroseconds / Duration.microsecondsPerSecond)
        .ceil();
    return Duration(seconds: max(1, seconds));
  }
}

class _RequestBucketCache {
  _RequestBucketCache({
    required this._capacity,
    required this._refillPerSecond,
  });

  final int _capacity;
  final double _refillPerSecond;
  final LinkedHashMap<String, _TokenBucket> _buckets =
      LinkedHashMap<String, _TokenBucket>();

  bool allow(String key, DateTime now) => bucket(key, now).tryTake(now);

  /// [key]'s bucket, created full if it has none, and marked as just used.
  _TokenBucket bucket(String key, DateTime now) {
    _prune(now);
    var bucket = _buckets.remove(key);
    if (bucket == null) {
      if (_buckets.length >= _maxTrackedRequestBuckets) {
        _buckets.remove(_buckets.keys.first);
      }
      bucket = _TokenBucket(
        capacity: _capacity,
        refillPerSecond: _refillPerSecond,
        now: now,
      );
    }
    _buckets[key] = bucket;
    return bucket;
  }

  void _prune(DateTime now) {
    // Access order matches expiry order because every access updates the clock.
    while (_buckets.isNotEmpty) {
      final entry = _buckets.entries.first;
      if (!entry.value.isInactive(now)) break;
      _buckets.remove(entry.key);
    }
  }
}

/// The store-creation rows of spec §5.4: a per-address bucket in front of the
/// server-wide window.
class _CreationBudget {
  _CreationBudget(AthenaeumBudgetLimits limits, {required this.clock})
    : _limit = limits.creationsPerMinute,
      _perIp = _RequestBucketCache(
        capacity: limits.perIpCreationBurst,
        refillPerSecond: limits.perIpCreationsPerHour / 3600,
      );

  final DateTime Function() clock;
  final int _limit;
  final _RequestBucketCache _perIp;
  final List<DateTime> _timestamps = [];

  /// Charges one creation to [address] and to the server-wide window and
  /// returns null, or charges nothing and returns the `Retry-After`.
  ///
  /// [address]'s own bucket is consulted first: an address that has spent its
  /// share is refused without touching the window every address shares, so it
  /// cannot hold an honest first pairing elsewhere out of it.
  Duration? charge(String address) {
    final now = clock();
    final bucket = _perIp.bucket(address, now);
    if (bucket.refill(now) < 1) {
      final seconds =
          (bucket.timeUntil(1).inMicroseconds / Duration.microsecondsPerSecond)
              .ceil();
      return Duration(seconds: max(1, seconds));
    }
    final wallNow = DateTime.now();
    _timestamps.removeWhere(
      (value) => wallNow.difference(value).inSeconds >= 60,
    );
    if (_timestamps.length >= _limit) return const Duration(seconds: 60);
    bucket.take(1);
    _timestamps.add(wallNow);
    return null;
  }

  /// Returns a creation [charge] took that did not create a store.
  void refund(String address) {
    if (_timestamps.isNotEmpty) _timestamps.removeLast();
    _perIp.bucket(address, clock()).giveBack(1);
  }
}
