/// [strictGzipDecoder]: reads a gzip body without `dart:io`'s gzip decoder.
///
/// A separate entry point from `compendium_core.dart`, because it imports
/// `dart:io` and the rest of the package does not.
library;

export 'src/util/strict_gzip.dart';
