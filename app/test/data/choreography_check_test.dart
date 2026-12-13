import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_rubric/compendium_rubric.dart'
    show CannotCheckReason, CannotCheckYet, Verification;
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/choreography_check.dart';

/// The first-run seed dance, a contra dance with structured figures.
Dance _babyRose() {
  final read = decodeArchive(
    File('assets/seed/baby_rose.json').readAsStringSync(),
  );
  return read.archive.dances.single;
}

void main() {
  test('the worker gives the same answer as checking inline', () async {
    final dance = _babyRose();
    expect(dance.form, DanceForm.contra);
    final inline = await checkChoreographyInline(dance);
    // A dance the check reads: not the worker's own failure.
    expect(
      inline,
      isNot(const CannotCheckYet(CannotCheckReason.internalError)),
    );
    final Verification onWorker = await checkChoreographyOnWorker(dance);
    expect(onWorker, inline);
  });

  test('production checks on the worker', () {
    expect(choreographyCheckRunner, same(checkChoreographyOnWorker));
  });
}
