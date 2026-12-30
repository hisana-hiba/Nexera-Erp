import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';

import '../core/layout/responsive.dart';
import '../core/model/entities.dart';
import '../core/model/permissions.dart';
import '../core/repository/erp_repository.dart';
import '../core/util/format.dart';
import '../core/session/session_view_model.dart';
import '../features/auth/model/login_state.dart';
import '../core/theme/app_theme.dart';
import 'booking_pages.dart';
import 'cash_pages.dart';
import 'job_pages.dart';
import 'kit.dart';
import 'qc_pages.dart';
import 'repair_pages.dart';
import 'request_pages.dart';
import 'return_pages.dart';
import 'service_pages.dart';
import 'settings_pages.dart';
import 'shell_scope.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  var _branch = '';
  var _branches = <String>[];
  var _unread = 0;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final session = context.read<SessionViewModel>();
      final branches = await repo.branches();
      final unread = await repo.unreadCount();
      await loadTechJobs(repo, branchId: session.branchId);
      if (!mounted) return;
      setState(() {
        _branches = [for (final branch in branches) branch.name];
        if (_branch.isNotEmpty && !_branches.contains(_branch)) _branch = '';
        _unread = unread;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            _HomeHeader(
              branch: _branch.isEmpty ? 'All branches' : _branch,
              unread: _unread,
              name: _firstName(
                context.watch<SessionViewModel>().user?.name ?? '',
              ),
              onBranch: () => nexPick(
                context,
                title: 'Branch',
                options: _branches.isEmpty
                    ? const ['No branches']
                    : ['All branches', ..._branches],
                onPick: (value) => setState(
                  () => _branch = value == 'All branches' ? '' : value,
                ),
              ),
              onNotifications: () =>
                  nexOpen(context, const NotificationsPage()),
              onProfile: () => nexOpenFull(context, const ProfilePage()),
            ),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    top: -8,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(32),
                      ),
                      child: ColoredBox(
                        color: Colors.white,
                        child: NexResponsiveBody(
                          child: _HomeBody(
                            branch: _branch,
                            loading: _loading,
                            onRefresh: _load,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -28,
                    left: NexLayout.gutter(context),
                    right: NexLayout.gutter(context),
                    child: _ActionRow(
                      onNew: () {
                        final canCreate =
                            context.read<SessionViewModel>().user?.can(
                                      Perm.entryCreate,
                                    ) ??
                                false;
                        if (!canCreate) {
                          nexToast(
                            context,
                            'You do not have permission to create a service entry.',
                          );
                          return;
                        }
                        nexOpenFull(context, const NewEntryPage());
                      },
                      onScan: () => openDeviceScan(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TechJob? _dueJob(String branch) {
  for (final job in techJobs) {
    if (job.buckets.contains('Due today') &&
        (branch.isEmpty || job.branch == branch)) return job;
  }
  return null;
}

String _firstName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return 'there';
  return parts.first;
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({
    required this.branch,
    required this.loading,
    required this.onRefresh,
  });

  final String branch;
  final bool loading;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return NexRefresh(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          NexLayout.gutter(context),
          58,
          NexLayout.gutter(context),
          24,
        ),
        children: [
          const Text(
            'My work',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 14),
          _WorkGrid(branch: branch),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Due next',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              InkWell(
                onTap: () =>
                    nexOpen(context, const MyJobsPage(bucket: 'Due today')),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'View all',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _DueCard(
            loading: loading,
            job: _dueJob(branch),
            onTap: () {
              final due = _dueJob(branch);
              if (due == null) return;
              openTechJob(context, due);
            },
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.branch,
    required this.name,
    required this.unread,
    required this.onBranch,
    required this.onNotifications,
    required this.onProfile,
  });

  final String branch;
  final String name;
  final int unread;
  final VoidCallback onBranch;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.primary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            NexLayout.gutter(context) + 4,
            8,
            NexLayout.gutter(context),
            48,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const NexLogo(size: 22, color: Colors.white),
                  const Spacer(),
                  _NotifyButton(onTap: onNotifications, count: unread),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: onProfile,
                    customBorder: const CircleBorder(),
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFFFE8EF),
                      child: Text(
                        _initials(name),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 340;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Good morning,',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: compact ? 26 : 32,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                                letterSpacing: -0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.46,
                        ),
                        child: _BranchChip(label: branch, onTap: onBranch),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first.substring(0, 1)}${parts[1].substring(0, 1)}'
      .toUpperCase();
}

class _NotifyButton extends StatelessWidget {
  const _NotifyButton({required this.onTap, required this.count});

  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 40,
        height: 40,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
              size: 26,
            ),
            if (count > 0)
              Positioned(
                top: 4,
                right: 2,
                child: Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    count > 9 ? '9+' : '$count',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BranchChip extends StatelessWidget {
  const _BranchChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Colors.white,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.onNew, required this.onScan});

  final VoidCallback onNew;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _DashButton(
            label: 'New entry',
            icon: Icons.add,
            filled: true,
            onPressed: onNew,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _DashButton(
            label: 'Scan device',
            icon: Icons.qr_code_scanner_rounded,
            filled: false,
            onPressed: onScan,
          ),
        ),
      ],
    );
  }
}

class _DashButton extends StatelessWidget {
  const _DashButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final foreground = AppColors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: filled ? 0.16 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: filled ? Colors.white : const Color(0xFFFFF7F9),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: filled
                  ? null
                  : Border.all(color: const Color(0xFFF4B8C8), width: 1.4),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: foreground, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkGrid extends StatelessWidget {
  const _WorkGrid({required this.branch});

  final String branch;

  @override
  Widget build(BuildContext context) {
    String count(String bucket) => '${techCount(bucket, branch)}';
    void open(String bucket) =>
        nexOpen(context, MyWorkPage(bucket: bucket, branch: branch));
    Widget row(_Stat left, _Stat right) {
      return SizedBox(
        height: 76,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        ),
      );
    }

    return Column(
      children: [
        row(
          _Stat(
            count('Incoming'),
            'Incoming',
            Icons.inbox_outlined,
            const Color(0xFF3B82F6),
            const Color(0xFFE8F1FF),
            () => open('Incoming'),
          ),
          _Stat(
            count('Active'),
            'Active',
            Icons.build_outlined,
            const Color(0xFF16A34A),
            const Color(0xFFE7F8EE),
            () => open('Active'),
          ),
        ),
        const SizedBox(height: 12),
        row(
          _Stat(
            count('Due today'),
            'Due today',
            Icons.calendar_today_outlined,
            const Color(0xFFD97706),
            const Color(0xFFFFF4DE),
            () => open('Due today'),
          ),
          _Stat(
            count('Waiting for spare'),
            'Waiting for spares',
            Icons.inventory_2_outlined,
            const Color(0xFF0284C7),
            const Color(0xFFE0F4FE),
            () => open('Waiting for spare'),
          ),
        ),
        const SizedBox(height: 12),
        row(
          _Stat(
            count('Overdue'),
            'Overdue',
            Icons.warning_amber_outlined,
            const Color(0xFFE11D48),
            const Color(0xFFFFE8EE),
            () => open('Overdue'),
          ),
          _Stat(
            count('Completed'),
            'Completed',
            Icons.check_circle_outline,
            const Color(0xFF16A34A),
            const Color(0xFFE7F8EE),
            () => open('Completed'),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(
    this.count,
    this.label,
    this.icon,
    this.foreground,
    this.background,
    this.onTap,
  );

  final String count;
  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = constraints.maxWidth < 150;
        return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6E8EE)),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tight ? 8 : 12,
              vertical: 10,
            ),
            child: Row(
              children: [
                Icon(icon, size: tight ? 18 : 22, color: AppColors.ink),
                SizedBox(width: tight ? 6 : 10),
                Container(width: 1, height: 36, color: const Color(0xFFE6E8EE)),
                SizedBox(width: tight ? 6 : 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        count,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
        );
      },
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard({
    required this.onTap,
    required this.job,
    required this.loading,
  });

  final VoidCallback onTap;
  final TechJob? job;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0F1F5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF171A21).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1F26),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        loading ? '…' : (job == null ? '—' : 'Due'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loading
                            ? 'Loading jobs'
                            : (job?.device ?? 'Nothing due today'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        job == null ? '' : '${job!.code} · ${job!.customer}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        job?.complaint ?? '',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (job != null)
                  Flexible(child: NexPill(job!.stage, tone: NexTone.blue)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MyWorkPage extends StatefulWidget {
  const MyWorkPage({super.key, this.bucket = 'Active', this.branch = ''});

  final String bucket;
  final String branch;

  @override
  State<MyWorkPage> createState() => _MyWorkPageState();
}

class _MyWorkPageState extends State<MyWorkPage> {
  late String _bucket = widget.bucket;
  late String _branch = widget.branch;
  var _branches = <String>[];
  var _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<ErpRepository>();
    final branchId = context.read<SessionViewModel>().branchId;
    try {
      final branches = await repo.branches();
      await loadTechJobs(repo, branchId: branchId);
      if (!mounted) return;
      setState(() {
        _branches = [for (final branch in branches) branch.name];
        if (_branch.isNotEmpty && !_branches.contains(_branch)) _branch = '';
      });
    } catch (_) {}
  }

  static const _buckets = [
    ('Incoming', NexTone.blue, Icons.download_outlined),
    ('Active', NexTone.green, Icons.build_outlined),
    ('Due today', NexTone.amber, Icons.calendar_today_outlined),
    ('Overdue', NexTone.red, Icons.error_outline),
    ('Waiting for spare', NexTone.blue, Icons.inventory_2_outlined),
    ('Completed', NexTone.green, Icons.check_circle_outline),
  ];

  void _open(TechJob job) => openTechJob(context, job);

  @override
  Widget build(BuildContext context) {
    final jobs = [
      for (final job in techJobs)
        if ((_branch.isEmpty || job.branch == _branch) &&
            job.buckets.contains(_bucket) &&
            job.matches(_query))
          job,
    ];
    return NexScaffold(
      title: 'My work',
      onRefresh: _load,
      actions: const [
        Padding(padding: EdgeInsets.only(right: 12), child: NexLogo(size: 16)),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 360;
              final greeting = Text(
                'Hi, ${_firstName(context.watch<SessionViewModel>().user?.name ?? '')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: stacked ? 22 : 26,
                  fontWeight: FontWeight.w800,
                ),
              );
              final branchSelect = NexSelect(
                value: _branch.isEmpty ? 'All branches' : _branch,
                icon: Icons.location_on_outlined,
                onTap: () => nexPick(
                  context,
                  title: 'Branch',
                  options: _branches.isEmpty
                      ? const ['All branches']
                      : ['All branches', ..._branches],
                  onPick: (value) => setState(
                    () => _branch = value == 'All branches' ? '' : value,
                  ),
                ),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: greeting),
                        IconButton(
                          onPressed: () =>
                              nexOpen(context, const NotificationsPage()),
                          icon: const Icon(Icons.notifications_none),
                        ),
                      ],
                    ),
                    branchSelect,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: greeting),
                  IconButton(
                    onPressed: () =>
                        nexOpen(context, const NotificationsPage()),
                    icon: const Icon(Icons.notifications_none),
                  ),
                  SizedBox(
                    width: constraints.maxWidth < 420 ? 132 : 150,
                    child: branchSelect,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in _buckets)
                _Mini(
                  item.$1 == 'Waiting for spare'
                      ? 'Waiting for spares'
                      : item.$1,
                  '${techCount(item.$1, _branch)}',
                  item.$2,
                  item.$3,
                  selected: _bucket == item.$1,
                  onTap: () => setState(() => _bucket = item.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          NexSearch(
            hint: 'Find an assigned device',
            onChanged: (value) => setState(() => _query = value),
            trailing: IconButton(
              onPressed: () => openDeviceScan(context),
              icon: const Icon(Icons.qr_code_scanner, size: 20),
            ),
          ),
          const SizedBox(height: 16),
          NexSectionTitle(_bucket),
          const SizedBox(height: 8),
                    if (jobs.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'No devices in this queue.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          for (final job in jobs) ...[
            NexCard(
              onTap: () => _open(job),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.devices_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${job.code} · ${job.device}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Flexible(
                        child: NexPill(
                          job.stage,
                          tone: job.waiting
                              ? NexTone.amber
                              : job.stage == 'Delivered'
                                  ? NexTone.green
                                  : NexTone.blue,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 32, top: 4),
                    child: Text(
                      '${job.customer} · ${job.complaint}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 32, top: 2, bottom: 8),
                    child: Text(
                      job.ready,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Text(
                    job.incoming ? 'Review assignment  ›' : 'Open device  ›',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(
    this.label,
    this.count,
    this.tone,
    this.icon, {
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String count;
  final NexTone tone;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return SizedBox(
      width: (width - 8) / 2,
      child: NexCard(
        onTap: onTap,
        borderColor: selected ? AppColors.primary : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            NexPill(count, tone: tone),
          ],
        ),
      ),
        );
      },
    );
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  var _tab = 0;
  var _loading = true;
  String? _error;
  List<AppNotification> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await context.read<ErpRepository>().notifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '';
      });
    }
  }

  Future<void> _markAll() async {
    try {
      await context.read<ErpRepository>().markAllRead();
      await _load();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '');
    }
  }

  List<AppNotification> get _visible {
    if (_tab == 0) return _items;
    return _items.where((item) => item.unread).toList();
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((item) => item.unread).length;
    return NexScaffold(
      title: 'Notifications',
      onRefresh: _load,
      actions: [
        TextButton(
          onPressed: _markAll,
          child: Text(
            MediaQuery.sizeOf(context).width < 380 ? 'Mark all' : 'Mark all read',
          ),
        ),
      ],
      footer: NexButton('Mark all read', onPressed: _markAll),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexTabs(
            tabs: ['All', 'Unread ($unread)'],
            index: _tab,
            onChanged: (value) => setState(() => _tab = value),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(
              _error!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (_visible.isEmpty)
            const Text(
              'No notifications.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            for (final item in _visible)
              _Note(
                Icons.notifications_none,
                item.title,
                item.message,
                timeAgo(item.createdAt),
                item.unread ? NexTone.pink : NexTone.blue,
                unread: item.unread,
                onOpen: () async {
                  await context.read<ErpRepository>().markRead(item.id);
                  await _load();
                },
                onRead: () async {
                  await context.read<ErpRepository>().markRead(item.id);
                  await _load();
                },
              ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(
    this.icon,
    this.title,
    this.subtitle,
    this.time,
    this.tone, {
    this.unread = false,
    this.onOpen,
    this.onRead,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String time;
  final NexTone tone;
  final bool unread;
  final VoidCallback? onOpen;
  final VoidCallback? onRead;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: onOpen,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            if (unread)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            CircleAvatar(
              backgroundColor: colors.bg,
              child: Icon(icon, color: colors.fg, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: Text(
                time,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: unread ? onRead : onOpen,
              icon: Icon(
                unread ? Icons.mark_email_unread_outlined : Icons.chevron_right,
                size: 18,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  var _tick = 0;

  Future<void> _refresh() async {
    await context.read<SessionViewModel>().refreshUser();
    if (mounted) setState(() => _tick++);
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'My profile',
      onRefresh: _refresh,
      footer: NexButton(
        'Sign out',
        icon: Icons.logout,
        outline: true,
        onPressed: () => context.read<SessionViewModel>().signOut(),
      ),
      body: Column(
        children: [
          NexCard(
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Color(0xFF1F2937),
                  child: Icon(Icons.person, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.watch<SessionViewModel>().user?.name ?? 'Account',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        context.watch<SessionViewModel>().user?.role ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Account details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                _Pair(
                  Icons.location_on_outlined,
                  'Workspace',
                  workspaceLabel(context.watch<SessionViewModel>().domain),
                ),
                _Pair(
                  Icons.badge_outlined,
                  'Staff ID',
                  context.watch<SessionViewModel>().user?.employeeCode ?? '',
                ),
                _Pair(
                  Icons.mail_outline,
                  'Email',
                  context.watch<SessionViewModel>().user?.email ?? '',
                ),
                _Pair(
                  Icons.phone_outlined,
                  'Mobile',
                  context.watch<SessionViewModel>().user?.phone ?? '',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Branches(key: ValueKey(_tick)),
          const SizedBox(height: 12),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Access',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                NexMenuTile(
                  icon: Icons.assignment_outlined,
                  title: 'Assigned jobs',
                  onTap: () => nexOpen(context, const MyJobsPage()),
                ),
                NexMenuTile(
                  icon: Icons.notes_outlined,
                  title: 'Repair notes',
                  onTap: () => nexOpen(context, const RepairNotesPage()),
                ),
                NexMenuTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'Spare requests',
                  showDivider: false,
                  onTap: () => nexOpen(context, const RequestsPage()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const NexInfo('Access is managed by your administrator.'),
        ],
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Branches extends StatefulWidget {
  const _Branches({super.key});

  @override
  State<_Branches> createState() => _BranchesState();
}

class _BranchesState extends State<_Branches> {
  List<Branch> _branches = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await context.read<ErpRepository>().branches();
      if (!mounted) return;
      setState(() => _branches = rows);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final active = context.watch<SessionViewModel>().branchId;
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Accessible branches',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (_branches.isEmpty)
            const Text(
              'No branches for this account.',
              style: TextStyle(color: AppColors.muted),
            )
          else
            for (var index = 0; index < _branches.length; index++) ...[
              if (index > 0) const Divider(height: 20),
              Row(
                children: [
                  const Icon(Icons.storefront_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _branches[index].name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (active == _branches[index].id ||
                      (active == null && index == 0))
                    const NexPill(
                      'Active',
                      tone: NexTone.green,
                      icon: Icons.check,
                    )
                  else
                    NexLink(
                      'Switch',
                      onTap: () {
                        context.read<SessionViewModel>().setBranch(
                              _branches[index].id,
                            );
                        nexToast(
                          context,
                          'Switched to ${_branches[index].name}.',
                        );
                      },
                    ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    bool can(String permission) => user?.can(permission) ?? false;
    bool canAny(List<String> permissions) => user?.canAny(permissions) ?? false;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: NexResponsiveBody(
        child: NexRefresh(
        onRefresh: () => context.read<SessionViewModel>().refreshUser(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            NexLayout.gutter(context),
            12,
            NexLayout.gutter(context),
            24,
          ),
          children: [
            const Text(
              'More',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            NexCard(
              onTap: () => nexOpenFull(context, const ProfilePage()),
              child: Row(
                children: [
                  NexAvatar(_initials(user?.name ?? '')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Account',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          user?.role ?? '',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: AppColors.muted),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _Group('Service tools', [
              if (canAny(const [Perm.jobRead, Perm.repair, Perm.entryRead]))
                _Item(
                  Icons.assignment_outlined,
                  'My jobs',
                  () => nexOpen(context, const MyJobsPage()),
                ),
              if (can(Perm.customerRead))
                _Item(
                  Icons.groups_outlined,
                  'Customers',
                  () => nexOpenFull(context, const SelectCustomerPage()),
                ),
              if (canAny(const [
                Perm.spareRead,
                Perm.complaintRead,
                Perm.spareReview,
                Perm.complaintReview,
              ]))
                _Item(
                  Icons.description_outlined,
                  'Requests',
                  () => nexOpen(context, const RequestsPage()),
                ),
              if (can(Perm.qcRead))
                _Item(
                  Icons.verified_user_outlined,
                  'Quality check',
                  () => nexOpen(context, const QualityCheckPage()),
                ),
              if (canAny(const [Perm.rackUpdate, Perm.jobRead]))
                _Item(
                  Icons.grid_view_rounded,
                  'Ready / Rack',
                  () => nexOpen(context, const ReadyRackPage()),
                ),
              if (canAny(const [Perm.returnRead, Perm.returns]))
                _Item(
                  Icons.undo,
                  'Service returns',
                  () => nexOpen(context, const ServiceReturnsPage()),
                ),
              if (can(Perm.bookingRead))
                _Item(
                  Icons.event_available_outlined,
                  'Service bookings',
                  () => nexOpen(context, const ServiceBookingsPage()),
                ),
              if (canAny(const [Perm.config, Perm.entryRead, Perm.jobRead]))
                _Item(
                  Icons.account_tree_outlined,
                  'Workflow',
                  () => nexOpen(context, const DefaultWorkflowPage()),
                ),
              if (can(Perm.deviceModelRead))
                _Item(
                  Icons.laptop_mac_outlined,
                  'Device models',
                  () => nexOpen(context, const DeviceModelsPage()),
                ),
            ]),
            const SizedBox(height: 12),
            _Group('Billing', [
              if (can(Perm.billRead))
                _Item(
                  Icons.receipt_long_outlined,
                  'Service bills',
                  () => ShellScope.of(context).select(2),
                ),
              if (canAny(const [Perm.cashCollect, Perm.cashRead]))
                _Item(
                  Icons.payments_outlined,
                  'Cash collection',
                  () => nexOpen(context, const CashCollectionPage()),
                ),
            ]),
            const SizedBox(height: 12),
            _Group('Settings', [
              if (canAny(Perm.configMenu))
                _Item(
                  Icons.settings_outlined,
                  'Service configuration',
                  () => nexOpen(context, const ServiceConfigPage()),
                ),
              _Item(
                Icons.person_outline,
                'My profile',
                () => nexOpenFull(context, const ProfilePage()),
              ),
            ]),
          ],
        ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.items);
  final String title;
  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    return NexCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          for (var i = 0; i < items.length; i++)
            NexMenuTile(
              icon: items[i].icon,
              title: items[i].title,
              onTap: items[i].onTap,
              showDivider: i != items.length - 1,
              trailing: items[i].badge == null
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: AppColors.primary,
                          child: Text(
                            items[i].badge!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: AppColors.muted),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class _Item {
  _Item(this.icon, this.title, this.onTap, {this.badge});
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? badge;
}
