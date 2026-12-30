import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/details.dart';
import '../../../core/model/entities.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../ui/cash_pages.dart';
import '../viewmodel/billing_view_model.dart';
import 'bill_detail_view.dart';

class BillPreviewView extends StatefulWidget {
  const BillPreviewView({super.key, required this.entryId});

  final String entryId;

  @override
  State<BillPreviewView> createState() => _BillPreviewViewState();
}

class _BillPreviewViewState extends State<BillPreviewView> {
  late final BillPreviewViewModel _model;
  final _discount = TextEditingController();

  @override
  void initState() {
    super.initState();
    _model = BillPreviewViewModel(context.read<ErpRepository>(), widget.entryId)
      ..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _discount.dispose();
    super.dispose();
  }

  void _toggle(PreviewDevice device) {
    if (!device.eligible) return;
    if (_model.selected.contains(device.deviceId)) {
      _model.selected.remove(device.deviceId);
    } else {
      _model.selected.add(device.deviceId);
    }
    _model.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        final preview = _model.preview;
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            backgroundColor: AppColors.bg,
            title: const Text('Bill preview'),
          ),
          body: PageFrame(
            child: _model.loading
                ? const LoadingBlock()
                : preview == null
                ? ErrorBanner(message: _model.error ?? 'Preview unavailable.')
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: NexLayout.pagePadding(context),
                          children: [
                            if (_model.error != null) ...[
                              ErrorBanner(
                                message: _model.error!,
                                onClose: _model.clearError,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _Identity(
                              preview: preview,
                              selected: _model.selected.length,
                            ),
                            const SizedBox(height: 18),
                            const _SectionLabel('Devices'),
                            const SizedBox(height: 8),
                            for (final device in preview.devices) ...[
                              _DeviceCard(
                                device: device,
                                selected: _model.selected.contains(
                                  device.deviceId,
                                ),
                                onTap: () => _toggle(device),
                              ),
                              const SizedBox(height: 10),
                            ],
                            const SizedBox(height: 8),
                            const _SectionLabel('Discount'),
                            const SizedBox(height: 8),
                            _DiscountCard(
                              controller: _discount,
                              onChanged: (value) =>
                                  _model.discount = double.tryParse(value) ?? 0,
                              onRecalculate: _model.load,
                            ),
                            const SizedBox(height: 18),
                            const _SectionLabel('Amount'),
                            const SizedBox(height: 8),
                            _TotalsCard(preview: preview),
                            const SizedBox(height: 14),
                            const _Footnote(
                              message:
                                  'This creates a service bill only. Sales bills, purchase bills and advances are outside this collection flow.',
                            ),
                          ],
                        ),
                      ),
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            top: BorderSide(color: AppColors.line),
                          ),
                        ),
                        child: SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                            child: PrimaryButton(
                              label: 'Generate bill',
                              busy: _model.busy,
                              onPressed: () async {
                                final preview = _model.preview;
                                if (preview != null &&
                                    preview.credit.needsCollection) {
                                  final invoice = preview.total;
                                  final unpaid = preview.credit.unpaid > 0
                                      ? preview.credit.unpaid
                                      : preview.credit.minPay;
                                  final collected =
                                      await collectRequiredAdvance(
                                        context,
                                        entryId: widget.entryId,
                                        customerName: preview.customerName,
                                        invoiceAmount: invoice,
                                        coveredAmount: (invoice - unpaid)
                                            .clamp(0, invoice)
                                            .toDouble(),
                                        minPay: preview.credit.minPay > 0
                                            ? preview.credit.minPay
                                            : unpaid,
                                        reason: preview.credit.reason,
                                      );
                                  if (!collected || !context.mounted) return;
                                  await _model.load();
                                  if (!context.mounted) return;
                                }
                                var bill = await _model.generate();
                                if (!context.mounted) return;
                                if (bill == null &&
                                    billNeedsFullPayment(_model.error ?? '')) {
                                  final latest = _model.preview ?? preview;
                                  if (latest != null) {
                                    final invoice = latest.total;
                                    final unpaid = latest.credit.unpaid > 0
                                        ? latest.credit.unpaid
                                        : (latest.credit.minPay > 0
                                              ? latest.credit.minPay
                                              : invoice);
                                    final collected =
                                        await collectRequiredAdvance(
                                          context,
                                          entryId: widget.entryId,
                                          customerName: latest.customerName,
                                          invoiceAmount: invoice,
                                          coveredAmount: (invoice - unpaid)
                                              .clamp(0, invoice)
                                              .toDouble(),
                                          minPay: latest.credit.minPay > 0
                                              ? latest.credit.minPay
                                              : unpaid,
                                          reason: latest.credit.reason,
                                        );
                                    if (!collected || !context.mounted) return;
                                    bill = await _model.generate();
                                  }
                                }
                                final generated = bill;
                                if (!context.mounted || generated == null)
                                  return;
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        BillDetailView(billId: generated.id),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.preview, required this.selected});

  final BillPreview preview;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final billable = preview.devices.where((device) => device.eligible).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          preview.serviceNo,
          style: const TextStyle(
            color: AppColors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          preview.customerName,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            const _Chip(
              label: 'Draft',
              color: AppColors.primary,
              background: AppColors.soft,
            ),
            _Chip(
              label: billable == 0
                  ? 'Nothing ready to bill'
                  : '$selected of $billable selected',
              color: billable == 0 ? AppColors.warning : AppColors.ink,
              background: billable == 0 ? AppColors.warningSoft : Colors.white,
              bordered: billable != 0,
            ),
          ],
        ),
      ],
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.selected,
    required this.onTap,
  });

  final PreviewDevice device;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final eligible = device.eligible;
    final total = device.lines.fold<double>(
      0,
      (sum, line) => sum + line.amount,
    );
    return Material(
      color: eligible ? Colors.white : const Color(0xFFF3F4F6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.line,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        onTap: eligible ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Mark(selected: selected, enabled: eligible),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          eligible
                              ? (device.lines.isEmpty
                                    ? 'No charges yet'
                                    : '${device.lines.length} charge${device.lines.length == 1 ? '' : 's'}')
                              : (device.reason ?? 'Not billable'),
                          style: TextStyle(
                            color: eligible
                                ? AppColors.muted
                                : AppColors.warning,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (eligible)
                    Text(
                      money(total),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                ],
              ),
              if (eligible && device.lines.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 4),
                for (final line in device.lines) _LineRow(line: line),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.selected, required this.enabled});

  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      margin: const EdgeInsets.only(top: 1),
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: selected
              ? AppColors.primary
              : (enabled ? AppColors.muted : AppColors.line),
          width: 1.6,
        ),
      ),
      child: selected
          ? const Icon(Icons.check, size: 15, color: Colors.white)
          : (!enabled
                ? const Icon(Icons.remove, size: 14, color: AppColors.muted)
                : null),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final BillLine line;

  @override
  Widget build(BuildContext context) {
    final qty = line.qty > 1 ? '${line.qty} × ' : '';
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 34),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$qty${line.label}',
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          Text(
            money(line.amount),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _DiscountCard extends StatelessWidget {
  const _DiscountCard({
    required this.controller,
    required this.onChanged,
    required this.onRecalculate,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onRecalculate;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: onChanged,
              decoration: const InputDecoration(
                labelText: 'Discount',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onRecalculate,
                child: const Text('Recalculate'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.preview});

  final BillPreview preview;

  @override
  Widget build(BuildContext context) {
    final rate = (preview.taxRate * 100).toStringAsFixed(0);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            _AmountRow(label: 'Subtotal', value: money(preview.subtotal)),
            _AmountRow(label: 'Discount', value: money(preview.discount)),
            _AmountRow(
              label: preview.taxName,
              value: '$rate% · ${money(preview.taxAmount)}',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.soft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    money(preview.total),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: -0.3,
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

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Footnote extends StatelessWidget {
  const _Footnote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 16, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: AppColors.muted,
              height: 1.4,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.color,
    required this.background,
    this.bordered = false,
  });

  final String label;
  final Color color;
  final Color background;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: bordered ? Border.all(color: AppColors.line) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
