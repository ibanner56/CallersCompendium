import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Brings a Settings row into view for a search result: opens each collapsed
/// group around it, outermost first, then scrolls the pane until the row is on
/// screen.
///
/// The row is found by the widget keyed [rowKey] when there is one, else by
/// its title, the text the search listed it under (`SettingsSearchEntry.label`);
/// each group is found by the key of its [ExpansionTile]
/// (`SettingsSearchEntry.groups`). The panes build their rows lazily, so a row
/// far down the pane is not in the tree to be found: the pane is scrolled from
/// its top, most of a screenful a frame, until it is. A group it opens is
/// left to finish growing before anything inside it is looked for. Once
/// found, the row is
/// kept in view until neither it nor the pane has moved for a frame, since a
/// group that was just opened is still growing.
///
/// Each step runs in a post-frame callback and asks for the next frame itself,
/// rather than awaiting [SchedulerBinding.endOfFrame]: that keeps the search
/// moving frame by frame wherever it was started from.
///
/// Stops, completing with false, when [stillWanted] turns false (the user
/// typed again, or chose another result), at the user's next press, wheel or
/// trackpad scroll, or key, or when the pane goes away (a section page
/// popped). After [frameBudget] frames on one step without finding what it
/// looks for, which also covers a section still loading, it gives up and
/// scrolls the pane back to where it started; a group it opened stays open.
/// It never throws.
Future<bool> revealSettingsRow(
  GlobalKey pane, {
  required String label,
  String? rowKey,
  List<String> groups = const [],
  required bool Function() stillWanted,
  int frameBudget = 240,
}) {
  final done = Completer<bool>();
  final scheduler = SchedulerBinding.instance;
  var step = 0; // The group being opened; groups.length means the row.
  var frames = 0;
  var fromTop = false;
  var paneSeen = false;
  double? startPixels;
  Element? row;
  Element? opening; // A group opened here, still growing.
  double? openingHeight;
  var rowFound = false;
  (double, double)? lastRest;
  var interrupted = false;

  // Anything the user does next is theirs to finish: a press (a tap, a drag,
  // the scrollbar, Back), a wheel or trackpad scroll, a key. The pane's own
  // moves are not watched, since a list correcting its length or springing
  // back into range moves it with nobody's input.
  void onPointer(PointerEvent event) {
    if (event is PointerDownEvent ||
        event is PointerSignalEvent ||
        event is PointerPanZoomStartEvent) {
      interrupted = true;
    }
  }

  bool onKey(KeyEvent event) {
    if (event is KeyDownEvent) interrupted = true;
    return false;
  }

  GestureBinding.instance.pointerRouter.addGlobalRoute(onPointer);
  HardwareKeyboard.instance.addHandler(onKey);

  bool isRow(Element element) => rowKey == null
      ? _isTitled(element, label)
      : element.widget.key == ValueKey(rowKey);

  void finish(bool revealed) {
    if (done.isCompleted) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(onPointer);
    HardwareKeyboard.instance.removeHandler(onKey);
    done.complete(revealed);
  }

  void giveUp(ScrollPosition? position) {
    final start = startPixels;
    if (position != null && start != null && position.hasContentDimensions) {
      position.jumpTo(
        start.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
    finish(false);
  }

  late void Function() next;

  void tick(Duration _) {
    if (!stillWanted() || interrupted) return finish(false);
    final root = pane.currentContext as Element?;
    if (root == null) {
      // Not built yet, or gone: a pushed section page that was popped.
      if (paneSeen || frames++ >= frameBudget) return finish(false);
      return next();
    }
    paneSeen = true;
    final position = _paneScrollable(root)?.position;
    if (position != null && position.hasContentDimensions) {
      startPixels ??= position.pixels;
    }
    if (frames++ >= frameBudget) {
      return row != null ? finish(true) : giveUp(position);
    }

    // Waiting for a group opened here to finish growing: until it has, its
    // rows sit far from where they will rest (the body is centred while it
    // grows), and scrolling to one can carry the group out of the built range,
    // which closes it again.
    if (opening != null) {
      final box = opening!.mounted ? opening!.renderObject : null;
      final height = box is RenderBox && box.hasSize ? box.size.height : null;
      if (height != null && height != openingHeight) {
        openingHeight = height;
        return next();
      }
      opening = null;
      frames = 0;
    }

    // Keeping the found row in view while the pane settles.
    if (row != null) {
      if (!row!.mounted) {
        // A group that has just started opening rebuilds its rows: look for
        // the row again, on the same budget.
        row = null;
        lastRest = null;
        return next();
      }
      final box = row!.renderObject;
      if (box is! RenderBox || position == null) return finish(false);
      final target = row!;
      Scrollable.ensureVisible(target, alignment: 0.2);
      final rest = (position.pixels, box.localToGlobal(Offset.zero).dy);
      if (rest == lastRest) return finish(true);
      lastRest = rest;
      return next();
    }

    if (step < groups.length) {
      final tile = _find(root, (e) => e.widget.key == ValueKey(groups[step]));
      if (tile != null) {
        final controller = _controllerOf(tile);
        if (controller == null) return giveUp(position);
        if (!controller.isExpanded) {
          controller.expand();
          opening = tile;
          openingHeight = null;
        }
        step++;
        frames = 0;
        return next();
      }
    } else {
      final found = _find(root, isRow);
      if (found != null) {
        row = found;
        if (!rowFound) frames = 0;
        rowFound = true;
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
