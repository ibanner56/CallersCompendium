import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_core/compendium_core.dart';

/// [count] stand stills of eight beats: placeholder rows for a test to type
/// over.
List<Figure> standStills(int count) => [
  for (var i = 0; i < count; i++)
    Figure(move: 'stand_still', params: const {'beats': 8}),
];

/// Saves [count] stand stills as the starting figures, so a new dance opens
/// with that many rows. With nothing saved it opens with eight.
Future<void> saveStandStillStartingFigures(
  CompendiumRepositories repos, {
  int count = 8,
}) => repos.settings.set(
  kDefaultDanceFiguresTemplateKey,
  encodeFigures(standStills(count)),
);

/// Clears the starting figures, as a caller can in Settings, so a new dance opens
/// with none: for a test that is not about the stand stills it has otherwise.
Future<void> clearStartingFigures(CompendiumRepositories repos) =>
    saveStandStillStartingFigures(repos, count: 0);
