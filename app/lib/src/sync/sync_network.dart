import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../diagnostics/error_log.dart';

/// What the current connection means for a *Sync only on Wi-Fi* decision
/// (spec §6.12).
enum SyncNetworkKind {
  /// WiFi, ethernet or another connection not billed per byte.
  unmetered,

  /// A cellular connection, or one the OS reports as metered.
  metered,

  /// No connection at all.
  offline,

  /// The platform could not say. Treated as not metered, so a platform that
  /// cannot classify its connection never silently stops syncing.
  unknown,
}

/// Reports the current connection kind. A seam so tests do not touch the
/// platform channel.
abstract interface class SyncNetworkClassifier {
  Future<SyncNetworkKind> current();
}

/// How long the platform gets to classify the connection before sync stops
/// waiting and treats it as [SyncNetworkKind.unknown].
///
/// Every sync attempt, pairing's first pass included, waits on this check, so
/// a platform call that never answers would otherwise hold sync forever. On
/// Linux the check asks NetworkManager over the system D-Bus, which some
/// systems do not have at all (some containers, minimal installs and WSL
/// setups). With `dbus` 0.8.0 the call then never completed; 0.8.1, which the
/// app uses, fails it instead, but nothing else bounds the wait.
///
/// The timeout stops the wait, not the call: a call that never answers is left
/// pending, with whatever it holds.
const Duration kSyncNetworkCheckTimeout = Duration(seconds: 3);

/// The platform's connectivity query; `Connectivity().checkConnectivity()` in
/// the app.
typedef SyncConnectivityCheck = Future<List<ConnectivityResult>> Function();

/// Classifies through `connectivity_plus`.
final class ConnectivityPlusNetworkClassifier implements SyncNetworkClassifier {
  /// [check] and [timeout] are for tests: a fake platform call, and a shorter
  /// wait for it.
  const ConnectivityPlusNetworkClassifier({
    this._check = _platformCheck,
    this._timeout = kSyncNetworkCheckTimeout,
  });

  final SyncConnectivityCheck _check;
  final Duration _timeout;

  static Future<List<ConnectivityResult>> _platformCheck() =>
      Connectivity().checkConnectivity();

  @override
  Future<SyncNetworkKind> current() async {
    try {
      final results = await _isolated(_check).timeout(_timeout);
      return classifyConnectivity(results);
    } on TimeoutException catch (error, stack) {
      // A check that does not answer is anomalous on every platform, and
      // "unknown" lets sync run even with *Sync only on Wi-Fi* on, so the
      // record is there when a pass is reported to have used mobile data.
      logCaughtErrorTypeOnly(error, stack, source: 'sync_network.current');
      return SyncNetworkKind.unknown;
    } on Object {
      // diagnostics: silent — a failing check is the expected state on some
      // systems (on Linux, one without a system D-Bus or NetworkManager), where
      // it fails on every sync attempt; logging it would fill the size-capped
      // log. It degrades to "unknown", which does not suppress sync.
      return SyncNetworkKind.unknown;
    }
  }
}

/// Runs [check] in its own error zone and returns its result.
///
/// A platform call can fail somewhere other than the future it returns: on a
/// Linux system with no system D-Bus, `dbus` reports the failed connection on
/// a signal stream that `nm` listens to without an error handler, so the same
/// `SocketException` the returned future fails with is also raised as an
/// uncaught error. Left in the app's zone it would reach the crash log on every
/// sync attempt, and the log is size-capped, so it would push real crashes out.
/// The call's result, success or failure, still reaches the caller.
Future<T> _isolated<T>(Future<T> Function() check) {
  final result = Completer<T>();
  runZonedGuarded(
    () {
      Future<T>.sync(
        check,
      ).then(result.complete, onError: result.completeError);
    },
    (error, stack) {
      // diagnostics: silent — every uncaught error raised in this zone lands
      // here: the D-Bus one above, and anything else the platform call
      // started, even after it returned or was given up on. The call's own
      // outcome still reaches the caller, and recording the D-Bus error would
      // log one crash per sync attempt on a system without a system bus.
    },
  );
  return result.future;
}

/// Maps the platform's connectivity results onto [SyncNetworkKind]. Any
/// unmetered transport wins over a metered one, because the OS routes over the
/// unmetered link when both are up. A VPN is an overlay and says nothing about
/// the link beneath it, so it is not evidence of an unmetered connection: with a
/// reported mobile transport the connection is metered, and a VPN alone is
/// unknown.
SyncNetworkKind classifyConnectivity(List<ConnectivityResult> results) {
  if (results.isEmpty) return SyncNetworkKind.unknown;
  if (results.every((r) => r == ConnectivityResult.none)) {
    return SyncNetworkKind.offline;
  }
  const unmetered = {ConnectivityResult.wifi, ConnectivityResult.ethernet};
  if (results.any(unmetered.contains)) return SyncNetworkKind.unmetered;
  if (results.contains(ConnectivityResult.mobile)) {
    return SyncNetworkKind.metered;
  }
  return SyncNetworkKind.unknown;
}
