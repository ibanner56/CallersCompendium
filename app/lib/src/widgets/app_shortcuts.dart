/// The desktop keyboard map's app-wide intents and bindings (PLAT-7;
/// `docs/user/accessibility.md` "Using the keyboard").
///
/// The root `MaterialApp` binds the keys in [appShortcuts] and supplies the
/// app-wide actions. A screen that owns a command adds its own action nearer
/// the focus: the dance and program editors handle [SaveIntent], and nothing
/// else does, so Ctrl/Cmd-S does nothing outside an editor. Ctrl/Cmd-A works
/// the same way: only the Collection's list handles it. The macOS menu bar
/// (`AppMenuBar`) invokes the same intents, so a menu item and its key always
/// do the same thing.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../utils/perform_route_observer.dart';

/// Saves the open editor. Handled by the dance and program editors only.
class SaveIntent extends Intent {
  const SaveIntent();
}

/// Opens the new-dance editor in the Collection.
class NewDanceIntent extends Intent {
  const NewDanceIntent();
}

/// Starts a dance import in the Collection. Menu bar only: it has no key.
class ImportDancesIntent extends Intent {
  const ImportDancesIntent();
}

/// Focuses the search box of the tab that is showing (Collection, Glossary or
/// Settings), opens Find in the Guide, and opens global search everywhere
/// else; the routing is `AppShellState.focusSearch`. A page with a search of
/// its own that the shell does not host (a Settings pushed as a page, the guide
/// its About pushes) takes the key first, through a [PageSearchScope].
class FocusSearchIntent extends Intent {
  const FocusSearchIntent();
}

/// Selects every dance in the Collection's current results (N4, `FIND-8`;
/// `docs/design/bulk-selection.md` Q1). Bound here, but handled only by the
/// Collection's result list: the key does nothing when focus is anywhere else,
/// and never reaches a text field, where Ctrl/Cmd-A keeps selecting text.
class SelectAllDancesIntent extends Intent {
  const SelectAllDancesIntent();
}

/// Shows Settings.
class OpenSettingsIntent extends Intent {
  const OpenSettingsIntent();
}

/// Shows the User Guide. Menu bar only: it has no key.
class OpenGuideIntent extends Intent {
  const OpenGuideIntent();
}

/// Goes back one step: closes an open menu, sheet or dialog that a tap outside
/// would close, and otherwise leaves the current page as the system back
/// gesture does, so an editor with unsaved changes asks first. Bound to Esc and
/// Ctrl/Cmd-W, and sent by a mouse's Back button.
///
/// Perform binds Esc itself and never lets it through (`PerformEscapeIntent`),
/// so Esc never leaves Perform; it still closes a sheet or dialog Perform
/// opened, which reaches this intent first. Ctrl/Cmd-W
/// and mouse Back reach this intent there, and Perform's own guard asks
/// before it closes, as it does for the system back gesture.
class GoBackIntent extends Intent {
  const GoBackIntent();
}

/// The keys of the desktop keyboard map. Each command is bound to both Control
/// and Command, as `searchShortcuts` binds Ctrl-K and Cmd-K. In a macOS text
/// field, Ctrl-F and Ctrl-N keep their system meaning (move the cursor),
/// because Flutter's text-editing keys sit nearer the field; Cmd-F and Cmd-N
/// work there.
///
/// Esc replaces Flutter's default `DismissIntent` binding, and the root
/// [GoBackIntent] action passes a dismiss on to whatever is open; see
/// [GoBackIntent].
const Map<ShortcutActivator, Intent> appShortcuts = {
  SingleActivator(LogicalKeyboardKey.keyS, control: true): SaveIntent(),
  SingleActivator(LogicalKeyboardKey.keyS, meta: true): SaveIntent(),
  SingleActivator(LogicalKeyboardKey.keyN, control: true): NewDanceIntent(),
  SingleActivator(LogicalKeyboardKey.keyN, meta: true): NewDanceIntent(),
  SingleActivator(LogicalKeyboardKey.keyF, control: true): FocusSearchIntent(),
  SingleActivator(LogicalKeyboardKey.keyF, meta: true): FocusSearchIntent(),
  SingleActivator(LogicalKeyboardKey.keyA, control: true):
      SelectAllDancesIntent(),
  SingleActivator(LogicalKeyboardKey.keyA, meta: true): SelectAllDancesIntent(),
  SingleActivator(LogicalKeyboardKey.comma, control: true):
      OpenSettingsIntent(),
  SingleActivator(LogicalKeyboardKey.comma, meta: true): OpenSettingsIntent(),
  SingleActivator(LogicalKeyboardKey.escape): GoBackIntent(),
  SingleActivator(LogicalKeyboardKey.keyW, control: true): GoBackIntent(),
  SingleActivator(LogicalKeyboardKey.keyW, meta: true): GoBackIntent(),
};

/// Ctrl/Cmd-F on a page pushed outside the app shell that has a search of its
/// own: a Settings page opened from elsewhere, and the guide opened from its
/// About. Runs [onSearch] wherever the keyboard focus is on the page, its app
/// bar included, and while no control on it has the focus.
///
/// The app's own [FocusSearchIntent] action (`AppShellState.focusSearch`)
/// knows only the pages the shell hosts, and opens Quick search over any other.
/// This scope is an [Actions] for the intent around a [FocusScope] that holds
/// the page's focus when nothing on it does, so the key reaches the action from
/// anywhere on the page: a page's own route focus scope sits above anything
/// the page builds. The scope draws nothing, is not a tab stop, and says
/// nothing to a screen reader.
///
/// When [onSearch] returns false (a guide that did not load has no Find), the
/// key goes on to the app's action, as it would without this scope.
///
/// While a program or dance is being performed, the key does nothing, as the
/// app's own action does nothing then ([PerformRouteObserver.performingOf]).
/// No Perform path pushes such a page today; this keeps that so if one does.
/// An action of the page's own below this scope (a loaded guide's Find) takes
/// the key first, so it keeps the same guard itself.
///
/// It adds no key binding, so a text field's own keys still come first: in a
/// macOS text field, Ctrl-F still moves the cursor ([appShortcuts]).
class PageSearchScope extends StatelessWidget {
  const PageSearchScope({
    super.key,
    required this.onSearch,
    required this.child,
  });

  /// Runs the page's search; returns whether the page took the key.
  final bool Function() onSearch;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: {
        FocusSearchIntent: CallbackAction<FocusSearchIntent>(
          onInvoke: (intent) {
            if (PerformRouteObserver.performingOf(context)) return null;
            if (onSearch()) return null;
            // `context` is above this Actions: the app's action takes it.
            return Actions.maybeInvoke<FocusSearchIntent>(context, intent);
          },
        ),
      },
      child: FocusScope(autofocus: true, includeSemantics: false, child: child),
    );
  }
}
