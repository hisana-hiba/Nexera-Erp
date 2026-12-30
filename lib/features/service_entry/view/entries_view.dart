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
import '../viewmodel/entries_view_model.dart';
import 'entry_create_view.dart';
import 'entry_detail_view.dart';

class EntriesView extends StatefulWidget {
  const EntriesView({super.key});

  @override
  State<EntriesView> createState() => _EntriesViewState();
}

class _EntriesViewState extends State<EntriesView> {
  late final EntriesViewModel _model;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _model = EntriesViewModel(
      context.read<ErpRepository>(),
      context.read<SessionViewModel>(),
    )..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = context.watch<SessionViewModel>().user?.can(Perm.entryCreate) ?? false;
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        return PageFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: NexLayout.pagePadding(context, top: 8, bottom: 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Repairs',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6),
                      ),
                    ),
                    if (canCreate)
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          fixedSize: const Size(44, 44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const EntryCreateView()),
                        ),
                        icon: const Icon(Icons.add),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: NexLayout.gutter(context)),
                child: AppSearchField(
                  controller: _search,
                  hint: 'Search entry or customer',
                  onChanged: _model.search,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: NexLayout.gutter(context)),
                  children: [
                    for (final item in const [('all', 'All'), ('open', 'Open'), ('closed', 'Closed')])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => _model.setStatus(item.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _model.status == item.$1 ? AppColors.primary : Colors.white,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: _model.status == item.$1 ? AppColors.primary : AppColors.line),
                            ),
                            child: Text(
                              item.$2,
                              style: TextStyle(
                                color: _model.status == item.$1 ? Colors.white : AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _model.loading && _model.entries.isEmpty
                    ? const LoadingBlock()
                    : RefreshIndicator(
                        color: AppColors.primary,
                        onRefresh: () => _model.load(silent: true),
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: NexLayout.pagePadding(context, top: 14),
                          itemCount: _model.entries.isEmpty ? 1 : _model.entries.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (_model.entries.isEmpty) {
                              return const EmptyState(
                                title: 'No service entries',
                                message: 'Create an entry or change the filter.',
                              );
                            }
                            final entry = _model.entries[index];
                            final status = StageStyle.entryLabel(entry.status);
                            final statusColor = switch (entry.status) {
                              EntryStatus.open => AppColors.primary,
                              EntryStatus.ready => AppColors.success,
                              EntryStatus.closed => AppColors.muted,
                              EntryStatus.cancelled => AppColors.danger,
                            };
                            return SurfaceCard(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => EntryDetailView(entryId: entry.id),
                                ),
                              ),
                              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(entry.serviceNo, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(status, style: TextStyle(color: statusColor, fontWeight: FontWeight.w700, fontSize: 12)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(entry.customerName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                                  const SizedBox(height: 2),
                                  Text(entry.branchName, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                                  if (entry.isReturn)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        'Returned from ${entry.returnOfServiceNo}',
                                        style: const TextStyle(color: AppColors.violet, fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                    ),
                                  const SizedBox(height: 10),
                                  for (final device in entry.devices.take(3))
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          Expanded(child: Text(device.label, style: const TextStyle(fontWeight: FontWeight.w700))),
                                          const SizedBox(width: 8),
                                          StagePill(stage: device.stage),
                                        ],
                                      ),
                                    ),
                                  if (entry.deviceCount > 3)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text('+ ${entry.deviceCount - 3} more', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                    ),
                                  Text(
                                    'Received ${formatDate(entry.receivedAt)} · ${dueLabel(entry.estimatedReady)}',
                                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
