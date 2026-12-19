import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Lets the screen around a `FigureListEditor` see, and add, a line typed into
/// its free-text composer but not yet added with Enter (#419).
///
/// Such a line is not in the figure drafts or the dirty flag, so without this
/// a Save or Back would lose it without a word. The dance editor counts a
/// pending line as unsaved ([hasPendingLine]), has Save add it first
/// ([submitPendingLine]), and keeps it, as typed, in its autosave draft
/// ([pendingText]), from which a restore puts it back in the box still to be
/// added ([restorePendingLine]; #3120, F30). It is not in an undo entry.
class FreeTextComposerController extends ChangeNotifier {
  FreeTextComposerController({this.onPendingTextChanged});

  bool Function()? _submit;
  void Function(String line)? _restore;
  String? _lineToRestore;
  bool _hasPendingLine = false;
  String _pendingText = '';
  bool _disposed = false;

  /// Called whenever [pendingText] changes, possibly while the tree is being
  /// built, so it must not rebuild anything itself.
  final VoidCallback? onPendingTextChanged;

  /// Whether the composer is open and holds a line that is not blank, or a
  /// restored line is waiting for the composer to show it.
  bool get hasPendingLine => _hasPendingLine || _lineToRestore != null;

  /// The pending line as typed, or a restored line still waiting for the
  /// composer; empty when there is none.
  String get pendingText => _lineToRestore ?? _pendingText;

  /// Adds the pending line exactly as pressing Enter in the composer would.
  /// Returns `true` when no line is left pending afterwards, so the caller may
  /// go on; `false` when a line is still in the box.
  bool submitPendingLine() {
    final submit = _submit;
    if (!_hasPendingLine || submit == null) return true;
    return submit();
  }

  /// Called by the composer's editor when it starts serving this controller.
  /// [submit] adds the pending line and returns whether none is left;
  /// [restore] opens the composer holding a line, not yet added.
  void attach(bool Function() submit, {void Function(String line)? restore}) {
    _submit = submit;
    _restore = restore;
    final line = _lineToRestore;
    if (line != null && restore != null) {
      _lineToRestore = null;
      restore(line);
    }
  }

  /// Puts [line], from a restored draft, back in the composer as a line still
  /// to be added: it is not added as a figure (#3120, F30). Held until a
  /// composer attaches when none is serving this controller yet.
  void restorePendingLine(String line) {
    if (line.trim().isEmpty) return;
    final restore = _restore;
    if (restore != null) {
      restore(line);
    } else {
      _lineToRestore = line;
      onPendingTextChanged?.call();
    }
  }

  /// Called by the composer's editor when it stops serving this controller,
  /// with the [submit] it attached. A replacement editor attaches before the
  /// one it replaces is disposed, so a [submit] other than the attached one
  /// is ignored rather than disconnecting the replacement.
  void detach(bool Function() submit) {
    if (_submit != submit) return;
    _submit = null;
    _restore = null;
    updatePendingLine(false);
  }

  /// Called by the composer's editor whenever its box changes, with the
  /// box's [text] while [pending].
  void updatePendingLine(bool pending, {String text = ''}) {
    if (_disposed) return;
    final pendingText = pending ? text : '';
    if (pendingText != _pendingText) {
      _pendingText = pendingText;
      onPendingTextChanged?.call();
    }
    if (pending == _hasPendingLine) return;
    _hasPendingLine = pending;
    // The box can be cleared while the tree is being built (the composer
    // closes from `didUpdateWidget`), and a listener that rebuilds the screen
    // must not do that mid-build.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
