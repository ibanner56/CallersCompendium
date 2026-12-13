import '../../l10n/app_localizations.dart';
import 'figure_count_format.dart';

/// [format] as Settings › Collection › Figure counts names it, with an
/// example ("In brackets: (8)"): the dropdown's entries, and a sync
/// conflict's value (#2231).
String figureCountFormatLabel(
  AppLocalizations l10n,
  FigureCountFormat format,
) => switch (format) {
  FigureCountFormat.beats => l10n.settingsFigureCountFormatBeats,
  FigureCountFormat.number => l10n.settingsFigureCountFormatNumber,
  FigureCountFormat.parenthesized =>
    l10n.settingsFigureCountFormatParenthesized,
  FigureCountFormat.bars => l10n.settingsFigureCountFormatBars,
  FigureCountFormat.barRange => l10n.settingsFigureCountFormatBarRange,
};
