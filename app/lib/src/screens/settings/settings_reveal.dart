import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Brings a Settings row into view for a search result: opens each collapsed
/// group around it, outermost first, then scrolls the pane until the row's
/// title is on screen.
///
/// The row is found by its title, the text the search listed it under
/// (`SettingsSearchEntry.label`), and each group by the key of its
/// [ExpansionTile] (`SettingsSearchEntry.groups`). The panes build their rows
/// lazily, so a row far down the pane is not in the tree to be found: the pane
/// is scrolled from its top, most of a screenful a frame, until it is. Once
/// found, the row is kept in view until the pane stops moving, since a group
/// that was just opened is still growing.
///
/// Each step runs in a post-frame callback and asks for the next frame itself,
/// rather than awaiting [SchedulerBinding.endOfFrame]: that keeps the search
/// moving frame by frame wherever it was started from.
///
/// Gives up, completing with false, when [stillWanted] turns false (the user
/// typed again, or chose another result) or after [frameBudget] frames on one
/// step without finding what it looks for, which also covers a section still
/// loading. It never throws: a row it cannot reveal leaves the section open
/// where it is.
Future<bool> revealSettingsRow(
  GlobalKey pane, {
  required String label,
  List<String> groups = const [],
  required bool Function() stillWanted,
  int frameBudget = 240,
}) {
  final done = Completer<bool>();
  final scheduler = SchedulerBinding.instance;
  var step = 0; // The group being opened; groups.length means the row.
  var frames = 0;
  var fromTop = false;
  Element? row;
  double? lastPixels;

  void finish(bool revealed) {
    if (!done.isCompleted) done.complete(revealed);
  }

  late void Function() next;

  void tick(Duration _) {
    if (!stillWanted() || frames++ >= frameBudget) return finish(false);
    final root = pane.currentContext as Element?;
    if (root == null) return next();
    final position = _paneScrollable(root)?.position;

    // Keeping the found row in view while the pane settles.
    if (row != null) {
      if (!row!.mounted || position == null) return finish(row!.mounted);
      Scrollable.ensureVisible(row!, alignment: 0.2);
      if (position.pixels == lastPixels) return finish(true);
      lastPixels = position.pixels;
      return next();
    }

    if (step < groups.length) {
      final tile = _find(root, (e) => e.widget.key == ValueKey(groups[step]));
      if (tile != null) {
        final controller = _controllerOf(tile);
        if (controller == null) return finish(false);
        if (!controller.isExpanded) controller.expand();
        step++;
        frames = 0;
        return next();
      }
    } else {
      final found = _find(root, (e) => _isTitled(e, label));
      if (found != null) {
        row = found;
        frames = 0;
        return next();
      }
    }

    // Not built yet: scroll on, from the top, and round again at the end,
    // since a section that is still loading grows under the search.
    if (position != null && position.hasContentDimensions) {
      if (!fromTop) {
        position.jumpTo(position.minScrollExtent);
        fromTop = true;
      } else if (position.pixels >= position.maxScrollExtent) {
        fromTop = false;
      } else {
        position.jumpTo(
          math.min(
            position.pixels + position.viewportDimension * 0.8,
            position.maxScrollExtent,
          ),
        );
      }
    }
    next();
  }

  next = () {
    scheduler.addPostFrameCallback(tick, debugLabel: 'revealSettingsRow');
    scheduler.scheduleFrame();
  };
  next();
  return done.future;
}

/// Whether [element] is a [Text] that reads exactly [label].
bool _isTitled(Element element, String label) {
  final widget = element.widget;
  if (widget is! Text) return false;
  return (widget.data ?? widget.textSpan?.toPlainText()) == label;
}

/// The controller of the [Expansible] that [tile] (an [ExpansionTile]) builds:
/// the first [Expansible] below it, read from that widget's own child so an
/// enclosing group's controller is never taken by mistake.
ExpansibleController? _controllerOf(Element tile) {
  ExpansibleController? found;
  void visit(Element element) {
    if (found != null) return;
    if (element.widget is Expansible) {
      element.visitChildElements((child) {
        found ??= ExpansibleController.maybeOf(child);
      });
      return;
    }
    element.visitChildElements(visit);
  }

  visit(tile);
  return found;
}

/// The first element under [root], in tree order, that [test] accepts.
Element? _find(Element root, bool Function(Element) test) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (test(element)) {
      found = element;
      return;
    }
    element.visitChildElements(visit);
  }

  root.visitChildElements(visit);
  return found;
}

/// The pane's own vertical scroll view: the first vertical [Scrollable] under
/// [root] in tree order (a text field's is horizontal, and comes later).
ScrollableState? _paneScrollable(Element root) {
  final element = _find(root, (element) {
    if (element is! StatefulElement) return false;
    final state = element.state;
    return state is ScrollableState &&
        axisDirectionToAxis(state.axisDirection) == Axis.vertical;
  });
  return (element as StatefulElement?)?.state as ScrollableState?;
}
