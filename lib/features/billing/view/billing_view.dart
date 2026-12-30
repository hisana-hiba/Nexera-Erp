import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/details.dart';
import '../../../core/model/entities.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../viewmodel/billing_view_model.dart';
import 'bill_detail_view.dart';

class BillingView extends StatefulWidget {
  const BillingView({super.key});

  @override
  State<BillingView> createState() => _BillingViewState();
}

class _BillingViewState extends State<BillingView> {
  late final BillingViewModel _model;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _cash = TextEditingController();
  String? _cashBillId;
  bool _collecting = false;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _model = BillingViewModel(
      context.read<ErpRepository>(),
      context.read<SessionViewModel>(),
    )..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _cash.dispose();
    super.dispose();
  }

  void _prepareCash(BillDetail bill) {
    final key = '${bill.bill.id}:${bill.bill.outstanding}';
    if (_cashBillId == key) return;
    _cashBillId = key;
    _cash.text = bill.bill.outstanding.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final canCollect = context.watch<SessionViewModel>().user?.can(Perm.cashCollect) ?? false;
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        final bills = _model.bills;
        final featured = bills.isEmpty
            ? null
            : bills.firstWhere(
                (bill) => bill.bill.outstanding > 0,
                orElse: () => bills.first,
              );
        if (featured != null) _prepareCash(featured);
        final recent = featured == null ? bills : bills.where((bill) => bill.bill.id != featured.bill.id).toList();
        return PageFrame(
          child: _model.loading && bills.isEmpty
              ? const LoadingBlock()
              : ListView(
                  padding: NexLayout.pagePadding(context, top: 8, bottom: 28),
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Service billing',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          onPressed: _toggleSearch,
                          icon: Icon(_searchOpen ? Icons.close : Icons.search),
                          color: AppColors.ink,
                        ),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.soft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Service Cash Only',
                                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_searchOpen) ...[
                      const SizedBox(height: 8),
                      AppSearchField(
                        controller: _search,
                        focusNode: _searchFocus,
                        hint: 'Bill, service or customer',
                        onChanged: _model.search,
                      ),
                    ],
                    if (_model.error != null) ...[
                      const SizedBox(height: 12),
                      ErrorBanner(message: _model.error!, onClose: _model.clearError),
                    ],
                    const SizedBox(height: 14),
                    if (bills.isEmpty)
                      const EmptyState(
                        title: 'No service bills',
                        message: 'Sales and purchase bills are not listed here.',
                      )
                    else if (featured != null) ...[
                      _FeaturedBill(
                        detail: featured,
                        cash: _cash,
                        canCollect: canCollect && featured.bill.outstanding > 0,
                        busy: _collecting,
                        onOpen: () => _open(featured.bill.id),
                        onCollect: () => _collect(featured),
                      ),
                      if (recent.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        const Text('Recent service bills', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 10),
                        for (final bill in recent) ...[
                          _RecentBill(detail: bill, onTap: () => _open(bill.bill.id)),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ],
                  ],
                ),
        );
      },
    );
  }

  void _toggleSearch() {
    setState(() => _searchOpen = !_searchOpen);
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
      return;
    }
    _search.clear();
    _model.search('');
  }

  void _open(String billId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BillDetailView(billId: billId)),
    );
  }

  Future<void> _collect(BillDetail detail) async {
    final amount = double.tryParse(_cash.text) ?? 0;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _collecting = true);
    final failure = await _model.collect(detail.bill.id, amount);
    if (!mounted) return;
    setState(() => _collecting = false);
    if (failure == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Cash collected. The balance has been refreshed.')));
    }
  }
}

class _FeaturedBill extends StatelessWidget {
  const _FeaturedBill({
    required this.detail,
    required this.cash,
    required this.canCollect,
    required this.busy,
    required this.onOpen,
    required this.onCollect,
  });

  final BillDetail detail;
  final TextEditingController cash;
  final bool canCollect;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onCollect;

  @override
  Widget build(BuildContext context) {
    final bill = detail.bill;
    final device = detail.deviceLabels.isEmpty ? detail.branchName : detail.deviceLabels.join(', ');
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onOpen,
              child: Text(
                '${bill.billNo}  ·  ${detail.serviceNo}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
              const SizedBox(height: 6),
              Text(detail.customerName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(device, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              for (final line in bill.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(line.label, style: const TextStyle(fontSize: 14))),
                      Text(money(line.amount), style: const TextStyle(fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              if (bill.taxAmount > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text('${bill.taxName} (${(bill.taxRate * 100).toStringAsFixed(0)}%)', style: const TextStyle(fontSize: 14))),
                      Text(money(bill.taxAmount), style: const TextStyle(fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              const Divider(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text('Outstanding Balance', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Text(
                    money(bill.outstanding),
                    style: const TextStyle(color: AppColors.primary, fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (canCollect) ...[
                const SizedBox(height: 14),
                const Text('Cash Received (Service Bill Only)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                TextField(
                  controller: cash,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(hintText: '0.00'),
                ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: cash,
                  builder: (context, _) {
                    final amount = double.tryParse(cash.text) ?? bill.outstanding;
                    return PrimaryButton(
                      label: 'Collect Cash ${money(amount)}',
                      busy: busy,
                      onPressed: onCollect,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
    );
  }
}

class _RecentBill extends StatelessWidget {
  const _RecentBill({required this.detail, required this.onTap});

  final BillDetail detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paid = detail.bill.paymentStatus == BillPaymentStatus.paid;
    final tone = paid ? AppColors.success : AppColors.warning;
    final background = paid ? AppColors.successSoft : AppColors.warningSoft;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(detail.bill.billNo, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Text(
                      '${detail.customerName} · ${detail.deviceLabels.isEmpty ? detail.serviceNo : detail.deviceLabels.first}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(money(detail.bill.total), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  paid ? 'Paid' : 'Due',
                  style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
