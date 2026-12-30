import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../viewmodel/returns_view_model.dart';
import 'return_form_view.dart';

class ReturnsView extends StatefulWidget {
  const ReturnsView({super.key});

  @override
  State<ReturnsView> createState() => _ReturnsViewState();
}

class _ReturnsViewState extends State<ReturnsView> {
  late final ReturnsViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = ReturnsViewModel(context.read<ErpRepository>())..load();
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
          appBar: AppBar(title: const Text('Service returns')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ReturnFormView()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Return'),
          ),
          body: PageFrame(
            child: _model.loading
                ? const LoadingBlock()
                : ListView(
                    padding: NexLayout.pagePadding(context, top: 8, bottom: 88),
                    children: [
                      // const StatusBanner(
                      //   message: 'A service return is a device coming back after a previous service. It stays linked to the original device. An unrepaired handover is a different action.',
                      // ),
                      const SizedBox(height: 12),
                      if (_model.error != null) ErrorBanner(message: _model.error!),
                      if (_model.returns.isEmpty)
                        const EmptyState(title: 'No returns yet', message: 'Book a return from a completed device.')
                      else
                        for (final item in _model.returns) ...[
                          SurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.returnNo, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('${item.originalServiceNo} → ${item.newServiceNo}'),
                                const SizedBox(height: 4),
                                Text(item.reason),
                                Text(item.complaints.join(', '), style: const TextStyle(color: AppColors.muted)),
                                if (item.refund != null) Text('Refund ${money(item.refund!)}'),
                                Text(formatDate(item.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                    ],
                  ),
          ),
        );
      },
    );
  }
}
