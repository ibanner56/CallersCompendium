import 'dart:isolate';

import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set by work run on [runImportWorkOnWorker]: a worker isolate has its own
/// copy, so this one stays false.
bool _touched = false;

/// A large file's programs are built on [importWorkRunner], which in
/// production must leave the UI isolate.
void main() {
  test('the production runner is the default', () {
    expect(importWorkRunner, same(runImportWorkOnWorker));
  });

  test('the production runner runs the work on another isolate', () async {
    final name = await runImportWorkOnWorker(() {
      _touched = true;
      return Isolate.current.debugName;
    });
    expect(_touched, isFalse);
    expect(name, isNot(Isolate.current.debugName));
  });
}
