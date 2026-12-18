import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/default_program_caller_scope.dart';
import '../data/track_history_for_all_callers_scope.dart';
import '../screens/settings/settings_search.dart';
import '../screens/settings_screen.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// Describes existing gates; does not decide which slots the query includes.
String callingHistoryPolicyLabel(
  BuildContext context, {
  required bool performedOnly,
  required bool requireEventDate,
  bool? trackAllCallers,
}) {
  final l10n = AppLocalizations.of(context);
  final allCallers =
      trackAllCallers ?? TrackHistoryForAllCallersScope.of(context);
  final caller = DefaultProgramCallerScope.maybeOf(context)?.trim();
  final callerLabel = allCallers || caller == ''
      ? l10n.callingHistoryAllCallers
      : caller == null
      ? l10n.callingHistoryConfiguredCaller
      : l10n.callingHistoryNamedCaller(caller);
  return l10n.callingHistoryPolicy(
    performedOnly
        ? l10n.callingHistoryMarkedRule
        : l10n.callingHistoryPrimaryRule,
    requireEventDate
        ? l10n.callingHistoryEventRequired
        : l10n.callingHistoryEventOptional,
    callerLabel,
  );
}

Future<void> showCallingHistoryExplanation(
  BuildContext context, {
  required bool performedOnly,
  required bool requireEventDate,
  required bool trackAllCallers,
}) async {
  final openSettings = await showDialog<bool>(
    context: context,
    animationStyle: AppMotion.styleFor(context),
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext);
      return AlertDialog(
        title: Text(l10n.callingHistoryAbout),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.callingHistoryCountMeaning),
              const SizedBox(height: AppSpacing.md),
              Text(
                callingHistoryPolicyLabel(
                  dialogContext,
                  performedOnly: performedOnly,
                  requireEventDate: requireEventDate,
                  trackAllCallers: trackAllCallers,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.callingHistoryDateMeaning),
              const SizedBox(height: AppSpacing.md),
              // Advice to turn the setting on only while it is off (#3116).
              Text(
                performedOnly
                    ? l10n.callingHistoryRequireMarksOnHelp
                    : l10n.callingHistoryRequireMarksHelp,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonClose),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.callingHistorySettings),
          ),
        ],
      );
    },
  );
  if (openSettings != true || !context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => SettingsScreen(
        initialTarget: settingsSearchIndex.singleWhere(
          (entry) => entry.id == 'program.requirePerformedForHistory',
        ),
      ),
    ),
  );
}
