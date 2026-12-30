import 'package:flutter/material.dart';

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
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.soft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              bill.billNo.isEmpty ? 'Posted bill' : bill.billNo,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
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
                                        : NexTone.blue,
                          ),
                        ],
                      ),
                      Text(
                        '${bill.scope.toUpperCase() == 'DEVICE' ? 'Single device' : 'Job card'} · ${formatDate(bill.createdAt)}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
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
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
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
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color:
                            due > 0.009 ? AppColors.warning : AppColors.success,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            child: _InvoiceTable(lines: lines, showTax: showTax),
          ),
          Container(
            width: double.infinity,
            color: AppColors.bg,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Balance due',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        money(due),
                        style: const TextStyle(fontWeight: FontWeight.w800),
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
              Icon(Icons.verified_outlined, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Warranty details',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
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
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              const Expanded(
                flex: 4,
                child: Text('ITEM', style: _head),
              ),
              const Expanded(
                child: Text('QTY', textAlign: TextAlign.right, style: _head),
              ),
              const Expanded(
                flex: 2,
                child: Text('RATE', textAlign: TextAlign.right, style: _head),
              ),
              if (showTax)
                const Expanded(
                  flex: 2,
                  child: Text('TAX', textAlign: TextAlign.right, style: _head),
                ),
              const Expanded(
                flex: 2,
                child: Text('TOTAL', textAlign: TextAlign.right, style: _head),
              ),
            ],
          ),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      line.kind == ChargeKind.part
                          ? Icons.memory_outlined
                          : Icons.build_outlined,
                      size: 16,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        line.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Qty ${line.qty}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        money(line.unitPrice),
                        textAlign: TextAlign.right,
                      ),
                    ),
                    if (showTax)
                      Expanded(
                        child: Text(
                          line.taxableAmount > 0.0001
                              ? '${(line.taxAmount / line.taxableAmount * 100).toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '')}% · ${money(line.taxAmount)}'
                              : money(line.taxAmount),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        money(line.amount),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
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
                fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

const _head = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w700,
  color: AppColors.muted,
  letterSpacing: 0.3,
);
