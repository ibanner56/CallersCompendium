import 'package:compendium_core/compendium_core.dart' show DanceForm;
import 'package:material_ui/material_ui.dart';

import '../../utils/perform_route_observer.dart';
import '../settings_screen.dart';
import 'settings_search.dart';

/// The settings another page links to (#3128), each by the id of its
/// [settingsSearchIndex] entry.
enum SettingsLink {
  /// The Collection's ⋮ ▸ Row display….
  collectionCardFields('collection.cardFields'),

  /// "About calling history".
  callingHistory('program.requirePerformedForHistory'),

  /// The dance page's ⋮ ▸ Manage dialects….
  dialects('dialect.library'),

  /// Recently deleted's retention line.
  deletedItemsRetention('general.deletedItemsRetention'),

  /// The toolbar's Sync now, stopped on mobile data.
  syncOnlyOnWifi('deviceSync.wifiOnly');

  const SettingsLink(this.entryId);

  /// The [SettingsSearchEntry.id] this opens at.
  final String entryId;
}

/// Whether a page may show a link into Settings: not while a program or dance
/// is being performed. Like the app-wide shortcuts, nothing opens Settings
/// over Perform.
bool settingsLinksAllowed(BuildContext context) =>
    !PerformRouteObserver.performingOf(context);

/// Opens Settings on [navigator] as a page of its own, with [link]'s row
/// revealed as a Settings search result is, and completes when it closes.
/// Back returns to the page that opened it (on a phone, by way of Settings).
///
/// Takes the navigator, not a context, because most callers open it after a
/// menu, dialog or snackbar has closed. [dialectForm] is the dance type whose
/// dialects the Dialect section shows first.
Future<void> openSettingsAt(
  NavigatorState navigator,
  SettingsLink link, {
  DanceForm? dialectForm,
}) => navigator.push<void>(
  MaterialPageRoute<void>(
    builder: (_) => SettingsScreen(
      initialTarget: settingsSearchIndex.singleWhere(
        (entry) => entry.id == link.entryId,
      ),
      initialDialectForm: dialectForm,
    ),
  ),
);
