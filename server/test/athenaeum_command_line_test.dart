// `dart run` compiles the program first, which takes longest from a cold cache.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:test/test.dart';

/// An option that belongs to an operator command must not be ignored when the
/// command is missing: the process would go on to start a second server on the
/// live volume.
void main() {
  test('an operator option without its command exits before opening '
      'anything', () async {
    final dataDirectory = Directory.systemTemp.createTempSync('athenaeum-cli-');
    addTearDown(() => dataDirectory.deleteSync(recursive: true));
    final hash = '3' * 64;
    for (final (option, value, command) in [
      ('--suspension-number', '1', '--suspension'),
      ('--break-glass-device-id', 'device-one', '--break-glass'),
      ('--break-glass-blob', hash, '--break-glass'),
      ('--break-glass-epoch', 'b' * 32, '--break-glass'),
    ]) {
      // No pepper, so a run that gets past the check fails rather than serving.
      final result = await Process.run(Platform.resolvedExecutable, [
        'run',
        'bin/athenaeum.dart',
        '--data-dir',
        dataDirectory.path,
        option,
        value,
      ]);
      expect(result.stderr, contains('$option needs $command'));
      expect(result.exitCode, 2, reason: option);
      expect(dataDirectory.listSync(), isEmpty);
    }
  });
}
