import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_core/compendium_core.dart';

/// [count] stand stills of eight beats: placeholder rows for a test to type
/// over.
List<Figure> standStills(int count) => [
  for (var i = 0; i < count; i++)
    Figure(move: 'stand_still', params: const {'beats': 8}),
];

/// Saves [count] stand stills as the starting figures, so a new dance opens
/// with that many rows. With none saved it opens with no figures.
Future<void> saveStandStillStartingFigures(
  CompendiumRepositories repos, {
  int count = 8,
}) => repos.settings.set(
  kDefaultDanceFiguresTemplateKey,
  encodeFigures(standStills(count)),
);
