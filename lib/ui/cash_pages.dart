import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/model/details.dart';
import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'billing_pages.dart';
import 'collect_bill_view.dart';
import 'kit.dart';

class CashCollectionPage extends StatefulWidget {
  const CashCollectionPage({super.key});

  @override
  State<CashCollectionPage> createState() => _CashCollectionPageState();
}

class _CashCollectionPageState extends State<CashCollectionPage> {
  var _loading = true;
  String? _error;
  var _branch = '';
  var _branches = <Branch>[];
  var _query = '';
  List<BillDetail> _bills = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final branchId = context.read<SessionViewModel>().branchId;
      final branches = await repo.branches();
      final bills = await repo.listOutstandingServiceBills(branchId: branchId);
      if (!mounted) return;
      var selected = '';
      for (final branch in branches) {
        if (branch.id == branchId) {
          selected = branch.name;
          break;
        }
      }
      if (selected.isEmpty && branches.length == 1)
        selected = branches.first.name;
      setState(() {
        _branches = branches;
        _branch = selected;
        _bills = bills;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final bill in _bills)
        if (_branch.isEmpty ||
            bill.branchName.isEmpty ||
            bill.branchName == _branch)
          if (query.isEmpty ||
              bill.bill.billNo.toLowerCase().contains(query) ||
              bill.customerName.toLowerCase().contains(query) ||
              bill.customerPhone.toLowerCase().contains(query) ||
              bill.serviceNo.toLowerCase().contains(query))
            bill,
    ];
    return NexScaffold(
      title: 'Cash collection',
      onRefresh: _load,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Outstanding service bills',
            style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          NexSelect(
            value: _branch.isEmpty ? 'Branch' : _branch,
            icon: NexIcons.storefrontOutlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branches.isEmpty
                  ? const ['No branches']
                  : [for (final branch in _branches) branch.name],
              onPick: (value) => setState(() => _branch = value),
            ),
          ),
          const SizedBox(height: 8),
          NexSearch(
            hint: 'Bill no., customer or phone',
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 10),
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
          else if (visible.isEmpty)
            const Text(
              'No outstanding bills.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            )
          else
            for (final bill in visible)
              _Due(
                '${bill.bill.billNo} · ${bill.customerName}',
                bill.deviceLabels.isEmpty
                    ? bill.serviceNo
                    : bill.deviceLabels.join(', '),
                bill.bill.paymentStatus == BillPaymentStatus.partial
                    ? 'Partial'
                    : 'Unpaid',
                bill.bill.paymentStatus == BillPaymentStatus.partial
                    ? NexTone.amber
                    : NexTone.red,
                money(bill.bill.outstanding),
                () => nexOpenFull(
                  context,
                  CollectCashPage(
                    billId: bill.bill.id,
                    code: bill.bill.billNo,
                    customer: bill.customerName,
                    branch: bill.branchName,
                    total: bill.bill.total,
                    paid: bill.bill.paid,
                    outstanding: bill.bill.outstanding,
                  ),
                ),
              ),
          const SizedBox(height: 8),
          NexCard(
            onTap: () => nexOpenFull(context, const CollectionHistoryPage()),
            child: const Row(
              children: [
                Icon(NexIcons.receiptLongOutlined),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Collection history',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CollectionHistoryPage extends StatefulWidget {
  const CollectionHistoryPage({super.key});

  @override
  State<CollectionHistoryPage> createState() => _CollectionHistoryPageState();
}

class _CollectionHistoryPageState extends State<CollectionHistoryPage> {
  var _loading = true;
  String? _error;
  var _receipts = <CashReceiptSummary>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final receipts = await context.read<ErpRepository>().listCashReceipts();
      if (!mounted) return;
      setState(() {
        _receipts = receipts;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Collection history',
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Text(
              _error!,
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w500,
              ),
            )
          : _receipts.isEmpty
          ? const Text(
              'No receipts yet.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            )
          : Column(
              children: [
                for (final receipt in _receipts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: NexCard(
                      onTap: () => nexOpenFull(
                        context,
                        CashReceiptPage(
                          amount: receipt.amount,
                          code: receipt.billNo.isEmpty
                              ? receipt.referenceNo
                              : receipt.billNo,
                          customer: receipt.party,
                          receiptNo: receipt.voucherNo,
                          history: true,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  receipt.voucherNo.isEmpty
                                      ? 'Receipt'
                                      : receipt.voucherNo,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  [
                                    if (receipt.party.isNotEmpty) receipt.party,
                                    if (receipt.billNo.isNotEmpty)
                                      receipt.billNo,
                                    formatDate(receipt.voucherDate),
                                  ].join(' · '),
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            money(receipt.amount),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Due extends StatelessWidget {
  const _Due(
    this.title,
    this.device,
    this.status,
    this.tone,
    this.amount,
    this.onTap,
  );
  final String title;
  final String device;
  final String status;
  final NexTone tone;
  final String amount;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    device,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  NexPill(status, tone: tone),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  'Outstanding',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                Text(
                  amount,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class CollectCashPage extends StatefulWidget {
  const CollectCashPage({
    super.key,
    this.billId = '',
    this.code = '',
    this.customer = '',
    this.branch = '',
    this.total = 0,
    this.paid = 0,
    this.outstanding = 0,
  });
  final String billId;
  final String code;
  final String customer;
  final String branch;
  final double total;
  final double paid;
  final double outstanding;

  @override
  State<CollectCashPage> createState() => _CollectCashPageState();
}

class _CollectCashPageState extends State<CollectCashPage> {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  var _loading = true;
  String? _error;
  late double _total = widget.total;
  late double _paid = widget.paid;
  late double _outstanding = widget.outstanding;
  late String _code = widget.code;
  late String _customer = widget.customer;
  late String _branch = widget.branch;
  DateTime _date = DateTime.now();

  double get _value => double.tryParse(_amount.text.trim()) ?? 0;
  double get _remain => (_outstanding - _value).clamp(0, _outstanding);

  @override
  void initState() {
    super.initState();
    if (widget.outstanding > 0) {
      _amount.text = widget.outstanding.toStringAsFixed(2);
    }
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.billId.trim().isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final detail = await context.read<ErpRepository>().getBill(
        widget.billId.trim(),
      );
      if (!mounted) return;
      setState(() {
        _total = detail.bill.total;
        _paid = detail.bill.paid;
        _outstanding = detail.bill.outstanding;
        if (detail.bill.billNo.trim().isNotEmpty) _code = detail.bill.billNo;
        if (detail.customerName.trim().isNotEmpty) {
          _customer = detail.customerName;
        }
        if (detail.branchName.trim().isNotEmpty) _branch = detail.branchName;
        _amount.text = _outstanding > 0 ? _outstanding.toStringAsFixed(2) : '';
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _review() {
    if (widget.billId.isEmpty) {
      nexToast(context, 'Open this screen from an outstanding bill.');
      return;
    }
    if (_value <= 0) {
      nexToast(context, 'Enter the cash received.');
      return;
    }
    if (_value - _outstanding > 0.009) {
      nexToast(context, 'Amount cannot exceed the outstanding balance.');
      return;
    }
    nexOpenFull(
      context,
      ConfirmCollectionPage(
        billId: widget.billId,
        amount: _value,
        remaining: _remain,
        outstanding: _outstanding,
        code: _code,
        customer: _customer,
        branch: _branch,
        date: _date,
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Collect cash',
      onRefresh: _load,
      footer: NexButton(
        'Review collection',
        onPressed: _loading ? null : _review,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const NexIconBadge(NexIcons.build),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Service bill $_code',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  [
                                    if (_customer.isNotEmpty) _customer,
                                    if (_branch.isNotEmpty) _branch,
                                  ].join(', '),
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _CashLine(
                        NexIcons.receiptLongOutlined,
                        AppColors.inkSoft,
                        'Bill total',
                        money(_total),
                      ),
                      const Divider(height: 16, color: AppColors.line),
                      _CashLine(
                        NexIcons.checkCircle,
                        AppColors.success,
                        'Already paid',
                        money(_paid),
                      ),
                      const Divider(height: 16, color: AppColors.line),
                      _CashLine(
                        NexIcons.accountBalanceWalletOutlined,
                        AppColors.primary,
                        'Outstanding',
                        money(_outstanding),
                        valueColor: AppColors.primary,
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cash received',
                        style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          prefixText: '₹ ',
                          prefixStyle: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                          filled: true,
                          fillColor: AppColors.field,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.4,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.6,
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => setState(
                            () =>
                                _amount.text = _outstanding.toStringAsFixed(2),
                          ),
                          child: const Text('Use full balance'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                NexCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Balance after collection',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              money(_remain),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      NexPill(
                        _remain <= 0.009 ? 'Paid' : 'Partial',
                        tone: _remain <= 0.009 ? NexTone.green : NexTone.amber,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                NexCard(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked == null || !mounted) return;
                    setState(() => _date = picked);
                  },
                  child: Row(
                    children: [
                      const Icon(NexIcons.calendarTodayOutlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Date',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              formatDate(_date),
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(NexIcons.expandMore, size: 16, color: AppColors.muted),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Notes (optional)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notes,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          counterText: '',
                          border: OutlineInputBorder(),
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

class _MoneyRow extends StatelessWidget {
  const _MoneyRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: child,
    );
  }
}

class _CashLine extends StatelessWidget {
  const _CashLine(
    this.icon,
    this.iconColor,
    this.label,
    this.value, {
    this.valueColor,
  });
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final amount = Text(
      value,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: valueColor ?? AppColors.ink,
      ),
    );
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
        amount,
      ],
    );
  }
}

class ConfirmCollectionPage extends StatefulWidget {
  const ConfirmCollectionPage({
    super.key,
    this.billId = '',
    this.amount = 0,
    this.remaining = 0,
    this.outstanding = 0,
    this.code = '',
    this.customer = '',
    this.branch = '',
    this.date,
    this.notes = '',
  });
  final String billId;
  final double amount;
  final double remaining;
  final double outstanding;
  final String code;
  final String customer;
  final String branch;
  final DateTime? date;
  final String notes;

  @override
  State<ConfirmCollectionPage> createState() => _ConfirmCollectionPageState();
}

class _ConfirmCollectionPageState extends State<ConfirmCollectionPage> {
  var _checked = true;
  var _busy = false;

  String get _paymentDate {
    final date = widget.date ?? DateTime.now();
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _confirm() async {
    if (widget.billId.isEmpty || widget.amount <= 0) {
      nexToast(context, 'Enter an amount on an open bill.');
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<ErpRepository>().collectCash(
        billId: widget.billId,
        amount: widget.amount,
        clientRequestId:
            'cash-${widget.billId}-${DateTime.now().microsecondsSinceEpoch}',
        narration: widget.notes,
        paymentDate: _paymentDate,
      );
      if (!mounted) return;
      nexOpenFull(
        context,
        CashReceiptPage(
          amount: widget.amount,
          remaining: widget.remaining,
          code: widget.code,
          customer: widget.customer,
          billId: widget.billId,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final collector = context.watch<SessionViewModel>().user?.name ?? '';
    return NexScaffold(
      title: 'Confirm cash collection',
      footer: NexButton(
        _busy ? 'Collecting…' : 'Confirm collection',
        onPressed: _checked && !_busy ? _confirm : null,
      ),
      body: Column(
        children: [
          NexCard(
            child: Row(
              children: [
                const NexIconBadge(NexIcons.build),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.customer.isEmpty ? 'Customer' : widget.customer,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text('Service bill ${widget.code}'),
                      Text(
                        widget.branch,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              children: [
                _Band('Outstanding', money(widget.outstanding), NexTone.red),
                _Band('Cash received', money(widget.amount), NexTone.green),
                _Band('Remaining', money(widget.remaining), NexTone.amber),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(NexIcons.personOutline),
                  title: const Text('Collected by'),
                  subtitle: Text(
                    collector.isEmpty ? 'Signed-in user' : collector,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(NexIcons.calendarTodayOutlined),
                  title: const Text('Date'),
                  subtitle: Text(formatDate(widget.date ?? DateTime.now())),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: NexLink(
              'Edit amount',
              icon: NexIcons.editOutlined,
              onTap: () => Navigator.pop(context),
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: NexCheckRow(
              label: 'I have received the cash.',
              value: _checked,
              onChanged: (v) => setState(() => _checked = v),
            ),
          ),
        ],
      ),
    );
  }
}

class _Band extends StatelessWidget {
  const _Band(this.label, this.value, this.tone);
  final String label;
  final String value;
  final NexTone tone;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          NexPill(value, tone: tone),
        ],
      ),
    );
  }
}

class CashReceiptPage extends StatefulWidget {
  const CashReceiptPage({
    super.key,
    this.amount = 0,
    this.remaining = 0,
    this.code = '',
    this.customer = '',
    this.billId = '',
    this.receiptNo = '',
    this.history = false,
  });
  final double amount;
  final double remaining;
  final String code;
  final String customer;
  final String billId;
  final String receiptNo;
  final bool history;

  @override
  State<CashReceiptPage> createState() => _CashReceiptPageState();
}

class _CashReceiptPageState extends State<CashReceiptPage> {
  var _loading = false;
  String? _error;
  BillDetail? _detail;
  var _payments = <CashPayment>[];

  String get _billId => (_detail?.bill.id ?? widget.billId).trim();
  String get _code {
    final loaded = _detail?.bill.billNo.trim() ?? '';
    if (loaded.isNotEmpty) return loaded;
    return widget.code.trim();
  }

  String get _customer {
    final loaded = (_detail?.customerName ?? _detail?.bill.customerName ?? '')
        .trim();
    if (loaded.isNotEmpty) return loaded;
    return widget.customer.trim();
  }

  double get _amount {
    if (widget.amount > 0) return widget.amount;
    if (_payments.isNotEmpty) {
      return _payments.fold<double>(0, (sum, payment) => sum + payment.amount);
    }
    return _detail?.bill.paid ?? 0;
  }

  double get _remaining => _detail?.bill.outstanding ?? widget.remaining;
  double get _paidTotal => _detail?.bill.paid ?? _amount;

  String get _receiptNo {
    final given = widget.receiptNo.trim();
    if (given.isNotEmpty) return given;
    if (_payments.isNotEmpty) {
      final voucher = _payments.first.receivedBy.trim();
      if (voucher.isNotEmpty && voucher.toUpperCase() != 'PAYMENT') {
        return voucher;
      }
    }
    return _code;
  }

  @override
  void initState() {
    super.initState();
    if (widget.billId.trim().isNotEmpty || widget.code.trim().isNotEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      BillDetail? detail;
      if (widget.billId.trim().isNotEmpty) {
        try {
          detail = await repo.getBill(widget.billId.trim());
        } catch (_) {
          detail = null;
        }
      }
      detail ??= widget.code.trim().isEmpty
          ? null
          : await repo.findBill(widget.code);
      var payments = detail?.bill.payments ?? const <CashPayment>[];
      if (detail != null && detail.bill.id.isNotEmpty) {
        try {
          final settlements = await repo.billSettlements(detail.bill.id);
          if (settlements.isNotEmpty) payments = settlements;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _payments = [...payments];
        _loading = false;
        if (detail == null) _error = 'This bill could not be found.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _openBill() {
    if (_billId.isEmpty && _code.isEmpty) {
      nexToast(context, 'No bill is linked to this receipt.');
      return;
    }
    nexOpenFull(context, BillDetailPage(code: _code, billId: _billId));
  }

  @override
  Widget build(BuildContext context) {
    final missing = _billId.isEmpty && _code.isEmpty && _detail == null;
    return NexScaffold(
      title: 'Cash receipt',
      onRefresh: _load,
      actions: [
        IconButton(
          onPressed: () => nexToast(
            context,
            'Receipt ${_receiptNo.isEmpty ? '' : _receiptNo} sent to printer.',
          ),
          icon: const Icon(NexIcons.printOutlined),
        ),
      ],
      footer: Row(
        children: [
          Expanded(
            child: NexButton(
              'View bill',
              outline: true,
              onPressed: missing ? null : _openBill,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: NexButton(
              'Done',
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : missing
          ? const Text(
              'No bill is linked to this receipt.',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
            )
          : Column(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.successSoft,
                  child: Icon(NexIcons.check, color: AppColors.success, size: 32),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.history || widget.amount <= 0
                      ? 'Payment history'
                      : 'Cash collected',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  money(_amount),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _receiptNo.isEmpty ? 'Receipt' : 'Receipt $_receiptNo',
                  style: const TextStyle(color: AppColors.muted),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(NexIcons.receiptLongOutlined),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _code.isEmpty ? 'Bill' : 'Bill $_code',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _customer.isEmpty ? 'Customer' : _customer,
                                ),
                                Text(
                                  formatDate(
                                    _detail?.bill.createdAt ?? DateTime.now(),
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(),
                      _MoneyRow('Total paid', money(_paidTotal)),
                      _MoneyRow('Outstanding', money(_remaining)),
                      const SizedBox(height: 6),
                      NexPill(
                        _remaining <= 0.009 ? 'Paid' : 'Partially paid',
                        tone: _remaining <= 0.009
                            ? NexTone.green
                            : NexTone.amber,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Payment history',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (_payments.isEmpty)
                        _MoneyRow('Cash', money(_amount))
                      else
                        for (final payment in _payments)
                          _MoneyRow(
                            '${formatDate(payment.at)} · Cash',
                            money(payment.amount),
                          ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class CollectBillHandoverPage extends StatefulWidget {
  const CollectBillHandoverPage({
    super.key,
    this.deviceId = '',
    this.entryId = '',
    this.serviceNo = '',
    this.title = '',
    this.customer = '',
    this.branch = '',
    this.billNo = '',
    this.billId = '',
    this.amount = 0,
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String title;
  final String customer;
  final String branch;
  final String billNo;
  final String billId;
  final double amount;

  @override
  State<CollectBillHandoverPage> createState() =>
      _CollectBillHandoverPageState();
}

class _CollectBillHandoverPageState extends State<CollectBillHandoverPage> {
  var _loading = true;
  String? _error;
  EntryDetail? _entry;
  DeviceContext? _device;
  ServiceBill? _bill;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final detail = await repo.resolveEntry(
        id: widget.entryId,
        serviceNo: widget.serviceNo,
      );
      DeviceContext? match;
      for (final item in detail.devices) {
        if (item.device.id == widget.deviceId) {
          match = item;
          break;
        }
      }
      match ??= detail.devices.isEmpty ? null : detail.devices.first;
      ServiceBill? bill;
      final entryId = detail.entry.id;
      final deviceId = match?.device.id ?? widget.deviceId;
      if (entryId.isNotEmpty) {
        try {
          await repo.ensureBill(entryId);
        } catch (_) {}
        try {
          for (final row in await repo.entryBills(entryId)) {
            if (row.fullyReversed) continue;
            if (!_billCoversDevice(row, deviceId)) continue;
            bill = row.lines.isEmpty && row.id.isNotEmpty
                ? (await repo.getBill(row.id)).bill
                : row;
            break;
          }
        } catch (_) {}
      }
      if (bill == null && widget.billId.trim().isNotEmpty) {
        try {
          bill = (await repo.getBill(widget.billId.trim())).bill;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _entry = detail;
        _device = match;
        _bill = bill;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return NexScaffold(
        title: 'Collect & Bill',
        onRefresh: _load,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return NexScaffold(
        title: 'Collect & Bill',
        onRefresh: _load,
        body: Text(
          _error!,
          style: const TextStyle(
            color: AppColors.danger,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }
    final device = _device?.device;
    final due = _bill?.outstanding ?? 0;
    if (_bill != null && due <= 0.009) {
      return _PaidHandoverView(
        deviceId: device?.id ?? widget.deviceId,
        entryId: _entry?.entry.id ?? widget.entryId,
        serviceNo: widget.serviceNo.isEmpty
            ? (_entry?.entry.serviceNo ?? '')
            : widget.serviceNo,
        title: widget.title,
        customer: widget.customer.isEmpty
            ? (_entry?.customer.name ?? '')
            : widget.customer,
        branch: widget.branch.isEmpty
            ? (_entry?.branch.name ?? '')
            : widget.branch,
        bill: _bill!,
        device: device,
        deviceLabel: _device?.label ?? '',
        rackName: _device?.rackName ?? '',
        onReload: _load,
      );
    }
    return NexScaffold(
      title: 'Collect & Bill',
      onRefresh: _load,
      body: CollectBillView(
        deviceId: widget.deviceId,
        entryId: widget.entryId,
        serviceNo: widget.serviceNo,
        title: widget.title,
        customer: widget.customer,
        branch: widget.branch,
        showSummary: true,
        onChanged: _load,
      ),
    );
  }
}

class _PaidHandoverView extends StatefulWidget {
  const _PaidHandoverView({
    required this.deviceId,
    required this.entryId,
    required this.serviceNo,
    required this.title,
    required this.customer,
    required this.branch,
    required this.bill,
    required this.device,
    required this.deviceLabel,
    required this.rackName,
    required this.onReload,
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String title;
  final String customer;
  final String branch;
  final ServiceBill bill;
  final ServiceDevice? device;
  final String deviceLabel;
  final String rackName;
  final Future<void> Function() onReload;

  @override
  State<_PaidHandoverView> createState() => _PaidHandoverViewState();
}

class _PaidHandoverViewState extends State<_PaidHandoverView> {
  final _notes = TextEditingController();
  var _busy = false;
  late bool _deviceOk = true;
  late bool _customerOk = true;
  late final Map<String, bool> _returned = {
    for (final item in widget.device?.collectedAccessories ?? const [])
      item.id: item.returned,
  };

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  String get _deviceLabel {
    final label = widget.deviceLabel.trim();
    if (label.isNotEmpty) return label;
    if (widget.title.trim().isNotEmpty) return widget.title.trim();
    return 'Device';
  }

  String get _rackLabel {
    final rack = widget.rackName.trim();
    final shelf = widget.device?.shelf?.trim() ?? '';
    if (rack.isEmpty && shelf.isEmpty) return 'No rack assigned';
    if (shelf.isEmpty) return rack;
    if (rack.isEmpty) return shelf;
    return '$rack · Shelf $shelf';
  }

  Future<void> _toggleReturned(CollectedAccessory item, bool value) async {
    setState(() => _returned[item.id] = value);
    try {
      await context.read<ErpRepository>().setCollectedReturned(item.id, value);
    } catch (error) {
      if (!mounted) return;
      setState(() => _returned[item.id] = item.returned);
      nexToast(context, '$error');
    }
  }

  Future<void> _confirm() async {
    if (widget.deviceId.isEmpty) {
      nexToast(context, 'Open this screen from the device to hand over.');
      return;
    }
    final accessories = widget.device?.collectedAccessories ?? const [];
    final pending = [
      for (final item in accessories)
        if (!(_returned[item.id] ?? item.returned)) item.name,
    ];
    if (!_deviceOk || !_customerOk || pending.isNotEmpty) {
      nexToast(context, 'Complete the handover checklist first.');
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = context.read<ErpRepository>();
      for (final item in widget.device?.collectedAccessories ?? const []) {
        final next = _returned[item.id] ?? item.returned;
        if (next != item.returned) {
          await repo.setCollectedReturned(item.id, next);
        }
      }
      await repo.completeHandover(widget.deviceId);
      if (!mounted) return;
      nexToast(context, 'Device handed over.');
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accessories = widget.device?.collectedAccessories ?? const [];
    return NexScaffold(
      title: 'Collect & Bill',
      onRefresh: widget.onReload,
      footer: NexButton(
        _busy ? 'Handing over…' : 'Confirm handover',
        onPressed: _busy ? null : _confirm,
      ),
      body: Column(
        children: [
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.serviceNo.isEmpty
                            ? _deviceLabel
                            : '${widget.serviceNo} · $_deviceLabel',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const NexPill('Ready', tone: NexTone.green),
                  ],
                ),
                const SizedBox(height: 8),
                Text(widget.customer.isEmpty ? 'Customer' : widget.customer),
                Text(
                  widget.branch,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Row(
              children: [
                const Icon(NexIcons.placeOutlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _rackLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Service bill',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      money(widget.bill.total),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(widget.bill.billNo),
                    const SizedBox(width: 8),
                    const NexPill('Paid', tone: NexTone.green),
                  ],
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(NexIcons.receiptLongOutlined),
                  title: const Text('View bill'),
                  trailing: const Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
                  onTap: () => nexOpenFull(
                    context,
                    BillDetailPage(
                      code: widget.bill.billNo,
                      billId: widget.bill.id,
                    ),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(NexIcons.history),
                  title: const Text('Payment history'),
                  trailing: const Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
                  onTap: () => nexOpenFull(
                    context,
                    CashReceiptPage(
                      billId: widget.bill.id,
                      code: widget.bill.billNo,
                      customer: widget.customer,
                      history: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Handover checklist',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                NexCheckRow(
                  label: _deviceLabel,
                  value: _deviceOk,
                  onChanged: (v) => setState(() => _deviceOk = v),
                ),
                for (final item in accessories)
                  NexCheckRow(
                    label: item.name,
                    value: _returned[item.id] ?? item.returned,
                    onChanged: (v) => _toggleReturned(item, v),
                  ),
                NexCheckRow(
                  label: 'Customer confirmed receipt',
                  value: _customerOk,
                  onChanged: (v) => setState(() => _customerOk = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Handover notes',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notes,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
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

class ReturnUnrepairedPage extends StatefulWidget {
  const ReturnUnrepairedPage({
    super.key,
    this.deviceId = '',
    this.entryId = '',
    this.serviceNo = '',
    this.title = '',
    this.customer = '',
    this.complaint = '',
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String title;
  final String customer;
  final String complaint;

  @override
  State<ReturnUnrepairedPage> createState() => _ReturnUnrepairedPageState();
}

class _ReturnUnrepairedPageState extends State<ReturnUnrepairedPage> {
  final _notes = TextEditingController();
  var _loading = true;
  var _busy = false;
  String? _error;
  EntryDetail? _entry;
  DeviceContext? _context;
  ServiceBill? _bill;
  var _received = true;
  final _returned = <String, bool>{};

  @override
  void initState() {
    super.initState();
    _notes.text = '';
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.deviceId.isEmpty &&
        widget.entryId.isEmpty &&
        widget.serviceNo.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final repo = context.read<ErpRepository>();
      final detail = await repo.resolveEntry(
        id: widget.entryId,
        serviceNo: widget.serviceNo,
      );
      DeviceContext? match;
      for (final item in detail.devices) {
        if (item.device.id == widget.deviceId) {
          match = item;
          break;
        }
      }
      match ??= detail.devices.isEmpty ? null : detail.devices.first;
      ServiceBill? bill;
      if (detail.entry.id.isNotEmpty) {
        try {
          final bills = await repo.entryBills(detail.entry.id);
          if (bills.isNotEmpty) bill = bills.first;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _entry = detail;
        _context = match;
        _bill = bill;
        _returned
          ..clear()
          ..addEntries([
            for (final item in match?.device.collectedAccessories ?? const [])
              MapEntry(item.id, item.returned),
          ]);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  String get _title {
    if (widget.title.trim().isNotEmpty) return widget.title.trim();
    final device = _context?.device;
    if (device == null) return 'Device';
    final label = _context?.label ?? 'Device';
    return label;
  }

  String get _customer {
    if (widget.customer.trim().isNotEmpty) return widget.customer.trim();
    return _entry?.customer.name ?? '';
  }

  String get _diagnosis {
    if (widget.complaint.trim().isNotEmpty) return widget.complaint.trim();
    final device = _context?.device;
    if (device == null) return 'No diagnosis recorded.';
    if (device.cantRepairExplanation.trim().isNotEmpty) {
      return device.cantRepairExplanation.trim();
    }
    if (device.diagnosis.trim().isNotEmpty) return device.diagnosis.trim();
    if (device.complaints.isNotEmpty) {
      return device.complaints.map((item) => item.title).join('. ');
    }
    return 'No diagnosis recorded.';
  }

  Future<void> _confirm() async {
    final deviceId = (_context?.device.id ?? widget.deviceId).trim();
    if (deviceId.isEmpty) {
      nexToast(
        context,
        'Open this screen from the device that cannot be repaired.',
      );
      return;
    }
    if (!_received) {
      nexToast(context, 'Confirm that the customer received the device.');
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = context.read<ErpRepository>();
      final device = _context?.device;
      for (final item in device?.collectedAccessories ?? const []) {
        final next = _returned[item.id] ?? item.returned;
        if (next) await repo.setCollectedReturned(item.id, true);
      }
      final atDelivery =
          device?.cantRepair == true ||
          device?.stage == DeviceStage.collectBill;
      if (atDelivery) {
        await repo.handoverUnrepaired(deviceId);
      } else {
        await repo.submitCannotRepair(
          deviceId,
          _notes.text.trim().isEmpty ? _diagnosis : _notes.text.trim(),
        );
      }
      if (!mounted) return;
      nexToast(
        context,
        atDelivery
            ? '${_title.isEmpty ? 'Device' : _title} returned unrepaired.'
            : 'Device sent for unrepaired return.',
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accessories = _context?.device.collectedAccessories ?? const [];
    final due = _bill?.outstanding ?? 0;
    return NexScaffold(
      title: 'Return unrepaired',
      onRefresh: _load,
      footer: NexButton(
        _busy ? 'Saving…' : 'Confirm unrepaired handover',
        onPressed: _busy || _loading ? null : _confirm,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_error != null)
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                _CashCard(
                  child: Row(
                    children: [
                      const _ReturnIcon(
                        NexIcons.laptopMacOutlined,
                        soft: true,
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _customer.isEmpty ? 'Customer' : _customer,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const NexPill('Cannot repair', tone: NexTone.amber),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _ReturnBlock(
                  icon: NexIcons.noteAddOutlined,
                  title: 'Diagnosis',
                  child: Text(
                    _diagnosis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: AppColors.inkSoft,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _ReturnBlock(
                  mark: const _ReturnIcon(
                    NexIcons.circleOutlined,
                    child: _CoinsGlyph(),
                  ),
                  title: 'Billing',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Diagnostic fee',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ),
                          Text(
                            money(_bill?.total ?? 0),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.line,
                        ),
                      ),
                      NexPill(
                        due > 0.009 ? 'Payment due' : 'No payment due',
                        tone: due > 0.009 ? NexTone.amber : NexTone.green,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _ReturnBlock(
                  icon: NexIcons.inventory2Outlined,
                  title: 'Return items',
                  child: Column(
                    children: [
                      _ReturnCheck(
                        _context?.label ?? 'Device',
                        true,
                        () {},
                        icon: NexIcons.laptopMacOutlined,
                      ),
                      for (final item in accessories) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4),
                          child: Divider(
                            height: 1,
                            thickness: 1,
                            color: AppColors.line,
                          ),
                        ),
                        _ReturnCheck(
                          item.name,
                          _returned[item.id] ?? item.returned,
                          () => setState(
                            () => _returned[item.id] =
                                !(_returned[item.id] ?? item.returned),
                          ),
                          icon: NexIcons.inventory2Outlined,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _CashCard(
                  child: _ReturnCheck(
                    'Customer received the device',
                    _received,
                    () => setState(() => _received = !_received),
                    strong: true,
                  ),
                ),
                const SizedBox(height: 10),
                _CashCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          _ReturnIcon(NexIcons.descriptionOutlined),
                          SizedBox(width: 10),
                          Text(
                            'Notes',
                            style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontSize: 18,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notes,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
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

class _ReturnIcon extends StatelessWidget {
  const _ReturnIcon(this.icon, {this.soft = false, this.size = 36, this.child});
  final IconData icon;
  final bool soft;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: soft ? AppColors.soft : AppColors.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child:
          child ??
          Icon(
            icon,
            size: soft ? 22 : 18,
            color: soft ? const Color(0xFF765761) : AppColors.inkSoft,
          ),
    );
  }
}

class _CoinsGlyph extends StatelessWidget {
  const _CoinsGlyph();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: const Size(18, 18), painter: _CoinsPainter());
  }
}

class _CoinsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = AppColors.inkSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final w = size.width;
    final h = size.height;
    final back = Rect.fromCenter(
      center: Offset(w / 2, h * 0.34),
      width: w * 0.78,
      height: h * 0.38,
    );
    final front = Rect.fromCenter(
      center: Offset(w / 2, h * 0.66),
      width: w * 0.78,
      height: h * 0.38,
    );
    canvas.drawOval(back, stroke);
    canvas.drawOval(front, Paint()..color = AppColors.fill);
    canvas.drawOval(front, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ReturnBlock extends StatelessWidget {
  const _ReturnBlock({
    this.icon,
    this.mark,
    required this.title,
    required this.child,
  });
  final IconData? icon;
  final Widget? mark;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _CashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              mark ?? _ReturnIcon(icon ?? NexIcons.circleOutlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 46, top: 8),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _ReturnCheck extends StatelessWidget {
  const _ReturnCheck(
    this.label,
    this.on,
    this.onTap, {
    this.icon,
    this.strong = false,
  });
  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: on ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: on ? AppColors.primary : AppColors.lineStrong,
                  width: 1.4,
                ),
              ),
              child: on
                  ? const Icon(NexIcons.check, size: 14, color: Colors.white)
                  : null,
            ),
            if (icon != null) ...[
              const SizedBox(width: 10),
              Icon(icon, size: 18, color: AppColors.inkSoft),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: strong ? 15 : 14,
                  fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _billCoversDevice(ServiceBill bill, String deviceId) {
  if (deviceId.trim().isEmpty) return true;
  if (bill.lines.any((line) => line.itemId == deviceId)) return true;
  if (bill.deviceIds.contains(deviceId)) return true;
  return bill.deviceIds.isEmpty &&
      bill.lines.every((line) => line.itemId.isEmpty);
}

bool billNeedsFullPayment(Object error) {
  final text = '$error'.toLowerCase();
  return text.contains('requires full payment') ||
      text.contains('collect at least') ||
      text.contains('full_payment_required');
}

Future<bool> collectRequiredAdvance(
  BuildContext context, {
  required String entryId,
  required String customerName,
  required double invoiceAmount,
  required double coveredAmount,
  required double minPay,
  String reason = 'FULL_PAYMENT_REQUIRED',
}) async {
  if (entryId.isEmpty || minPay <= 0.009) return false;
  final collected = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _RequiredAdvanceSheet(
      entryId: entryId,
      customerName: customerName,
      invoiceAmount: invoiceAmount,
      coveredAmount: coveredAmount,
      minPay: minPay,
      reason: reason,
    ),
  );
  return collected == true;
}

class _RequiredAdvanceSheet extends StatefulWidget {
  const _RequiredAdvanceSheet({
    required this.entryId,
    required this.customerName,
    required this.invoiceAmount,
    required this.coveredAmount,
    required this.minPay,
    required this.reason,
  });

  final String entryId;
  final String customerName;
  final double invoiceAmount;
  final double coveredAmount;
  final double minPay;
  final String reason;

  @override
  State<_RequiredAdvanceSheet> createState() => _RequiredAdvanceSheetState();
}

class _RequiredAdvanceSheetState extends State<_RequiredAdvanceSheet> {
  var _loading = true;
  var _saving = false;
  String? _error;
  var _methods = <({String id, String name})>[];
  String _methodId = '';
  String _methodName = '';

  bool get _limitExceeded => widget.reason == 'LIMIT_EXCEEDED';

  @override
  void initState() {
    super.initState();
    _loadMethods();
  }

  Future<void> _loadMethods() async {
    try {
      final repo = context.read<ErpRepository>();
      var branchId = context.read<SessionViewModel>().branchId?.trim() ?? '';
      try {
        final detail = await repo.getEntry(widget.entryId);
        final entryBranch = detail.entry.branchId.trim().isNotEmpty
            ? detail.entry.branchId.trim()
            : detail.branch.id.trim();
        if (entryBranch.isNotEmpty) branchId = entryBranch;
      } catch (_) {}
      final methods = await repo.paymentMethods(branchId: branchId);
      if (!mounted) return;
      ({String id, String name})? cash;
      for (final method in methods) {
        if (method.name.toLowerCase().contains('cash')) {
          cash = method;
          break;
        }
      }
      cash ??= methods.isEmpty ? null : methods.first;
      setState(() {
        _methods = methods;
        _methodId = cash?.id ?? '';
        _methodName = cash?.name ?? '';
        _loading = false;
        if (methods.isEmpty) {
          _error = 'No payment methods are available for this branch.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _pickMethod() async {
    if (_methods.isEmpty) return;
    final picked = await showModalBottomSheet<({String id, String name})>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Payment method',
                style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontSize: 20, fontWeight: FontWeight.w600),
              ),
            ),
            for (final method in _methods)
              ListTile(
                title: Text(method.name),
                trailing: method.id == _methodId
                    ? const Icon(NexIcons.check, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(sheetContext, method),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _methodId = picked.id;
      _methodName = picked.name;
    });
  }

  Future<void> _collect() async {
    if (_methodId.isEmpty) {
      nexToast(context, 'Choose a payment method.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<ErpRepository>().collectEntryAdvance(
        entryId: widget.entryId,
        paymentMethodId: _methodId,
        amount: widget.minPay,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customerName.trim().isEmpty
        ? 'Customer'
        : widget.customerName.trim();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _limitExceeded
                  ? 'Credit limit exceeded'
                  : 'Full payment required',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              _limitExceeded
                  ? '$customer has reached the credit limit. Collect at least ${money(widget.minPay)} as an advance before generating this bill.'
                  : '$customer is a no-credit customer. This service bill must be fully covered before it can be generated.',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            NexCard(
              child: Column(
                children: [
                  _MoneyRow('Bill total', money(widget.invoiceAmount)),
                  _MoneyRow('Existing advance', money(widget.coveredAmount)),
                  _MoneyRow('Remaining payment', money(widget.minPay)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Payment method',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              NexSelect(
                value: _methodName,
                hint: 'Cash / bank',
                icon: NexIcons.paymentsOutlined,
                onTap: _saving ? null : _pickMethod,
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 12),
            NexButton(
              _saving ? 'Collecting…' : 'Collect ${money(widget.minPay)}',
              onPressed: _loading || _saving || _methodId.isEmpty
                  ? null
                  : _collect,
            ),
            const SizedBox(height: 8),
            NexButton(
              'Cancel',
              outline: true,
              onPressed: _saving ? null : () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    );
  }
}
