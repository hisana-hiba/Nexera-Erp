import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/util/intake_photo_session.dart';
import '../../../ui/billing_pages.dart';
import '../../../ui/home_pages.dart';
import '../../../ui/kit.dart';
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
  late final List<Widget> _tabs = [
    _Tab(
      key: const ValueKey('tab-home'),
      navKey: _keys[0],
      root: const HomeDashboard(),
    ),
    SafeArea(
      key: const ValueKey('tab-service'),
      bottom: false,
      child: _Tab(navKey: _keys[1], root: const ServiceEntriesPage()),
    ),
    SafeArea(
      key: const ValueKey('tab-billing'),
      bottom: false,
      child: _Tab(navKey: _keys[2], root: const ServiceBillsPage()),
    ),
    SafeArea(
      key: const ValueKey('tab-more'),
      bottom: false,
      child: _Tab(navKey: _keys[3], root: const MorePage()),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _restoreIntakeCapture());
  }

  Future<void> _restoreIntakeCapture() async {
    final session = await IntakePhotoSession.load();
    if (!mounted) return;
    if (session == null) {
      return;
    }
    final screen = '${session['screen'] ?? ''}';
    if (screen == 'add_device') {
      final photos = await IntakePhotoSession.photosFromSession(session);
      if (!mounted) return;
      nexOpenFull(
        context,
        AddDevicePage(
          advance: '${session['advance'] ?? ''}',
          account: '${session['account'] ?? ''}',
          accountId: '${session['accountId'] ?? ''}',
          copies: int.tryParse('${session['copies'] ?? 1}') ?? 1,
          warranty: session['warranty'] == true,
          branchId: '${session['branchId'] ?? ''}',
          branchName: '${session['branchName'] ?? ''}',
          customerId: '${session['customerId'] ?? ''}',
          customerName: '${session['customerName'] ?? ''}',
          received: DateTime.tryParse('${session['received'] ?? ''}'),
          expectedReady: DateTime.tryParse('${session['expectedReady'] ?? ''}'),
          notes: '${session['notes'] ?? ''}',
          bookingId: '${session['bookingId'] ?? ''}',
          restore: {
            ...session,
            'photos': [
              for (final photo in photos) photo.toJson(),
            ],
          },
        ),
      );
      return;
    }
    if (screen == 'entry_overview') {
      nexOpenFull(
        context,
        EntryOverviewPage(
          entryId: '${session['entryId'] ?? ''}',
          code: '${session['code'] ?? ''}',
        ),
      );
    }
  }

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
        body: IndexedStack(index: _index, children: _tabs),
        bottomNavigationBar: _Dock(index: _index, onSelect: _select),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({super.key, required this.navKey, required this.root});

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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: MediaQuery.sizeOf(context).width < 340
                                ? 11
                                : 12,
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
