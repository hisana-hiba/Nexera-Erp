import 'package:flutter/material.dart';

import 'app_icons.dart';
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
import 'art.dart';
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
    final user = context.watch<SessionViewModel>().user;
    final hero = _HomeHero(
      name: _firstName(user?.name ?? ''),
      unread: _unread,
      branch: _branch.isEmpty ? 'All branches' : _branch,
      branchFilter: _branch,
      onNotifications: () => nexOpen(context, const NotificationsPage()),
      onMenu: () => ShellScope.of(context).select(3),
      onProfile: () => nexOpenFull(context, const ProfilePage()),
      onBranch: () => nexPick(
        context,
        title: 'Branch',
        options: _branches.isEmpty
            ? const ['No branches']
            : ['All branches', ..._branches],
        onPick: (value) =>
            setState(() => _branch = value == 'All branches' ? '' : value),
      ),
      onNew: _newEntry,
      onScan: () => openDeviceScan(context),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: _HomeBody(
          hero: hero,
          tools: _serviceTools(context),
          branch: _branch,
          loading: _loading,
          onRefresh: _load,
        ),
      ),
    );
  }

  void _newEntry() {
    final canCreate =
        context.read<SessionViewModel>().user?.can(Perm.entryCreate) ?? false;
    if (!canCreate) {
      nexToast(
        context,
        'You do not have permission to create a service entry.',
      );
      return;
    }
    nexOpenFull(context, const NewEntryPage());
  }
}

TechJob? _dueJob(String branch) {
  for (final job in techJobs) {
    if (job.buckets.contains('Due today') &&
        (branch.isEmpty || job.branch == branch))
      return job;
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
    required this.hero,
    required this.tools,
    required this.branch,
    required this.loading,
    required this.onRefresh,
  });

  final Widget hero;
  final List<_Item> tools;
  final String branch;
  final bool loading;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final side = NexLayout.gutter(context);
    final due = _dueJob(branch);
    Widget section(Widget child) => NexResponsiveBody(
      expand: false,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: child,
      ),
    );
    return NexRefresh(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 12,
          bottom: 24,
        ),
        children: [
          section(hero),
          const SizedBox(height: 14),
          section(_WorkCard(branch: branch)),
          const SizedBox(height: 28),
          section(
            NexSectionTitle(
              'Due next',
              trailing: NexLink(
                'View all',
                onTap: () =>
                    nexOpen(context, const MyJobsPage(bucket: 'Due today')),
              ),
            ),
          ),
          const SizedBox(height: 8),
          section(
            _DueCard(
              loading: loading,
              job: due,
              onTap: due == null ? null : () => openTechJob(context, due),
            ),
          ),
          if (tools.isNotEmpty) ...[
            const SizedBox(height: 32),
            section(const NexSectionTitle('Service tools')),
            const SizedBox(height: 14),
            section(_ToolGrid(tools)),
          ],
        ],
      ),
    );
  }
}

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning,';
  if (hour < 17) return 'Good afternoon,';
  return 'Good evening,';
}

/// Top bar, greeting, today's overview and the main actions.
class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.name,
    required this.unread,
    required this.branch,
    required this.branchFilter,
    required this.onMenu,
    required this.onNotifications,
    required this.onProfile,
    required this.onBranch,
    required this.onNew,
    required this.onScan,
  });

  final String name;
  final int unread;
  final String branch;
  final String branchFilter;
  final VoidCallback onMenu;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback onBranch;
  final VoidCallback onNew;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _BarButton(
              icon: NexIcons.formatListBulleted,
              label: 'Menu',
              onTap: onMenu,
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: NexLogo(size: 24),
              ),
            ),
            const SizedBox(width: 12),
            Badge(
              isLabelVisible: unread > 0,
              backgroundColor: AppColors.primary,
              offset: const Offset(4, -4),
              label: Text(
                unread > 9 ? '9+' : '$unread',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              child: _BarButton(
                icon: NexIcons.notificationsNoneRounded,
                label: 'Notifications',
                onTap: onNotifications,
              ),
            ),
            const SizedBox(width: 14),
            Semantics(
              button: true,
              label: 'Profile',
              child: Material(
                color: AppColors.primaryDark,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.primaryLine, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onProfile,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: Text(
                        _initials(name),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          _greeting(),
          style: const TextStyle(color: AppColors.muted, fontSize: 16),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 28,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.8,
                ),
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: _BranchChip(label: branch, onTap: onBranch),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _OverviewCard(branch: branchFilter),
        const SizedBox(height: 14),
        _EntryCard(onNew: onNew, onScan: onScan),
      ],
    );
  }
}

/// White rounded square button in the top bar.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: NexCard(
        compact: true,
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: SizedBox(width: 24, height: 28, child: Icon(icon, size: 22)),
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
      color: AppColors.soft,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                NexIcons.locationOn,
                color: AppColors.primary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                NexIcons.keyboardArrowDownRounded,
                color: AppColors.primary,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int _percentDone(String branch) {
  final completed = techCount('Completed', branch);
  final total = completed + techCount('Active', branch);
  return total == 0 ? 0 : (completed * 100 / total).round();
}

/// Dark summary: active jobs, three key figures and the completed share.
class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.branch});

  final String branch;

  @override
  Widget build(BuildContext context) {
    final compact = NexLayout.widthOf(context) < 400;
    void open(String bucket) =>
        nexOpen(context, MyWorkPage(bucket: bucket, branch: branch));
    final completed = techCount('Completed', branch);
    final total = completed + techCount('Active', branch);
    final percent = _percentDone(branch);
    const radius = BorderRadius.all(Radius.circular(28));
    const rule = SizedBox(
      height: 38,
      child: VerticalDivider(width: 1, color: Color(0x33FFFFFF)),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: AppShadows.raised,
      ),
      child: Material(
        color: AppColors.deep,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3A0A17), Color(0xFF6D1D32), Color(0xFFB23C59)],
            ),
          ),
          child: InkWell(
            onTap: () => open('Active'),
            child: Stack(
              children: [
                // On narrow phones the drawing sits below the title.
                Positioned(
                  right: 6,
                  top: compact ? 52 : 8,
                  width: compact ? 116 : 156,
                  height: compact ? 116 : 156,
                  child: const ServiceScene(),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0x26FFFFFF),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              NexIcons.build,
                              size: 17,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              "Today's overview",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${techCount('Active', branch)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -1.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Active jobs',
                        style: TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          _OverviewStat(
                            '${techCount('Due today', branch)}',
                            'Due today',
                            () => open('Due today'),
                          ),
                          rule,
                          _OverviewStat(
                            '${techCount('Overdue', branch)}',
                            'Overdue',
                            () => open('Overdue'),
                          ),
                          rule,
                          _OverviewStat(
                            '$percent%',
                            'Done',
                            () => open('Completed'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: percent / 100),
                          duration: const Duration(milliseconds: 800),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) =>
                              LinearProgressIndicator(
                                value: value,
                                minHeight: 7,
                                color: AppColors.accent,
                                backgroundColor: const Color(0x33FFFFFF),
                              ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$completed of $total jobs completed',
                        style: const TextStyle(
                          color: Color(0xB3FFFFFF),
                          fontSize: 13,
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
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat(this.value, this.label, this.onTap);

  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon tile, small label and headline shared by the white home cards.
class _CardHead extends StatelessWidget {
  const _CardHead({
    required this.icon,
    required this.tone,
    required this.label,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final NexTone tone;
  final String label;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        NexIconBadge(icon, tone: tone, size: 54),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.muted, fontSize: 15),
              ),
              const SizedBox(height: 1),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.onNew, required this.onScan});

  final VoidCallback onNew;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return NexCard(
      padding: const EdgeInsets.all(18),
      borderColor: AppColors.line,
      child: Column(
        children: [
          const _CardHead(
            icon: NexIcons.assignmentOutlined,
            tone: NexTone.amber,
            label: 'Service entry',
            title: 'Receive a device',
          ),
          const SizedBox(height: 16),
          NexButton('New entry', icon: NexIcons.add, onPressed: onNew),
          const SizedBox(height: 10),
          NexButton(
            'Scan device',
            icon: NexIcons.qrCodeScannerRounded,
            outline: true,
            onPressed: onScan,
          ),
        ],
      ),
    );
  }
}

/// Completed share, the remaining queues and a way into the job list.
class _WorkCard extends StatelessWidget {
  const _WorkCard({required this.branch});

  final String branch;

  @override
  Widget build(BuildContext context) {
    final completed = techCount('Completed', branch);
    final total = completed + techCount('Active', branch);
    Widget box(String bucket, String label, NexTone tone) => Expanded(
      child: _QueueBox(
        count: techCount(bucket, branch),
        label: label,
        tone: tone,
        onTap: () =>
            nexOpen(context, MyWorkPage(bucket: bucket, branch: branch)),
      ),
    );
    return NexCard(
      padding: const EdgeInsets.all(18),
      borderColor: AppColors.line,
      child: Column(
        children: [
          _CardHead(
            icon: NexIcons.build,
            tone: NexTone.pink,
            label: 'My work',
            title: total == 0 ? 'No jobs assigned' : 'Job progress',
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$completed/$total',
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.6,
                  ),
                ),
                Text(
                  '${_percentDone(branch)}% done',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              box('Incoming', 'Incoming', NexTone.blue),
              const SizedBox(width: 10),
              box('Waiting for spare', 'Spares', NexTone.amber),
              const SizedBox(width: 10),
              box('Completed', 'Completed', NexTone.green),
            ],
          ),
          const SizedBox(height: 16),
          NexButton(
            'Open my jobs',
            icon: NexIcons.assignmentOutlined,
            outline: true,
            onPressed: () => nexOpen(context, const MyJobsPage()),
          ),
        ],
      ),
    );
  }
}

class _QueueBox extends StatelessWidget {
  const _QueueBox({
    required this.count,
    required this.label,
    required this.tone,
    required this.onTap,
  });

  final int count;
  final String label;
  final NexTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Material(
      color: colors.bg,
      borderRadius: BorderRadius.circular(AppRadius.control),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  color: colors.fg,
                  fontSize: 20,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: colors.fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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

/// Shortcuts to the service tools the person may use.
class _ToolGrid extends StatelessWidget {
  const _ToolGrid(this.items);

  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return NexCard(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = NexLayout.columnsFor(
            constraints.maxWidth,
            minTile: 104,
            min: 3,
            max: 6,
          );
          return Wrap(
            children: [
              for (final item in items)
                SizedBox(
                  width: (constraints.maxWidth / columns).floorToDouble(),
                  child: InkWell(
                    onTap: item.onTap,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.fill,
                            child: Icon(
                              item.icon,
                              size: 23,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: scaler.scale(34),
                            child: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard({
    required this.onTap,
    required this.job,
    required this.loading,
  });

  final VoidCallback? onTap;
  final TechJob? job;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final job = this.job;
    if (job != null) return TechJobCard(job: job, onTap: onTap);
    return NexCard(
      child: Row(
        children: [
          const NexIconBadge(NexIcons.eventAvailableOutlined, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              loading ? 'Loading jobs' : 'Nothing due today',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
          ),
        ],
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
    ('Incoming', NexTone.blue, NexIcons.inboxOutlined),
    ('Active', NexTone.pink, NexIcons.build),
    ('Due today', NexTone.amber, NexIcons.eventOutlined),
    ('Overdue', NexTone.red, NexIcons.warningAmberOutlined),
    ('Waiting for spare', NexTone.violet, NexIcons.inventory2Outlined),
    ('Completed', NexTone.green, NexIcons.checkCircle),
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
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => nexOpen(context, const NotificationsPage()),
          icon: const Icon(NexIcons.notificationsNone),
        ),
        const SizedBox(width: 6),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexSelect(
            value: _branch.isEmpty ? 'All branches' : _branch,
            icon: NexIcons.storefrontOutlined,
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
          ),
          const SizedBox(height: 12),
          for (var row = 0; row < 2; row++) ...[
            SizedBox(
              height: 62 + MediaQuery.textScalerOf(context).scale(36),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = row * 3; i < row * 3 + 3; i++) ...[
                    if (i > row * 3) const SizedBox(width: 10),
                    Expanded(
                      child: _QueueTile(
                        label: _buckets[i].$1 == 'Waiting for spare'
                            ? 'Waiting for spares'
                            : _buckets[i].$1,
                        count: techCount(_buckets[i].$1, _branch),
                        tone: _buckets[i].$2,
                        icon: _buckets[i].$3,
                        selected: _bucket == _buckets[i].$1,
                        onTap: () => setState(() => _bucket = _buckets[i].$1),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: row == 0 ? 10 : 16),
          ],
          NexSearch(
            hint: 'Find an assigned device',
            onChanged: (value) => setState(() => _query = value),
            trailing: IconButton(
              tooltip: 'Scan device',
              onPressed: () => openDeviceScan(context),
              icon: const Icon(NexIcons.qrCodeScanner, size: 20),
            ),
          ),
          const SizedBox(height: 22),
          NexSectionTitle(
            _bucket == 'Waiting for spare' ? 'Waiting for spares' : _bucket,
            trailing: Text(
              jobs.length == 1 ? '1 device' : '${jobs.length} devices',
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (jobs.isEmpty)
            const NexEmpty('No devices in this queue.')
          else
            for (final job in jobs) ...[
              TechJobCard(job: job, onTap: () => _open(job)),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

/// Queue filter with its icon, count and name. The chosen queue turns dark.
class _QueueTile extends StatelessWidget {
  const _QueueTile({
    required this.label,
    required this.count,
    required this.tone,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final NexTone tone;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: NexCard(
        onTap: onTap,
        color: selected ? AppColors.deep : Colors.white,
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NexIconBadge(icon, tone: tone, size: 34),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '$count',
                      style: TextStyle(
                        color: selected ? Colors.white : AppColors.ink,
                        fontSize: 24,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? AppColors.accent : AppColors.inkSoft,
                fontWeight: FontWeight.w600,
                fontSize: NexLayout.isCompact(context) ? 12 : 13,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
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
            MediaQuery.sizeOf(context).width < 380
                ? 'Mark all'
                : 'Mark all read',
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
                color: AppColors.danger,
                fontWeight: FontWeight.w500,
              ),
            )
          else if (_visible.isEmpty)
            const Text(
              'No notifications.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            )
          else
            for (final item in _visible)
              _Note(
                NexIcons.notificationsNone,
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
            NexIconBadge(icon, tone: tone, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
            const SizedBox(width: 8),
            Text(
              time,
              maxLines: 1,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(width: 4),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: unread ? onRead : onOpen,
              icon: Icon(
                unread
                    ? NexIcons.markEmailUnreadOutlined
                    : NexIcons.chevronRight,
                size: 16,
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
        icon: NexIcons.logout,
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
                  backgroundColor: AppColors.soft,
                  child: Icon(
                    NexIcons.personRounded,
                    color: AppColors.primary,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.watch<SessionViewModel>().user?.name ??
                            'Account',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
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
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontFeatures: AppTheme.lining,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                _Pair(
                  NexIcons.locationOnOutlined,
                  'Workspace',
                  workspaceLabel(context.watch<SessionViewModel>().domain),
                ),
                _Pair(
                  NexIcons.badgeOutlined,
                  'Staff ID',
                  context.watch<SessionViewModel>().user?.employeeCode ?? '',
                ),
                _Pair(
                  NexIcons.mailOutline,
                  'Email',
                  context.watch<SessionViewModel>().user?.email ?? '',
                ),
                _Pair(
                  NexIcons.phoneOutlined,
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
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontFeatures: AppTheme.lining,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                NexMenuTile(
                  icon: NexIcons.assignmentOutlined,
                  title: 'Assigned jobs',
                  onTap: () => nexOpen(context, const MyJobsPage()),
                ),
                NexMenuTile(
                  icon: NexIcons.notesOutlined,
                  title: 'Repair notes',
                  onTap: () => nexOpen(context, const RepairNotesPage()),
                ),
                NexMenuTile(
                  icon: NexIcons.inventory2Outlined,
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
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            flex: 2,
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
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontFeatures: AppTheme.lining,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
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
                  const Icon(NexIcons.storefrontOutlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _branches[index].name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (active == _branches[index].id ||
                      (active == null && index == 0))
                    const NexPill(
                      'Active',
                      tone: NexTone.green,
                      icon: NexIcons.check,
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

/// Service pages open to the signed-in person, shown on Home and More.
List<_Item> _serviceTools(BuildContext context) {
  final user = context.watch<SessionViewModel>().user;
  bool can(String permission) => user?.can(permission) ?? false;
  bool canAny(List<String> permissions) => user?.canAny(permissions) ?? false;
  return [
    if (canAny(const [Perm.jobRead, Perm.repair, Perm.entryRead]))
      _Item(
        NexIcons.assignmentOutlined,
        'My jobs',
        () => nexOpen(context, const MyJobsPage()),
      ),
    if (can(Perm.customerRead))
      _Item(
        NexIcons.groupsOutlined,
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
        NexIcons.descriptionOutlined,
        'Requests',
        () => nexOpen(context, const RequestsPage()),
      ),
    if (can(Perm.qcRead))
      _Item(
        NexIcons.verifiedUserOutlined,
        'Quality check',
        () => nexOpen(context, const QualityCheckPage()),
      ),
    if (canAny(const [Perm.rackUpdate, Perm.jobRead]))
      _Item(
        NexIcons.gridViewRounded,
        'Ready / Rack',
        () => nexOpen(context, const ReadyRackPage()),
      ),
    if (canAny(const [Perm.returnRead, Perm.returns]))
      _Item(
        NexIcons.undo,
        'Service returns',
        () => nexOpen(context, const ServiceReturnsPage()),
      ),
    if (can(Perm.bookingRead))
      _Item(
        NexIcons.eventAvailableOutlined,
        'Service bookings',
        () => nexOpen(context, const ServiceBookingsPage()),
      ),
    if (canAny(const [Perm.config, Perm.entryRead, Perm.jobRead]))
      _Item(
        NexIcons.accountTreeOutlined,
        'Workflow',
        () => nexOpen(context, const DefaultWorkflowPage()),
      ),
    if (can(Perm.deviceModelRead))
      _Item(
        NexIcons.laptopMacOutlined,
        'Device models',
        () => nexOpen(context, const DeviceModelsPage()),
      ),
  ];
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    bool can(String permission) => user?.can(permission) ?? false;
    bool canAny(List<String> permissions) => user?.canAny(permissions) ?? false;
    return Scaffold(
      backgroundColor: AppColors.header,
      appBar: NexHeaderBar(
        automaticallyImplyLeading: false,
        titleSpacing: NexLayout.gutter(context) + 4,
        title: const Text('More', style: TextStyle(fontSize: 28)),
      ),
      body: NexSheet(
        child: NexResponsiveBody(
          child: NexRefresh(
            onRefresh: () => context.read<SessionViewModel>().refreshUser(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                NexLayout.gutter(context),
                20,
                NexLayout.gutter(context),
                24,
              ),
              children: [
                NexCard(
                  onTap: () => nexOpenFull(context, const ProfilePage()),
                  child: Row(
                    children: [
                      NexAvatar(_initials(user?.name ?? ''), radius: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Account',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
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
                      Icon(NexIcons.chevronRight, color: AppColors.muted, size: 16),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _Group('Service tools', _serviceTools(context)),
                const SizedBox(height: 12),
                _Group('Billing', [
                  if (can(Perm.billRead))
                    _Item(
                      NexIcons.receiptLongOutlined,
                      'Service bills',
                      () => ShellScope.of(context).select(2),
                    ),
                  if (canAny(const [Perm.cashCollect, Perm.cashRead]))
                    _Item(
                      NexIcons.paymentsOutlined,
                      'Cash collection',
                      () => nexOpen(context, const CashCollectionPage()),
                    ),
                ]),
                const SizedBox(height: 12),
                _Group('Settings', [
                  if (canAny(Perm.configMenu))
                    _Item(
                      NexIcons.settingsOutlined,
                      'Service configuration',
                      () => nexOpen(context, const ServiceConfigPage()),
                    ),
                  _Item(
                    NexIcons.personOutline,
                    'My profile',
                    () => nexOpenFull(context, const ProfilePage()),
                  ),
                ]),
              ],
            ),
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
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: AppTheme.displayFont,
              fontFeatures: AppTheme.lining,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < items.length; i++)
            NexMenuTile(
              icon: items[i].icon,
              tone: NexIconBadge.cycle[i % NexIconBadge.cycle.length],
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
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          NexIcons.chevronRight,
                          color: AppColors.muted, size: 16),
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
