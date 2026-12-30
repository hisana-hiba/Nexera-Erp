import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../viewmodel/billing_view_model.dart';

class BillDetailView extends StatefulWidget {
  const BillDetailView({super.key, required this.billId});

  final String billId;

  @override
  State<BillDetailView> createState() => _BillDetailViewState();
}

class _BillDetailViewState extends State<BillDetailView> {
  late final BillDetailViewModel _model;
  final _amount = TextEditingController();
  bool _collecting = false;

  @override
  void initState() {
    super.initState();
    _model = BillDetailViewModel(context.read<ErpRepository>(), widget.billId)..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canCollect = context.watch<SessionViewModel>().user?.can(Perm.cashCollect) ?? false;
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        final detail = _model.detail;
        return Scaffold(
          appBar: AppBar(title: Text(detail?.bill.billNo ?? 'Bill')),
          body: PageFrame(
            child: _model.loading && detail == null
                ? const LoadingBlock()
                : detail == null
                ? ErrorBanner(message: _model.error ?? 'Bill unavailable.')
                : ListView(
                    padding: NexLayout.pagePadding(context, top: 8),
                    children: [
                      if (_model.error != null) ...[
                        ErrorBanner(message: _model.error!, onClose: _model.clearError),
                        const SizedBox(height: 12),
                      ],
                      SurfaceCard(
                        child: Column(
                          children: [
                            InfoRow(label: 'Customer', value: detail.customerName),
                            InfoRow(label: 'Service', value: detail.serviceNo),
                            InfoRow(label: 'Branch', value: detail.branchName),
                            InfoRow(label: 'Devices', value: detail.deviceLabels.join(', ')),
                            InfoRow(label: 'Outstanding', value: money(detail.bill.outstanding)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const SectionTitle('Lines'),
                      SurfaceCard(
                        child: Column(
                          children: [
                            for (final line in detail.bill.lines)
                              InfoRow(label: '${line.label} · ${line.ledgerCode}', value: money(line.amount)),
                            InfoRow(label: 'Discount', value: money(detail.bill.discount)),
                            InfoRow(label: detail.bill.taxName, value: money(detail.bill.taxAmount)),
                            InfoRow(label: 'Total', value: money(detail.bill.total)),
                            InfoRow(label: 'Paid', value: money(detail.bill.paid)),
                          ],
                        ),
                      ),
                      const SectionTitle('Cash collected'),
                      if (detail.bill.payments.isEmpty)
                        const Text('No cash collected yet.', style: TextStyle(color: AppColors.muted))
                      else
                        for (final payment in detail.bill.payments)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(money(payment.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text('${payment.receivedBy} · ${formatDate(payment.at)}'),
                          ),
                      if (canCollect && detail.bill.outstanding > 0) ...[
                        const SizedBox(height: 8),
                        const StatusBanner(
                          message: 'Cash only, and only against this service bill. Partial payments are allowed. The same submission cannot be collected twice.',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _amount,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Cash received'),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              label: Text('Full ${money(detail.bill.outstanding)}'),
                              onPressed: () => _amount.text = detail.bill.outstanding.toStringAsFixed(2),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        PrimaryButton(
                          label: 'Collect cash',
                          busy: _collecting,
                          onPressed: () async {
                            final amount = double.tryParse(_amount.text) ?? 0;
                            final messenger = ScaffoldMessenger.of(context);
                            setState(() => _collecting = true);
                            final failure = await _model.collect(amount);
                            if (!mounted) return;
                            setState(() => _collecting = false);
                            if (failure == null) {
                              _amount.clear();
                              messenger.showSnackBar(
                                const SnackBar(content: Text('Cash collected. The balance has been refreshed.')),
                              );
                            }
                          },
                        ),
                      ],
                    ],
                  ),
          ),
        );
      },
    );
  }
}
