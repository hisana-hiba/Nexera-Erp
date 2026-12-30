import 'package:flutter/material.dart';

import 'app_icons.dart';

import '../core/model/collect_bill.dart';
import '../core/model/entities.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'kit.dart';

class PostedBillCard extends StatelessWidget {
  const PostedBillCard({super.key, required this.bill});

  final ServiceBill bill;

  @override
  Widget build(BuildContext context) {
    final lines = postedBillLines(bill);
    final showTax = bill.taxAmount > 0.0001;
    final due = bill.outstanding;
    final discount = (bill.discount - bill.warrantyAdjustmentAmount).clamp(
      0,
      double.infinity,
    );
    return NexCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const NexIconBadge(NexIcons.receiptLongRounded, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                bill.billNo.isEmpty
                                    ? 'Posted bill'
                                    : bill.billNo,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          NexPill(
                            billStatusLabel(bill),
                            tone: bill.fullyReversed
                                ? NexTone.red
                                : due <= 0.009
                                ? NexTone.green
                                : bill.paid > 0.009
                                ? NexTone.amber
                                : NexTone.red,
                          ),
                        ],
                      ),
                      Text(
                        '${bill.scope.toUpperCase() == 'DEVICE' ? 'Single device' : 'Job card'} · ${formatDate(bill.createdAt)}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      due > 0.009
                          ? 'Amount due'
                          : bill.refundTotal > 0.009
                          ? 'After refund'
                          : 'Paid in full',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      money(
                        due > 0.009
                            ? due
                            : bill.refundTotal > 0.009
                            ? (bill.total - bill.refundTotal).clamp(
                                0,
                                double.infinity,
                              )
                            : bill.total,
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: due > 0.009
                            ? AppColors.warning
                            : AppColors.success,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: _InvoiceTable(lines: lines, showTax: showTax),
          ),
          Container(
            width: double.infinity,
            color: AppColors.fill.withValues(alpha: 0.6),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              children: [
                _AmountRow('Subtotal', money(bill.subtotal)),
                if (discount > 0.009)
                  _AmountRow('Discount', '− ${money(discount)}'),
                if (bill.warrantyAdjustmentAmount > 0.009)
                  _AmountRow(
                    'Warranty adjustment',
                    '− ${money(bill.warrantyAdjustmentAmount)}',
                  ),
                if (showTax)
                  if (bill.taxRows.isNotEmpty)
                    for (final tax in bill.taxRows)
                      _AmountRow(tax.name, money(tax.taxAmount))
                  else
                    _AmountRow('Tax', money(bill.taxAmount)),
                const Divider(),
                _AmountRow('Grand total', money(bill.total), strong: true),
                if (bill.refundTotal > 0.009) ...[
                  _AmountRow('Refund', '− ${money(bill.refundTotal)}'),
                  _AmountRow(
                    'Amount after refund',
                    money(
                      (bill.total - bill.refundTotal).clamp(0, double.infinity),
                    ),
                    strong: true,
                  ),
                ],
                if (bill.advanceApplied > 0.009)
                  _AmountRow(
                    'Paid in advance applied',
                    '− ${money(bill.advanceApplied)}',
                  ),
                if ((bill.apiPaid ?? 0) > 0.009)
                  _AmountRow('Amount paid', '− ${money(bill.apiPaid!)}'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Balance due',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        money(due),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (due <= 0.009) ...[
                        const SizedBox(width: 8),
                        const NexPill('Paid in full', tone: NexTone.green),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WarrantyDetailsCard extends StatelessWidget {
  const WarrantyDetailsCard({super.key, required this.bill});

  final ServiceBill bill;

  @override
  Widget build(BuildContext context) {
    final lines = warrantyBillLines(bill);
    if (lines.isEmpty) return const SizedBox.shrink();
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              NexIconBadge(NexIcons.verifiedOutlined, size: 38),
              SizedBox(width: 12),
              Text(
                'Warranty details',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      NexPill(
                        line.kind == ChargeKind.part ? 'Product' : 'Complaint',
                        tone: line.kind == ChargeKind.part
                            ? NexTone.blue
                            : NexTone.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          line.label,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (line.warrantyPeriodValue != null)
                        '${line.warrantyPeriodValue} ${line.warrantyPeriodUnit.toLowerCase()}${line.warrantyPeriodValue == 1 ? '' : 's'}',
                      if (line.warrantyValidFrom != null)
                        'From ${formatDate(line.warrantyValidFrom!)}',
                      if (line.warrantyValidUntil != null)
                        'Until ${formatDate(line.warrantyValidUntil!)}',
                    ].join(' · '),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _InvoiceTable extends StatelessWidget {
  const _InvoiceTable({required this.lines, required this.showTax});

  final List<BillLine> lines;
  final bool showTax;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          'No bill lines.',
          style: TextStyle(color: AppColors.muted, fontSize: 13),
        ),
      );
    }
    return Column(
      children: [
        for (final (index, line) in lines.indexed) ...[
          if (index > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexIconBadge(
                  line.kind == ChargeKind.part
                      ? NexIcons.memoryOutlined
                      : NexIcons.build,
                  tone: line.kind == ChargeKind.part
                      ? NexTone.blue
                      : NexTone.pink,
                  size: 38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${line.qty} × ${money(line.unitPrice)}',
                        style: _detail,
                      ),
                      if (showTax) Text('Tax ${_tax(line)}', style: _detail),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  money(line.amount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _tax(BillLine line) {
    if (line.taxableAmount <= 0.0001) return money(line.taxAmount);
    final rate = (line.taxAmount / line.taxableAmount * 100)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.00$'), '');
    return '$rate% · ${money(line.taxAmount)}';
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow(this.label, this.value, {this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: strong ? AppColors.ink : AppColors.muted,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

const _detail = TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4);
