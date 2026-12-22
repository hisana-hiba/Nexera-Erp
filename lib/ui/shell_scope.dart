import 'package:flutter/material.dart';

class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.index,
    required this.select,
    required super.child,
  });

  final int index;
  final ValueChanged<int> select;

  static ShellScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ShellScope>();
    assert(scope != null, 'ShellScope is missing');
    return scope!;
  }

  @override
  bool updateShouldNotify(ShellScope oldWidget) => index != oldWidget.index;
}
