import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/details.dart';
import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'billing_pages.dart';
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
      final bills = await repo.listBills(query: _query, branchId: branchId);
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _branch = branches.isEmpty ? '' : branches.first.name;
        _bills = bills.where((bill) => bill.bill.outstanding > 0.009).toList();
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
        if (_branch.isEmpty || bill.branchName.isEmpty || bill.branchName == _branch)
          if (query.isEmpty ||
              bill.bill.billNo.toLowerCase().contains(query) ||
              bill.customerName.toLowerCase().contains(query) ||
              bill.serviceNo.toLowerCase().contains(query))
            bill,
    ];
    return NexScaffold(
      title: 'Cash collection',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Outstanding service bills', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          NexSelect(
            value: _branch.isEmpty ? 'Branch' : _branch,
            icon: Icons.storefront_outlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branches.isEmpty ? const ['No branches'] : [for (final branch in _branches) branch.name],
              onPick: (value) => setState(() => _branch = value),
            ),
          ),
          const SizedBox(height: 8),
          NexSearch(hint: 'Bill no., customer or phone', onChanged: (value) => setState(() => _query = value)),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(padding: EdgeInsets.only(top: 24), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))
          else if (visible.isEmpty)
            const Text('No outstanding bills.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))
          else
            for (final bill in visible)
              _Due(
                '${bill.bill.billNo} · ${bill.customerName}',
                bill.deviceLabels.isEmpty ? bill.serviceNo : bill.deviceLabels.join(', '),
                bill.bill.paymentStatus == BillPaymentStatus.partial ? 'Partial' : 'Unpaid',
                bill.bill.paymentStatus == BillPaymentStatus.partial ? NexTone.amber : NexTone.red,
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
        ],
      ),
    );
  }
}

class _Due extends StatelessWidget {
  const _Due(this.title, this.device, this.status, this.tone, this.amount, this.onTap);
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
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(device, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  NexPill(status, tone: tone),
                ],
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('Outstanding', style: TextStyle(color: AppColors.muted, fontSize: 12)), Text(amount, style: const TextStyle(fontWeight: FontWeight.w800))]),
            const Icon(Icons.chevron_right),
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
  String _amount = '';

  @override
  void initState() {
    super.initState();
    if (widget.outstanding > 0) _amount = widget.outstanding.toStringAsFixed(0);
  }

  double get _value => double.tryParse(_amount.isEmpty ? '0' : _amount) ?? 0;
  double get _remain => (widget.outstanding - _value).clamp(0, widget.outstanding);

  void _press(String key) {
    setState(() {
      if (key == '⌫') {
        _amount = _amount.isEmpty ? '' : _amount.substring(0, _amount.length - 1);
      } else if (key == '.' && _amount.contains('.')) {
        return;
      } else if (_amount.replaceAll('.', '').length >= 9) {
        return;
      } else {
        _amount += key;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6F8),
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 56,
        titleSpacing: 0,
        leadingWidth: 40,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.chevron_left_rounded, size: 28, color: AppColors.ink),
        ),
        title: const Text(
          'Collect cash',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: AppColors.ink),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.build, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Service bill ${widget.code}${widget.customer.isEmpty ? '' : ' · ${widget.customer}'}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _CashCard(
              child: Column(
                children: [
                  _CashLine(Icons.receipt_long_outlined, const Color(0xFF4B5160), 'Total', '₹${_money(widget.total)}'),
                  const Divider(height: 16, color: Color(0xFFE7E9EF)),
                  _CashLine(Icons.check_circle, const Color(0xFF16A34A), 'Already paid', '₹${_money(widget.paid)}'),
                  const Divider(height: 16, color: Color(0xFFE7E9EF)),
                  _CashLine(
                    Icons.payments,
                    AppColors.primary,
                    'Outstanding',
                    '₹${_money(widget.outstanding)}',
                    pillColor: const Color(0xFFFFE4EC),
                    valueColor: AppColors.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _CashCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Cash received', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                      TextButton(
                        onPressed: () => setState(() => _amount = widget.outstanding.toStringAsFixed(0)),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        child: const Text('Use full balance'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 52,
                    width: double.infinity,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primary, width: 1.4),
                    ),
                    child: Row(
                      children: [
                        Text('₹${_money(_value)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 2),
                        Container(width: 1.5, height: 24, color: AppColors.ink),
                      ],
                    ),
                  ),
                  const Divider(height: 22, color: Color(0xFFE7E9EF)),
                  _CashLine(
                    Icons.calculate_outlined,
                    const Color(0xFF4B5160),
                    'Balance after collection',
                    '₹${_money(_remain)}',
                    pillColor: const Color(0xFFE7F8EE),
                    valueColor: const Color(0xFF15803D),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: widget.billId.isEmpty
                  ? null
                  : () => nexOpenFull(
                        context,
                        ConfirmCollectionPage(
                          billId: widget.billId,
                          amount: _value,
                          remaining: _remain,
                          outstanding: widget.outstanding,
                          code: widget.code,
                          customer: widget.customer,
                          branch: widget.branch,
                        ),
                      ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              child: const Text('Review collection'),
            ),
            const SizedBox(height: 10),
            Expanded(child: _Keypad(onKey: _press)),
          ],
        ),
      ),
    );
  }

  String _money(num value) => _format(value.toDouble());

  String _format(double value) {
    final text = value.toStringAsFixed(2);
    final parts = text.split('.');
    final whole = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      final fromEnd = whole.length - i;
      buf.write(whole[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1 && whole.length > 3) {
        // Indian grouping is nicer but a simple thousands comma is enough.
      }
    }
    return '${_group(whole)}.${parts[1]}';
  }

  String _group(String whole) {
    final rev = whole.split('').reversed.toList();
    final out = <String>[];
    for (var i = 0; i < rev.length; i++) {
      if (i > 0 && i % 3 == 0) out.add(',');
      out.add(rev[i]);
    }
    return out.reversed.join();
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
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9EF)),
      ),
      child: child,
    );
  }
}

class _CashLine extends StatelessWidget {
  const _CashLine(this.icon, this.iconColor, this.label, this.value, {this.pillColor, this.valueColor});
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color? pillColor;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final amount = Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: valueColor ?? AppColors.ink));
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
        if (pillColor == null)
          amount
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: pillColor, borderRadius: BorderRadius.circular(8)),
            child: amount,
          ),
      ],
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});
  final ValueChanged<String> onKey;
  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', '⌫'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in _rows)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (var i = 0; i < row.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _Key(row[i], onTap: () => onKey(row[i]))),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.label, {required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE7E9EF)),
          ),
          child: label == '⌫'
              ? const Icon(Icons.backspace_outlined, size: 22, color: AppColors.ink)
              : Text(label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        ),
      ),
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
  });
  final String billId;
  final double amount;
  final double remaining;
  final double outstanding;
  final String code;
  final String customer;
  final String branch;

  @override
  State<ConfirmCollectionPage> createState() => _ConfirmCollectionPageState();
}

class _ConfirmCollectionPageState extends State<ConfirmCollectionPage> {
  var _checked = true;
  var _busy = false;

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
        clientRequestId: 'cash-${widget.billId}-${DateTime.now().microsecondsSinceEpoch}',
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
                const CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.build, color: AppColors.primary)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.customer.isEmpty ? 'Customer' : widget.customer, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('Service bill ${widget.code}'),
                      Text(widget.branch, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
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
                ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.person_outline), title: const Text('Collected by'), subtitle: Text(collector.isEmpty ? 'Signed-in user' : collector)),
                ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.calendar_today_outlined), title: const Text('Date'), subtitle: Text(formatDate(DateTime.now()))),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexLink('Edit amount', icon: Icons.edit_outlined, onTap: () => Navigator.pop(context)),
          const SizedBox(height: 8),
          NexCard(child: NexCheckRow(label: 'I have received the cash.', value: _checked, onChanged: (v) => setState(() => _checked = v))),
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
      child: Row(children: [Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))), NexPill(value, tone: tone)]),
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
    this.history = false,
  });
  final double amount;
  final double remaining;
  final String code;
  final String customer;
  final String billId;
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
    final loaded = (_detail?.customerName ?? _detail?.bill.customerName ?? '').trim();
    if (loaded.isNotEmpty) return loaded;
    return widget.customer.trim();
  }

  double get _amount {
    if (widget.amount > 0) return widget.amount;
    if (_payments.isNotEmpty) return _payments.fold<double>(0, (sum, payment) => sum + payment.amount);
    return _detail?.bill.paid ?? 0;
  }

  double get _remaining => _detail?.bill.outstanding ?? widget.remaining;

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
      detail ??= widget.code.trim().isEmpty ? null : await repo.findBill(widget.code);
      var payments = detail?.bill.payments ?? const <CashPayment>[];
      if (detail != null && payments.isEmpty && detail.bill.id.isNotEmpty) {
        try {
          payments = await repo.billSettlements(detail.bill.id);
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
      actions: [IconButton(onPressed: () => nexToast(context, 'Receipt ${_code.isEmpty ? '' : _code} sent to printer.'), icon: const Icon(Icons.print_outlined))],
      footer: Row(
        children: [
          Expanded(child: NexButton('View bill', outline: true, onPressed: missing ? null : _openBill)),
          const SizedBox(width: 8),
          Expanded(child: NexButton('Done', onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst))),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : missing
          ? const Text('No bill is linked to this receipt.', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))
          : Column(
              children: [
                const CircleAvatar(radius: 28, backgroundColor: Color(0xFFDCFCE7), child: Icon(Icons.check, color: Color(0xFF16A34A), size: 32)),
                const SizedBox(height: 8),
                Text(widget.history || widget.amount <= 0 ? 'Payment history' : 'Cash collected', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text(money(_amount), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                Text(_code.isEmpty ? 'Receipt' : 'Receipt $_code', style: const TextStyle(color: AppColors.muted)),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 12),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_code.isEmpty ? 'Bill' : 'Bill $_code', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(_customer.isEmpty ? 'Customer' : _customer),
                      Text(formatDate(_detail?.bill.createdAt ?? DateTime.now()), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      const Divider(),
                      _MoneyRow(widget.history || widget.amount <= 0 ? 'Amount paid' : 'Collected now', money(_amount)),
                      _MoneyRow('Outstanding', money(_remaining)),
                      const SizedBox(height: 6),
                      NexPill(_remaining <= 0.009 ? 'Paid' : 'Partially paid', tone: _remaining <= 0.009 ? NexTone.green : NexTone.amber),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Payment history', style: TextStyle(fontWeight: FontWeight.w800)),
                      if (_payments.isEmpty)
                        _MoneyRow('Cash', money(_amount))
                      else
                        for (final payment in _payments)
                          _MoneyRow('${formatDate(payment.at)} · ${payment.receivedBy}', money(payment.amount)),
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
  State<CollectBillHandoverPage> createState() => _CollectBillHandoverPageState();
}

class _CollectBillHandoverPageState extends State<CollectBillHandoverPage> {
  final _notes = TextEditingController();
  final _checks = [true, true, true];
  static const _labels = ['Device', 'Accessories', 'Customer confirmed receipt'];
  var _loadingBill = false;
  BillDetail? _bill;

  String get _billId => (_bill?.bill.id ?? widget.billId).trim();
  String get _billNo {
    final loaded = _bill?.bill.billNo.trim() ?? '';
    if (loaded.isNotEmpty) return loaded;
    return widget.billNo.trim();
  }

  String get _customer {
    final loaded = (_bill?.customerName ?? _bill?.bill.customerName ?? '').trim();
    if (loaded.isNotEmpty) return loaded;
    return widget.customer.trim();
  }

  String get _branch {
    final loaded = _bill?.branchName.trim() ?? '';
    if (loaded.isNotEmpty) return loaded;
    return widget.branch.trim();
  }

  double get _amount {
    if (_bill != null) {
      return _bill!.bill.outstanding > 0.009 ? _bill!.bill.outstanding : _bill!.bill.total;
    }
    return widget.amount;
  }

  bool get _paid => (_bill?.bill.outstanding ?? 0) <= 0.009 && _bill != null;

  @override
  void initState() {
    super.initState();
    _loadBill();
  }

  Future<void> _loadBill() async {
    setState(() => _loadingBill = true);
    try {
      final repo = context.read<ErpRepository>();
      BillDetail? detail;
      try {
        if (widget.billId.trim().isNotEmpty) {
          detail = await repo.getBill(widget.billId.trim());
        } else if (widget.billNo.trim().isNotEmpty) {
          detail = await repo.findBill(widget.billNo.trim());
        }
      } catch (_) {}
      detail ??= await repo.billForDevice(
        widget.deviceId,
        entryId: widget.entryId,
        serviceNo: widget.serviceNo,
      );
      if (!mounted) return;
      setState(() {
        _bill = detail;
        _loadingBill = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBill = false);
    }
  }

  void _openBill() {
    if (_billId.isEmpty && _billNo.isEmpty) {
      nexToast(context, 'No bill is linked to this device yet.');
      return;
    }
    nexOpenFull(context, BillDetailPage(code: _billNo, billId: _billId));
  }

  void _openHistory() {
    if (_billId.isEmpty && _billNo.isEmpty) {
      nexToast(context, 'No bill is linked to this device yet.');
      return;
    }
    nexOpenFull(
      context,
      CashReceiptPage(
        amount: _bill?.bill.paid ?? 0,
        remaining: _bill?.bill.outstanding ?? 0,
        code: _billNo,
        customer: _customer,
        billId: _billId,
        history: true,
      ),
    );
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6F8),
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 56,
        titleSpacing: 0,
        leadingWidth: 40,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.chevron_left_rounded, size: 28, color: AppColors.ink),
        ),
        title: const Text(
          'Collect & Bill',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: AppColors.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          _CashCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title.isEmpty ? 'Device' : widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 16, color: Color(0xFF6B7280)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_customer.isEmpty ? 'Customer' : _customer, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: () => nexToast(context, _customer.isEmpty ? 'No phone number is on this device.' : 'No phone number is stored for $_customer.'),
                      icon: const Icon(Icons.phone, size: 18, color: AppColors.primary),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.home_outlined, size: 16, color: Color(0xFF6B7280)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_branch.isEmpty ? 'Branch' : _branch, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFE7F8EE), borderRadius: BorderRadius.circular(999)),
                      child: const Text('Ready', style: TextStyle(color: Color(0xFF15803D), fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const _CashCard(
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, size: 18, color: Color(0xFF4B5160)),
                SizedBox(width: 8),
                Text('Location is the rack saved for this device', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _CashCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Service bill', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(_billNo.isEmpty ? (_loadingBill ? 'Loading bill' : 'No bill yet') : _billNo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF4B5160))),
                              const SizedBox(width: 8),
                              _StatusPill(_paid ? 'Paid' : 'Due', paid: _paid),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Text(money(_amount), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ],
                ),
                const Divider(height: 20, color: Color(0xFFE7E9EF)),
                _PinkLink(Icons.description_outlined, 'View bill', _openBill),
                const Divider(height: 8, color: Color(0xFFE7E9EF)),
                _PinkLink(Icons.history, 'Payment history', _openHistory),
                if (!_paid && _billId.isNotEmpty) ...[
                  const Divider(height: 8, color: Color(0xFFE7E9EF)),
                  _PinkLink(
                    Icons.payments_outlined,
                    'Collect cash',
                    () => nexOpenFull(
                      context,
                      CollectCashPage(
                        billId: _billId,
                        code: _billNo,
                        customer: _customer,
                        branch: _branch,
                        total: _bill?.bill.total ?? _amount,
                        paid: _bill?.bill.paid ?? 0,
                        outstanding: _bill?.bill.outstanding ?? _amount,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          _CashCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Handover checklist', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (var i = 0; i < _labels.length; i++)
                  _HandCheck(
                    _labels[i],
                    _checks[i],
                    () => setState(() => _checks[i] = !_checks[i]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _CashCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Handover notes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Container(
                  height: 48,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE3E5EB)),
                  ),
                  child: TextField(
                    controller: _notes,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.ink),
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () async {
              if (widget.deviceId.isEmpty) {
                nexToast(context, 'Open handover from a ready device.');
                return;
              }
              try {
                await context.read<ErpRepository>().completeHandover(widget.deviceId);
                if (!context.mounted) return;
                nexToast(context, '${widget.title.isEmpty ? 'Device' : widget.title} handed over.');
                Navigator.of(context).popUntil((route) => route.isFirst);
              } catch (error) {
                if (!context.mounted) return;
                nexToast(context, '$error');
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            child: const Text('Confirm handover'),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label, {this.paid = true});
  final String label;
  final bool paid;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: paid ? const Color(0xFFE7F8EE) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: paid ? const Color(0xFF15803D) : AppColors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PinkLink extends StatelessWidget {
  const _PinkLink(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(color: AppColors.primary, fontSize: 14, fontWeight: FontWeight.w700))),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

class _HandCheck extends StatelessWidget {
  const _HandCheck(this.label, this.on, this.onTap);
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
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
                border: Border.all(color: on ? AppColors.primary : const Color(0xFFD0D5DD), width: 1.4),
              ),
              child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}

class ReturnUnrepairedPage extends StatefulWidget {
  const ReturnUnrepairedPage({super.key, this.deviceId = '', this.title = '', this.customer = '', this.complaint = ''});

  final String deviceId;
  final String title;
  final String customer;
  final String complaint;

  @override
  State<ReturnUnrepairedPage> createState() => _ReturnUnrepairedPageState();
}

class _ReturnUnrepairedPageState extends State<ReturnUnrepairedPage> {
  final _notes = TextEditingController();
  var _laptop = true;
  var _charger = true;
  var _received = true;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Return unrepaired',
      footer: NexButton('Confirm unrepaired handover', onPressed: () async {
        if (widget.deviceId.isEmpty) {
          nexToast(context, 'Open this screen from the device that cannot be repaired.');
          return;
        }
        try {
          await context.read<ErpRepository>().submitCannotRepair(widget.deviceId, _notes.text.trim().isEmpty ? widget.complaint : _notes.text.trim());
          if (!context.mounted) return;
          nexToast(context, '${widget.title.isEmpty ? 'Device' : widget.title} returned unrepaired.');
          Navigator.of(context).popUntil((route) => route.isFirst);
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        children: [
          _CashCard(
            child: Row(
              children: [
                const _ReturnIcon(Icons.laptop_mac_outlined, soft: true, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title.isEmpty ? 'Device' : widget.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.2)),
                      const SizedBox(height: 2),
                      Text(widget.customer.isEmpty ? 'Customer' : widget.customer, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
                      SizedBox(height: 6),
                      NexPill('Cannot repair', tone: NexTone.amber),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _ReturnBlock(
            icon: Icons.note_add_outlined,
            title: 'Diagnosis',
            child: Text(
              widget.complaint.isEmpty ? 'No diagnosis recorded.' : widget.complaint,
              style: const TextStyle(fontSize: 14, height: 1.35, color: Color(0xFF4B5160), fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 10),
          const _ReturnBlock(
            mark: _ReturnIcon(Icons.circle_outlined, child: _CoinsGlyph()),
            title: 'Billing',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Diagnostic fee', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF3A4150)))),
                    Text('₹0.00', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                NexPill('No payment due', tone: NexTone.green),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _ReturnBlock(
            icon: Icons.inventory_2_outlined,
            title: 'Return items',
            child: Column(
              children: [
                _ReturnCheck('Laptop', _laptop, () => setState(() => _laptop = !_laptop), icon: Icons.laptop_mac_outlined),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                _ReturnCheck('Charger', _charger, () => setState(() => _charger = !_charger), icon: Icons.power),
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
                    _ReturnIcon(Icons.description_outlined),
                    SizedBox(width: 10),
                    Text('Notes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.2)),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  height: 46,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE3E5EB)),
                  ),
                  child: TextField(
                    controller: _notes,
                    maxLines: 1,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.ink),
                    cursorColor: AppColors.primary,
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    ),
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
        color: soft ? const Color(0xFFFFF1F4) : const Color(0xFFF4F2F4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: child ?? Icon(icon, size: soft ? 22 : 18, color: soft ? const Color(0xFF8A6170) : const Color(0xFF3A4150)),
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
      ..color = const Color(0xFF3A4150)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final w = size.width;
    final h = size.height;
    final back = Rect.fromCenter(center: Offset(w / 2, h * 0.34), width: w * 0.78, height: h * 0.38);
    final front = Rect.fromCenter(center: Offset(w / 2, h * 0.66), width: w * 0.78, height: h * 0.38);
    canvas.drawOval(back, stroke);
    canvas.drawOval(front, Paint()..color = const Color(0xFFF4F2F4));
    canvas.drawOval(front, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ReturnBlock extends StatelessWidget {
  const _ReturnBlock({this.icon, this.mark, required this.title, required this.child});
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
              mark ?? _ReturnIcon(icon ?? Icons.circle_outlined),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.2))),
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
  const _ReturnCheck(this.label, this.on, this.onTap, {this.icon, this.strong = false});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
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
                border: Border.all(color: on ? AppColors.primary : const Color(0xFFD0D5DD), width: 1.4),
              ),
              child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
            ),
            if (icon != null) ...[
              const SizedBox(width: 10),
              Icon(icon, size: 18, color: const Color(0xFF4B5160)),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: strong ? 15 : 14, fontWeight: strong ? FontWeight.w700 : FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
