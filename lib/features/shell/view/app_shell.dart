import 'package:flutter/material.dart';

import '../../../ui/app_icons.dart';
import 'package:flutter/services.dart';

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
    _Tab(
      key: const ValueKey('tab-service'),
      navKey: _keys[1],
      root: const ServiceEntriesPage(),
    ),
    _Tab(
      key: const ValueKey('tab-billing'),
      navKey: _keys[2],
      root: const ServiceBillsPage(),
    ),
    _Tab(
      key: const ValueKey('tab-more'),
      navKey: _keys[3],
      root: const MorePage(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _restoreIntakeCapture(),
    );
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
            'photos': [for (final photo in photos) photo.toJson()],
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
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: AppColors.bg,
          body: IndexedStack(index: _index, children: _tabs),
          bottomNavigationBar: _Dock(index: _index, onSelect: _select),
        ),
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
    (NexIcons.homeOutlined, NexIcons.homeRounded, 'Home'),
    (NexIcons.buildOutlined, NexIcons.buildRounded, 'Service'),
    (NexIcons.receiptLongOutlined, NexIcons.receiptLongRounded, 'Billing'),
    (NexIcons.gridViewOutlined, NexIcons.gridViewRounded, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.bg,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.line),
                boxShadow: AppShadows.raised,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(child: _item(context, i)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i) {
    final on = index == i;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: () => onSelect(i),
        borderRadius: BorderRadius.circular(23),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            gradient: on
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.deep, AppColors.primary],
                  )
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                on ? _items[i].$2 : _items[i].$1,
                size: 23,
                color: on ? AppColors.accent : AppColors.muted,
              ),
              const SizedBox(height: 4),
              Text(
                _items[i].$3,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: on ? Colors.white : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
