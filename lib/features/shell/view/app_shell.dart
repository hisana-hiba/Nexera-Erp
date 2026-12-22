import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../ui/billing_pages.dart';
import '../../../ui/home_pages.dart';
import '../../../ui/service_pages.dart';
import '../../../ui/shell_scope.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  var _index = 0;
  final _keys = List.generate(4, (_) => GlobalKey<NavigatorState>());

  void _select(int index) {
    if (index == _index) {
      _keys[index].currentState?.popUntil((route) => route.isFirst);
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return ShellScope(
      index: _index,
      select: _select,
      child: Scaffold(
        backgroundColor: _index == 0 ? AppColors.primary : AppColors.bg,
        body: IndexedStack(
          index: _index,
          children: [
            _Tab(navKey: _keys[0], root: const HomeDashboard()),
            SafeArea(
                bottom: false,
                child:
                    _Tab(navKey: _keys[1], root: const ServiceEntriesPage())),
            SafeArea(
                bottom: false,
                child: _Tab(navKey: _keys[2], root: const ServiceBillsPage())),
            SafeArea(
                bottom: false,
                child: _Tab(navKey: _keys[3], root: const MorePage())),
          ],
        ),
        bottomNavigationBar: _Dock(index: _index, onSelect: _select),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.navKey, required this.root});

  final GlobalKey<NavigatorState> navKey;
  final Widget root;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navKey,
      onGenerateRoute: (settings) =>
          MaterialPageRoute<void>(builder: (_) => root),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.build_outlined, Icons.build, 'Service'),
    (Icons.receipt_long_outlined, Icons.receipt_long, 'Billing'),
    (Icons.more_horiz, Icons.more_horiz, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          index == i ? _items[i].$2 : _items[i].$1,
                          color:
                              index == i ? AppColors.primary : AppColors.muted,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _items[i].$3,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: index == i
                                ? AppColors.primary
                                : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
