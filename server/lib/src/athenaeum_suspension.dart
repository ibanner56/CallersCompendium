import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';

import 'athenaeum_config.dart';
import 'athenaeum_store.dart';

/// What the operator's `--suspension` command does (spec §7.6).
enum SuspensionAction {
  /// Reports each suspension's number, when it began and whether the ID has a
  /// store, naming no ID.
  list('list'),

  /// Reports the sync ID's state and changes nothing.
  status('status'),

  /// Refuses every request for the sync ID and keeps its store as it is.
  start('start'),

  /// Lets requests in again.
  lift('lift'),

  /// Deletes a suspended sync ID's store. The ID stays suspended.
  deleteStore('delete-store');

  const SuspensionAction(this.option);

  /// The command-line value that names it.
  final String option;
}

/// Runs [action] and writes one line of JSON to [output], which holds no sync
/// ID, derived key or content.
///
/// [SuspensionAction.list] takes neither [syncIdLine] nor [number]. Every other
/// action is about one sync ID: the raw one the operator supplied on stdin, in
/// [syncIdLine], or, for one already suspended, the suspension's [number], so
/// that nobody has to keep the ID. It reports whether anything changed, the
/// suspension's number and start, and what store the ID has.
///
/// Returns the process exit code: `0` when the command ran, whether or not it
/// changed anything; `2` when it is not told which ID, or is told in a way the
/// action does not take; and `1` for any failure, an invalid sync ID, a number
/// that names no suspension, and `delete-store` on an ID that is not suspended
/// included, reported to [errors] by error type only.
int runSuspension(
  AthenaeumConfig config, {
  required SuspensionAction action,
  String? syncIdLine,
  int? number,
  required IOSink output,
  required IOSink errors,
}) {
  if (number != null &&
      (action == SuspensionAction.list || action == SuspensionAction.start)) {
    errors.writeln('--suspension-number does not apply to ${action.option}');
    return 2;
  }
  if (action == SuspensionAction.list) return _list(config, output, errors);
  final syncId = syncIdLine?.trim() ?? '';
  if (number == null && syncId.isEmpty) {
    errors.writeln('suspension input is empty');
    return 2;
  }
  try {
    if (number == null) validateSyncId(syncId);
    final store = AthenaeumStore.suspensionOperator(config: config);
    try {
      final idKey = number == null
          ? deriveIncomingSyncIdKey(syncId, config.pepper)
          : store.suspendedKey(number);
      final changed = switch (action) {
        SuspensionAction.list || SuspensionAction.status => false,
        SuspensionAction.start => store.suspend(idKey),
        SuspensionAction.lift => store.liftSuspension(idKey),
        SuspensionAction.deleteStore => store.deleteSuspendedStore(idKey),
      };
      final row = store.lookup(idKey);
      output.writeln(
        jsonEncode({
          'action': action.option,
          'changed': changed,
          'number': store.suspensionNumber(idKey),
          'suspendedSince': store.suspendedSince(idKey)?.toIso8601String(),
          'store': row == null
              ? null
              : {
                  'createdAt': _utc(row.createdAt),
                  'lastSeen': _utc(row.lastSeen),
                  ...store.metadata(row).toJson(),
                },
        }),
      );
    } finally {
      store.close();
    }
  } on StoreNotSuspended {
    errors.writeln('suspension failed: not suspended');
    return 1;
  } on Object catch (error) {
    errors.writeln('suspension failed (${error.runtimeType})');
    return 1;
  }
  return 0;
}

int _list(AthenaeumConfig config, IOSink output, IOSink errors) {
  try {
    final store = AthenaeumStore.suspensionOperator(config: config);
    try {
      output.writeln(
        jsonEncode({
          'action': SuspensionAction.list.option,
          'suspensions': [
            for (final (:number, :since, :hasStore) in store.suspensions())
              {
                'number': number,
                'suspendedSince': since.toIso8601String(),
                'hasStore': hasStore,
              },
          ],
        }),
      );
    } finally {
      store.close();
    }
  } on Object catch (error) {
    errors.writeln('suspension failed (${error.runtimeType})');
    return 1;
  }
  return 0;
}

String _utc(int seconds) => DateTime.fromMillisecondsSinceEpoch(
  seconds * 1000,
  isUtc: true,
).toIso8601String();
