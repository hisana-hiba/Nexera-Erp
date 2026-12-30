import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/entities.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../work/view/device_work_view.dart';
import '../model/work_bucket.dart';
import '../viewmodel/dashboard_view_model.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  late final DashboardViewModel _model;
  late final Future<List<Branch>> _branches;

  @override
  void initState() {
    super.initState();
    final repo = context.read<ErpRepository>();
    _branches = repo.branches();
    _model = DashboardViewModel(
      repo,
      context.read<SessionViewModel>(),
    )..load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionViewModel>();
    final user = session.user!;
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        return PageFrame(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => _model.load(silent: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: NexLayout.pagePadding(context, bottom: 28),
              children: [
                if (_model.error != null) ...[
                  ErrorBanner(message: _model.error!, onClose: _model.clearError),
                  const SizedBox(height: 12),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hello, ${user.name}!',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: NexLayout.isCompact(context) ? 22 : 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const Text('Welcome to Technician Portal', style: TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                    _BranchMenu(
                      branches: _branches,
                      branchId: session.branchId,
                      onBranch: session.setBranch,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _ActiveHero(count: _model.counts[WorkBucket.active.apiValue] ?? 0),
                const SizedBox(height: 12),
                _StatGrid(
                  incoming: _model.counts[WorkBucket.incoming.apiValue] ?? 0,
                  dueToday: _model.counts[WorkBucket.dueToday.apiValue] ?? 0,
                  waiting: _model.counts[WorkBucket.waitingSpare.apiValue] ?? 0,
                  overdue: _model.counts[WorkBucket.overdue.apiValue] ?? 0,
                  selected: _model.bucket,
                  onSelect: _model.select,
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: WorkBucket.all.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final bucket = WorkBucket.all[index];
                      final count = _model.counts[bucket.apiValue] ?? 0;
                      return _FilterChip(
                        label: '${bucket.label} ($count)',
                        selected: _model.bucket == bucket,
                        onTap: () => _model.select(bucket),
                      );
                    },
                  ),
                ),
                if (_model.unassigned > 0) ...[
                  const SizedBox(height: 14),
                  // const StatusBanner(
                  //   message: 'A device is waiting in Service Entry for a technician assignment. Open Jobs to assign it.',
                  //   icon: Icons.person_add_alt_1_outlined,
                  // ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      _model.bucket == WorkBucket.incoming ? 'Next up' : _model.bucket.label,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                    const Spacer(),
                    Text(
                      '${_model.visible.length} devices',
                      style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_model.loading && _model.items.isEmpty)
                  const LoadingBlock()
                else if (_model.visible.isEmpty)
                  EmptyState(
                    title: 'Nothing in ${_model.bucket.label.toLowerCase()}',
                    message: 'Try another queue or branch.',
                    icon: Icons.work_outline,
                  )
                else
                  for (final item in _model.visible) ...[
                    _JobCard(
                      item: item,
                      showTechnician: user.can(Perm.queueAll),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DeviceWorkView(deviceId: item.deviceId),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }

}

class _ActiveHero extends StatelessWidget {
  const _ActiveHero({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.work_outline_rounded, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Active Jobs', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700, height: 1)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({
    required this.incoming,
    required this.dueToday,
    required this.waiting,
    required this.overdue,
    required this.selected,
    required this.onSelect,
  });

  final int incoming;
  final int dueToday;
  final int waiting;
  final int overdue;
  final WorkBucket selected;
  final ValueChanged<WorkBucket> onSelect;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (WorkBucket.incoming, Icons.download_rounded, 'Incoming', incoming, AppColors.primary),
      (WorkBucket.dueToday, Icons.event_outlined, 'Due today', dueToday, AppColors.warning),
      (WorkBucket.waitingSpare, Icons.schedule, 'Waiting spare', waiting, AppColors.info),
      (WorkBucket.overdue, Icons.error_outline, 'Overdue', overdue, AppColors.danger),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = NexLayout.columnsFor(
          constraints.maxWidth,
          minTile: 140,
          min: 2,
          max: 4,
        );
        return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: columns > 2 ? 2.4 : (constraints.maxWidth < 360 ? 1.85 : 2.15),
      children: [
        for (final tile in tiles)
          _StatTile(
            icon: tile.$2,
            label: tile.$3,
            value: tile.$4.toString().padLeft(2, '0'),
            color: tile.$5,
            selected: selected == tile.$1,
            onTap: () => onSelect(tile.$1),
          ),
      ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: selected ? color : AppColors.line, width: selected ? 1.4 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500)),
                    Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.1)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchMenu extends StatelessWidget {
  const _BranchMenu({required this.branches, required this.branchId, required this.onBranch});

  final Future<List<Branch>> branches;
  final String? branchId;
  final ValueChanged<String?> onBranch;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Branch>>(
      future: branches,
      builder: (context, snapshot) {
        final rows = snapshot.data ?? [];
        final selected = rows.where((branch) => branch.id == branchId).toList();
        final label = selected.isEmpty ? 'All branches' : selected.first.name;
        return PopupMenuButton<String?>(
          onSelected: onBranch,
          itemBuilder: (context) => [
            if (rows.length > 1) const PopupMenuItem(value: null, child: Text('All branches')),
            for (final branch in rows) PopupMenuItem(value: branch.id, child: Text(branch.name)),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ),
                const Icon(Icons.expand_more, size: 16, color: AppColors.muted),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? AppColors.primary : AppColors.line),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.ink,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.item,
    required this.onTap,
    required this.showTechnician,
  });

  final WorkItem item;
  final VoidCallback onTap;
  final bool showTechnician;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.smartphone_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.serviceNo, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                    Text(item.customerName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text(item.deviceLabel, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  ],
                ),
              ),
              StagePill(stage: item.stage),
            ],
          ),
          const SizedBox(height: 8),
          Text(item.complaintSummary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.35)),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.schedule, size: 14, color: item.overdue ? AppColors.danger : AppColors.warning),
              const SizedBox(width: 4),
              Text(dueLabel(item.expectedReady), style: TextStyle(color: item.overdue ? AppColors.danger : AppColors.warning, fontSize: 12, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(item.nextAction, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12)),
            ],
          ),
          if (showTechnician && item.technicianName != null) ...[
            const SizedBox(height: 8),
            Text('Assigned to ${item.technicianName}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ],
          if (item.cantRepair) ...[
            const SizedBox(height: 8),
            const Text(
              'Marked cannot repair. Entry stays open for handover.',
              style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
