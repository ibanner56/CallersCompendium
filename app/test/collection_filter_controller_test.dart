import 'dart:async';

import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'only an authorized request is published, once, with no queued taps',
    () async {
      final controller = CollectionFilterController();
      addTearDown(controller.dispose);
      final decision = Completer<bool>();
      controller.setNavigationGuard(() => decision.future);
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.filterByTag('first');
      controller.filterByTag('second');
      expect(controller.pending, isNull);
      decision.complete(true);
      await pumpEventQueue();
      expect(controller.pending?.tagId, 'first');
      expect(notifications, 1);
    },
  );

  test(
    'cancelled requests never replay, and a fresh tap can succeed',
    () async {
      final controller = CollectionFilterController();
      addTearDown(controller.dispose);
      final decision = Completer<bool>();
      controller.setNavigationGuard(() => decision.future);
      controller.filterByTag('cancelled');
      decision.complete(false);
      await pumpEventQueue();
      expect(controller.pending, isNull);
      controller.setNavigationGuard(() async => true);
      controller.filterByTag('fresh');
      await pumpEventQueue();
      expect(controller.pending?.tagId, 'fresh');
      expect(controller.pending?.seq, 1);
    },
  );

  test(
    'replacing the shell invalidates its outstanding authorization',
    () async {
      final controller = CollectionFilterController();
      addTearDown(controller.dispose);
      final decision = Completer<bool>();
      controller.setNavigationGuard(() => decision.future);
      controller.filterByTag('stale');
      controller.setNavigationGuard(null);
      decision.complete(true);
      await pumpEventQueue();
      expect(controller.pending, isNull);
      controller.filterByTag('fresh');
      expect(controller.pending?.tagId, 'fresh');
    },
  );

  test(
    'disposing the controller invalidates an asynchronous decision',
    () async {
      final controller = CollectionFilterController();
      final decision = Completer<bool>();
      controller.setNavigationGuard(() => decision.future);
      controller.filterByTag('stale');
      controller.dispose();
      decision.complete(true);
      await pumpEventQueue();
      expect(controller.pending, isNull);
    },
  );
}
