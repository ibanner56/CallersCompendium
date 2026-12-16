import 'dart:async';

import 'package:flutter/widgets.dart';

/// A page's Back handler that shell navigation can also await.
///
/// `Navigator.maybePop` invokes a PopScope callback without awaiting its
/// discard dialog or draft cleanup. Registering the same callback by route
/// lets tag navigation continue only after the editor has actually left.
class AwaitablePopScope extends StatefulWidget {
  const AwaitablePopScope({
    super.key,
    required this.canPop,
    required this.onPopInvokedWithResult,
    required this.child,
  });

  final bool canPop;
  final Future<void> Function(bool didPop, Object? result)
  onPopInvokedWithResult;
  final Widget child;

  static final _handlers = Expando<Future<void> Function()>();

  /// Null means this route has no awaitable handler; false means it stayed.
  static Future<bool>? requestPop(Route<dynamic> route) {
    final handler = _handlers[route];
    return handler?.call().then((_) => !route.isActive);
  }

  @override
  State<AwaitablePopScope> createState() => _AwaitablePopScopeState();
}

class _AwaitablePopScopeState extends State<AwaitablePopScope> {
  ModalRoute<dynamic>? _route;
  Future<void>? _pending;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _route)) return;
    if (_route != null) AwaitablePopScope._handlers[_route!] = null;
    _route = route;
    if (route != null) AwaitablePopScope._handlers[route] = _requestPop;
  }

  Future<void> _requestPop() {
    if (!mounted) return Future.value();
    return _pending ??= _runPop();
  }

  Future<void> _runPop() async {
    try {
      await widget.onPopInvokedWithResult(false, null);
    } finally {
      _pending = null;
    }
  }

  @override
  void dispose() {
    if (_route != null) AwaitablePopScope._handlers[_route!] = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: widget.canPop,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) {
        unawaited(widget.onPopInvokedWithResult(didPop, result));
      } else {
        unawaited(_requestPop());
      }
    },
    child: widget.child,
  );
}
