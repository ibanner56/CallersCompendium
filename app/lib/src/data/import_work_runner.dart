import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart';

/// Where an import's heavy, pure work runs: building a large file's programs
/// (a Caller's Companion file's sets, `CallersCompanionUsrImporter.runWork`; a
/// Dance Organiser file's events, `DanceOrganiserImporter.runWork` and
/// `summariseDanceOrganiserEvents`). A worker isolate ([Isolate.run]), since a
/// file with thousands of sets or events takes seconds to build and would hold
/// up the screen. Both files are read on a worker too.
///
/// A widget test runs under fake time, where a worker's reply never arrives,
/// so it sets this to [runImportWorkInline] and puts it back when done;
/// production never reassigns it.
ImportWorkRunner importWorkRunner = runImportWorkOnWorker;

/// The production [importWorkRunner].
Future<T> runImportWorkOnWorker<T>(T Function() work) => Isolate.run(work);
