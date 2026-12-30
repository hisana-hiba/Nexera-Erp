import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/entities.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../approvals/view/approvals_view.dart';
import '../../billing/view/bill_detail_view.dart';
import '../../work/view/device_work_view.dart';
import '../viewmodel/notifications_view_model.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  late final NotificationsViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = NotificationsViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Inbox'),
            actions: [
              if (_model.unread > 0)
                TextButton(onPressed: _model.markAll, child: const Text('Mark all read')),
            ],
          ),
          body: PageFrame(
            child: _model.loading && _model.items.isEmpty
                ? const LoadingBlock()
                : _model.items.isEmpty
                ? const EmptyState(
                    title: 'Quiet bench',
                    message: 'Assignments, spare decisions, QC and due reminders show up here.',
                  )
                : ListView.builder(
                    padding: NexLayout.pagePadding(context, top: 8, bottom: 28),
                    itemCount: _model.items.length,
                    itemBuilder: (context, index) {
                      final note = _model.items[index];
                      final last = index == _model.items.length - 1;
                      return InkWell(
                        onTap: () => _open(note),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: 22,
                                child: Column(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      margin: const EdgeInsets.only(top: 4),
                                      decoration: BoxDecoration(
                                        color: note.unread ? AppColors.primary : AppColors.line,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    if (!last)
                                      Expanded(child: Container(width: 2, color: AppColors.line)),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 18),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(note.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                                          ),
                                          Text(timeAgo(note.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(note.message, style: const TextStyle(height: 1.35, color: AppColors.ink)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }

  Future<void> _open(AppNotification note) async {
    await _model.open(note);
    if (!mounted) return;
    if (note.openApprovals) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ApprovalsView()),
      );
      return;
    }
    if (note.billId != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => BillDetailView(billId: note.billId!)),
      );
      return;
    }
    if (note.deviceId != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => DeviceWorkView(deviceId: note.deviceId!)),
      );
    }
  }
}
