import 'package:flutter/widgets.dart';

/// Marks an item of a list that [keepAcrossLayouts] keeps, with its state,
/// when the list's items are laid out again under a different parent. Builds
/// [child] as it is.
class KeptSection extends StatelessWidget {
  const KeptSection({super.key, required this.name, required this.child});

  /// Names the section among those its page keeps; unique on the page.
  final String name;

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// [items], with each [KeptSection]'s child given a [GlobalKey] from [keys]
/// named by the section's name, so that when the same items are laid out
/// again under a different parent (a page moving between one column and two,
/// #2231) Flutter moves the section, with its state (an open figure, what is
/// typed in it, the focus), rather than building it again. Other items are
/// left as they are.
///
/// Each item keeps the key it had, and stays an item of its own: the
/// [GlobalKey] sits one level inside, so a list's laziness, and where it keeps
/// its items when one is inserted above them, are as before. [keys] belongs
/// to the caller's `State`, so a key lives as long as the page.
List<Widget> keepAcrossLayouts(
  Map<String, GlobalKey> keys,
  List<Widget> items,
) => [
  for (final item in items)
    if (item is KeptSection)
      KeyedSubtree(
        key: item.child.key,
        child: KeyedSubtree(
          key: keys.putIfAbsent(
            item.name,
            () => GlobalKey(debugLabel: item.name),
          ),
          child: item.child,
        ),
      )
    else
      item,
];
