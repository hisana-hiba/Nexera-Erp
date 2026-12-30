import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/layout/responsive.dart';
import '../core/model/collect_bill.dart';
import '../core/model/details.dart';
import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../features/billing/viewmodel/billing_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'cash_pages.dart';
import 'collect_bill_view.dart';
import 'kit.dart';
import 'posted_bill_widgets.dart';
import 'return_pages.dart';

class ServiceBillsPage extends StatefulWidget {
  const ServiceBillsPage({super.key, this.embedded = true});
  final bool embedded;

  @override
  State<ServiceBillsPage> createState() => _ServiceBillsPageState();
}

class _ServiceBillsPageState extends State<ServiceBillsPage> {
  var _tab = 0;
  var _searchOpen = false;
  var _loading = true;
  String? _error;
  var _readyCustomers = 0;
  var _readyDevices = 0;
  List<BillDetail> _bills = [];
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final branchId = context.read<SessionViewModel>().branchId;
      final results = await Future.wait([
        repo.listBills(branchId: branchId),
        repo.readyToBill(branchId: branchId),
      ]);
      if (!mounted) return;
      setState(() {
        _bills = results[0] as List<BillDetail>;
        final ready = results[1] as ReadyToBill;
        _readyCustomers = ready.customers;
        _readyDevices = ready.devices;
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

  String _status(ServiceBill bill) {
    if (bill.fullyReversed) return 'Reversed';
    switch (bill.paymentStatus) {
      case BillPaymentStatus.paid:
        return 'Paid';
      case BillPaymentStatus.partial:
        return 'Partial';
      case BillPaymentStatus.unpaid:
        return 'Unpaid';
    }
  }

  bool _visible(BillDetail bill) {
    final status = _status(bill.bill);
    final statusOk = switch (_tab) {
      1 => status == 'Unpaid',
      2 => status == 'Partial',
      3 => status == 'Paid',
      _ => true,
    };
    final query = _search.text.trim().toLowerCase();
    final textOk = query.isEmpty ||
        bill.bill.billNo.toLowerCase().contains(query) ||
        bill.customerName.toLowerCase().contains(query) ||
        bill.serviceNo.toLowerCase().contains(query);
    return statusOk && textOk;
  }

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final bill in _bills)
        if (_visible(bill)) bill,
    ];
    final body = NexRefresh(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: NexLayout.pagePadding(context),
        children: [
          NexCard(
            onTap: () => nexOpenFull(context, const CreateBillPage()),
            child: Row(
              children: [
                              const Icon(Icons.laptop_mac, color: AppColors.primary),
              const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_readyDevices devices ready to bill',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '$_readyCustomers customers',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          if (_searchOpen) ...[
            const SizedBox(height: 10),
          TextField(
            controller: _search,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            decoration: const InputDecoration(
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              hintText: 'Bill number or customer',
              hintStyle: TextStyle(
                color: Color(0xFF9AA1AE),
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: 20,
                color: Color(0xFF9AA1AE),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: Color(0xFFE3E5EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: Color(0xFFE3E5EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: AppColors.primary, width: 1.2),
              ),
            ),
          ),
          ],
          const SizedBox(height: 10),
                  if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 28),
            child: Text(
              _error!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 28),
            child: Text(
              'No bills match.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
          else
            for (final bill in visible)
              _BillRow(
                bill.bill.billNo,
                billId: bill.bill.id,
                _status(bill.bill),
                bill.bill.fullyReversed
                    ? NexTone.amber
                    : switch (bill.bill.paymentStatus) {
                        BillPaymentStatus.paid => NexTone.green,
                        BillPaymentStatus.partial => NexTone.amber,
                        BillPaymentStatus.unpaid => NexTone.red,
                      },
                bill.customerName,
                formatDate(bill.bill.createdAt),
                money(bill.bill.total),
                money(bill.bill.outstanding),
                bill.bill.paymentStatus == BillPaymentStatus.paid
                    ? const Color(0xFF16A34A)
                    : AppColors.primary,
                onTap: () => nexOpenFull(
                  context,
                  CollectCashPage(
                    billId: bill.bill.id,
                    code: bill.bill.billNo,
                    customer: bill.customerName,
                    total: bill.bill.total,
                    paid: bill.bill.paid,
                    outstanding: bill.bill.outstanding,
                  ),
                ),
              ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Service bills'),
        actions: [
          if (MediaQuery.sizeOf(context).width < 400)
            IconButton(
              tooltip: 'Create bill',
              onPressed: () => nexOpenFull(context, const CreateBillPage()),
              icon: const Icon(Icons.add),
            )
          else
            FilledButton.icon(
              onPressed: () => nexOpenFull(context, const CreateBillPage()),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Create bill'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Search',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) _search.clear();
            }),
            icon: Icon(
              Icons.search,
              color: _searchOpen ? AppColors.primary : AppColors.ink,
            ),
          ),
          IconButton(
            tooltip: 'Filter',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: const EdgeInsets.only(right: 8),
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              nexPick(
                context,
                title: 'Filter bills',
                options: const ['All', 'Unpaid', 'Partial', 'Paid'],
                onPick: (value) => setState(
                  () => _tab = const [
                    'All',
                    'Unpaid',
                    'Partial',
                    'Paid',
                  ].indexOf(value),
                ),
              );
            },
            icon: Icon(
              Icons.filter_alt_outlined,
              color: _tab == 0 ? AppColors.ink : AppColors.primary,
            ),
          ),
        ],
      ),
      body: NexResponsiveBody(child: body),
      bottomNavigationBar: widget.embedded
          ? SafeArea(
              child: NexResponsiveBody(
                expand: false,
                child: Padding(
                padding: EdgeInsets.fromLTRB(
                  NexLayout.gutter(context),
                  0,
                  NexLayout.gutter(context),
                  8,
                ),
                child: NexButton(
                  'Cash collection',
                  icon: Icons.account_balance_wallet_outlined,
                  onPressed: () => nexOpen(context, const CashCollectionPage()),
                ),
                ),
              ),
            )
          : null,
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow(
    this.code,
    this.status,
    this.tone,
    this.customer,
    this.date,
    this.total,
    this.due,
    this.dueColor, {
    this.billId = '',
    this.onTap,
  });
  final String code;
  final String billId;
  final String status;
  final NexTone tone;
  final String customer;
  final String date;
  final String total;
  final String due;
  final Color dueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NexCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        code,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      NexPill(status, tone: tone),
                    ],
                  ),
                  Text(
                    customer,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  Text(
                    date,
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
                  'Total $total',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  'Due $due',
                  style: TextStyle(
                    color: dueColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => nexOpenFull(
                        context,
                        BillDetailPage(code: code, billId: billId),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        foregroundColor: AppColors.primary,
                      ),
                      child: const Text('View'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class CreateBillPage extends StatefulWidget {
  const CreateBillPage({super.key});

  @override
  State<CreateBillPage> createState() => _CreateBillPageState();
}

class _CreateBillPageState extends State<CreateBillPage> {
  final _customer = TextEditingController();
  var _branch = '';
  DateTime _date = DateTime.now();
  var _loading = true;
  String? _error;
  List<Branch> _branches = [];
  List<ReadyCustomerRow> _customers = [];
  ReadyCustomerRow? _selectedCustomer;
  final _selectedIds = <String>{};

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final branchId = context.read<SessionViewModel>().branchId;
      final branches = await repo.branches();
      final customers = await repo.readyCustomerRows(branchId: branchId);
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _customers = customers;
        _branch = branches.isEmpty ? '' : branches.first.name;
        if (customers.isNotEmpty) _choose(customers.first);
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

  void _choose(ReadyCustomerRow customer) {
    _selectedCustomer = customer;
    _customer.text = customer.label;
    if (customer.branchName.isNotEmpty) _branch = customer.branchName;
    _selectedIds
      ..clear()
      ..addAll(customer.devices.map((device) => device.id));
  }

  List<ReadyDevice> get _devices => _selectedCustomer?.devices ?? const [];

  List<ReadyDevice> get _picked => [
        for (final device in _devices)
          if (_selectedIds.contains(device.id)) device,
      ];

  @override
  void dispose() {
    _customer.dispose();
    super.dispose();
  }

  String get _dateLabel =>
      '${_date.day} ${_months[_date.month - 1]} ${_date.year}';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked == null) return;
    setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    final devices = picked.length;
    final total = picked.fold<double>(0, (sum, device) => sum + device.amount);
    final deviceLabel = devices == 1 ? 'device' : 'devices';
    final jobLabel = devices == 1 ? 'job' : 'jobs';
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
          icon: const Icon(
            Icons.chevron_left_rounded,
            size: 28,
            color: AppColors.ink,
          ),
        ),
        title: const Text(
          'Create service bill',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: AppColors.ink,
          ),
        ),
      ),
      body: NexResponsiveBody(
        child: Column(
        children: [
          Expanded(
            child: NexRefresh(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: NexLayout.pagePadding(context, bottom: 16),
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE7E9EF)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Customer',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE3E5EB)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _customer,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                  decoration: const InputDecoration(
                                    isCollapsed: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                                onPressed: () => nexPick(
                                  context,
                                  title: 'Customer',
                                  options: _customers.isEmpty
                                      ? const ['No customers ready']
                                      : [
                                          for (final customer in _customers)
                                            customer.label,
                                        ],
                                  onPick: (value) {
                                    final match = _customers
                                        .cast<ReadyCustomerRow?>()
                                        .firstWhere(
                                          (item) => item?.label == value,
                                          orElse: () => null,
                                        );
                                    if (match == null) return;
                                    setState(() => _choose(match));
                                  },
                                ),
                                icon: const Icon(
                                  Icons.search,
                                  size: 20,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Invoice branch',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _BillBox(
                                    onTap: () => nexPick(
                                      context,
                                      title: 'Invoice branch',
                                      options: _branches.isEmpty
                                          ? const ['No branches']
                                          : [
                                              for (final branch in _branches)
                                                branch.name,
                                            ],
                                      onPick: (value) =>
                                          setState(() => _branch = value),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _branch,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 20,
                                          color: Color(0xFF6B7280),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Bill date',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _BillBox(
                                    onTap: _pickDate,
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_outlined,
                                          size: 16,
                                          color: Color(0xFF6B7280),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _dateLabel,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final title = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ready to bill',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 108,
                            height: 3,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ],
                      );
                      final selectAll = TextButton(
                        onPressed: () => setState(() {
                          _selectedIds
                            ..clear()
                            ..addAll(_devices.map((device) => device.id));
                        }),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Select all'),
                      );
                      if (constraints.maxWidth < 280) {
                        return Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          alignment: WrapAlignment.spaceBetween,
                          children: [title, selectAll],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(child: title),
                          selectAll,
                        ],
                      );
                    },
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
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else if (_devices.isEmpty)
                    const Text(
                      'No devices are ready to bill.',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    for (final device in _devices) ...[
                      _JobCard(
                        onTap: () => setState(() {
                          if (_selectedIds.contains(device.id)) {
                            _selectedIds.remove(device.id);
                          } else {
                            _selectedIds.add(device.id);
                          }
                        }),
                        child: Row(
                          children: [
                            _BillCheck(_selectedIds.contains(device.id)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    device.serviceNo.isEmpty
                                        ? device.label
                                        : device.serviceNo,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    device.complaint.isEmpty
                                        ? device.label
                                        : '${device.label} · ${device.complaint}',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            NexPill(money(device.amount), tone: NexTone.amber),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
          ),
          Material(
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$devices $deviceLabel · $devices $jobLabel',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            money(total),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: devices == 0 || _selectedCustomer == null
                          ? null
                          : () => nexOpenFull(
                                context,
                                BillPreviewPage(
                                  customerId: _selectedCustomer!.id,
                                  branchId: _selectedCustomer!
                                          .branchId.isNotEmpty
                                      ? _selectedCustomer!.branchId
                                      : _branches
                                              .cast<Branch?>()
                                              .firstWhere(
                                                (item) => item?.name == _branch,
                                                orElse: () => null,
                                              )
                                              ?.id ??
                                          '',
                                  customerName: _selectedCustomer!.name,
                                  branchName: _branch,
                                  devices: picked,
                                ),
                              ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Review bill'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _BillBox extends StatelessWidget {
  const _BillBox({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _BillCheck extends StatelessWidget {
  const _BillCheck(this.on);
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: on ? AppColors.primary : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: on ? AppColors.primary : const Color(0xFFD0D5DD),
          width: 1.4,
        ),
      ),
      child: on ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7E9EF)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine(this.label, this.amount, {this.bold = false});
  final String label;
  final String amount;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 15 : 14,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: AppColors.ink,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(amount, style: style),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.a, this.b, {this.bold = false});
  final String a;
  final String b;
  final bool bold;
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(a, style: style)),
          Text(b, style: style),
        ],
      ),
    );
  }
}

class EditChargesPage extends StatefulWidget {
  const EditChargesPage({super.key});

  @override
  State<EditChargesPage> createState() => _EditChargesPageState();
}

class _EditChargesPageState extends State<EditChargesPage> {
  var _byComplaint = true;

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Edit bill charges',
      footer: NexButton(
        'Apply charges',
        onPressed: () => Navigator.pop(context),
      ),
      body: Column(
        children: [
          const NexCard(
            child: Row(
              children: [
                Icon(Icons.smartphone, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  'Device charges',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Parts', style: TextStyle(fontWeight: FontWeight.w800)),
                Row(
                  children: [
                    Icon(Icons.memory),
                    SizedBox(width: 8),
                    Expanded(child: Text('Parts')),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        decoration: InputDecoration(hintText: 'Amount'),
                      ),
                    ),
                  ],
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
                  'Service charge',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _Mode(
                        'By complaint',
                        _byComplaint,
                        () => setState(() => _byComplaint = true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Mode(
                        'Single charge',
                        !_byComplaint,
                        () => setState(() => _byComplaint = false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(Icons.build_outlined),
                    SizedBox(width: 8),
                    Expanded(child: Text('Service')),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        decoration: InputDecoration(hintText: 'Amount'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
            child: Row(
              children: [
                Icon(Icons.layers_outlined),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'GST',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                NexPill('From bill', tone: NexTone.green),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Summary',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                _Line('Subtotal', money(0)),
                _Line('Tax', money(0)),
                const Divider(),
                _Line('Total', money(0), bold: true),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexLink(
            'Manage warranty',
            icon: Icons.shield_outlined,
            onTap: () => nexOpenFull(context, const WarrantyPage()),
          ),
        ],
      ),
    );
  }
}

class _Mode extends StatelessWidget {
  const _Mode(this.label, this.on, this.tap);
  final String label;
  final bool on;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: tap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: on ? AppColors.primary : AppColors.line,
            width: on ? 1.4 : 1,
          ),
          color: on ? AppColors.soft : Colors.white,
        ),
        child: Row(
          children: [
            Icon(
              on ? Icons.radio_button_checked : Icons.radio_button_off,
              color: on ? AppColors.primary : AppColors.muted,
              size: 18,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BillPreviewPage extends StatefulWidget {
  const BillPreviewPage({
    super.key,
    this.customerId = '',
    this.branchId = '',
    this.customerName = '',
    this.branchName = '',
    this.devices = const [],
  });

  final String customerId;
  final String branchId;
  final String customerName;
  final String branchName;
  final List<ReadyDevice> devices;

  @override
  State<BillPreviewPage> createState() => _BillPreviewPageState();
}

class _BillPreviewPageState extends State<BillPreviewPage> {
  var _discount = 0;
  var _coupon = 'None';
  var _saving = false;
  BillPreview? _preview;
  final _flat = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    final entryId = widget.devices.isEmpty ? '' : widget.devices.first.entryId;
    if (entryId.isEmpty) return;
    try {
      final preview = await context.read<ErpRepository>().previewBill(
            entryId,
            0,
          );
      if (!mounted) return;
      setState(() => _preview = preview);
    } catch (_) {}
  }

  double get _subtotal {
    final preview = _preview;
    if (preview != null && preview.subtotal > 0) return preview.subtotal;
    return widget.devices.fold<double>(0, (sum, device) => sum + device.amount);
  }

  double get _discountAmount {
    if (_discount == 1) return double.tryParse(_flat.text.trim()) ?? 0;
    if (_discount == 2)
      return _subtotal * ((double.tryParse(_flat.text.trim()) ?? 0) / 100);
    return 0;
  }

  double get _tax => _preview?.taxAmount ?? 0;

  double get _total {
    final base = _subtotal - _discountAmount;
    final safe = base < 0 ? 0.0 : base;
    if (_preview != null && _discountAmount == 0) return _preview!.total;
    return safe + (_discountAmount == 0 ? _tax : 0);
  }

  Future<void> _generate() async {
    if (widget.customerId.isEmpty ||
        widget.branchId.isEmpty ||
        widget.devices.isEmpty) {
      nexToast(context, 'Choose a customer, branch and at least one device.');
      return;
    }
    setState(() => _saving = true);
    try {
      final bill = await context.read<ErpRepository>().generateConsolidated(
            customerId: widget.customerId,
            branchId: widget.branchId,
            itemIds: [for (final device in widget.devices) device.id],
            discount: _discountAmount,
            discountType: _discount == 2 ? 'PERCENT' : 'FLAT',
          );
      if (!mounted) return;
      nexOpenFull(context, BillDetailPage(code: bill.billNo, billId: bill.id));
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _flat.dispose();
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
          icon: const Icon(
            Icons.chevron_left_rounded,
            size: 28,
            color: AppColors.ink,
          ),
        ),
        title: const Text(
          'Bill preview',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.ink,
          ),
        ),
      ),
      body: NexResponsiveBody(
        child: NexRefresh(
        onRefresh: _loadPreview,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: NexLayout.pagePadding(context, bottom: 16),
          children: [
            _PreviewCard(
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFFFE4EC),
                    child:
                        Icon(Icons.person, size: 18, color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.customerName.isEmpty ? 'Customer' : widget.customerName}${widget.branchName.isEmpty ? '' : ' · ${widget.branchName}'}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.devices.isEmpty
                              ? 'No devices selected'
                              : widget.devices
                                  .map(
                                    (device) => device.serviceNo.isEmpty
                                        ? device.label
                                        : '${device.serviceNo} · ${device.label}',
                                  )
                                  .join(', '),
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
            ),
            const SizedBox(height: 10),
            _PreviewCard(
              child: Column(
                children: [
                  if (_preview != null && _preview!.devices.isNotEmpty)
                    for (final device in _preview!.devices)
                      for (final line in device.lines) ...[
                        _ChargeRow(
                          Icons.build_outlined,
                          line.label,
                          money(line.amount),
                        ),
                        const SizedBox(height: 10),
                      ]
                  else
                    for (final device in widget.devices) ...[
                      _ChargeRow(
                        Icons.devices_outlined,
                        device.serviceNo.isEmpty
                            ? device.label
                            : '${device.serviceNo} · ${device.label}',
                        money(device.amount),
                      ),
                      const SizedBox(height: 10),
                    ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, color: Color(0xFFE7E9EF)),
                  ),
                  _MoneyLine('Subtotal', money(_subtotal), bold: true),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _PreviewCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Discount',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE3E5EB)),
                    ),
                    child: Row(
                      children: [
                        _DiscountSeg(
                          'None',
                          _discount == 0,
                          () => setState(() => _discount = 0),
                        ),
                        if (_discount != 0 && _discount != 1)
                          const _SegDivider(),
                        _DiscountSeg(
                          'Flat',
                          _discount == 1,
                          () => setState(() => _discount = 1),
                        ),
                        if (_discount != 1 && _discount != 2)
                          const _SegDivider(),
                        _DiscountSeg(
                          '%',
                          _discount == 2,
                          () => setState(() => _discount = 2),
                        ),
                      ],
                    ),
                  ),
                  if (_discount != 0) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _flat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: _discount == 2 ? 'Percent' : 'Amount',
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Loyalty coupon',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  _BillBox(
                    onTap: () => nexPick(
                      context,
                      title: 'Loyalty coupon',
                      options: const ['None'],
                      onPick: (value) => setState(() => _coupon = value),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _coupon,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: Color(0xFF6B7280),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _PreviewCard(
              onTap: () => nexOpenFull(context, const WarrantyPage()),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined,
                      size: 20, color: Color(0xFF3A4150)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Warranty & return coverage',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    'Manage',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: AppColors.primary),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _PreviewCard(
              child: Column(
                children: [
                  _MoneyLine(
                    _preview?.taxName.isNotEmpty == true
                        ? _preview!.taxName
                        : 'Tax',
                    money(_tax),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Bill total',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    money(_total),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  '${widget.devices.length} device${widget.devices.length == 1 ? '' : 's'} · ${formatDate(DateTime.now())}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _generate,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(_saving ? 'Generating…' : 'Generate bill'),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9EF)),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: box,
      ),
    );
  }
}

class _ChargeRow extends StatelessWidget {
  const _ChargeRow(this.icon, this.label, this.amount);
  final IconData icon;
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF4B5160)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          amount,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _DiscountSeg extends StatelessWidget {
  const _DiscountSeg(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          margin: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF1F5) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected ? AppColors.primary : const Color(0xFFC5CAD3),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegDivider extends StatelessWidget {
  const _SegDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 18, color: const Color(0xFFE3E5EB));
  }
}

class EntryBillingPage extends StatefulWidget {
  const EntryBillingPage({
    super.key,
    required this.entryId,
    this.serviceNo = '',
  });

  final String entryId;
  final String serviceNo;

  @override
  State<EntryBillingPage> createState() => _EntryBillingPageState();
}

class _EntryBillingPageState extends State<EntryBillingPage> {
  var _loading = true;
  String? _error;
  List<ServiceBill> _bills = [];
  List<EntryBillable> _billable = [];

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
      var entryId = widget.entryId;
      if (entryId.isEmpty && widget.serviceNo.isNotEmpty) {
        entryId = (await repo.entryByServiceNo(widget.serviceNo)).entry.id;
      }
      if (entryId.isEmpty) {
        throw Exception('This job card could not be found.');
      }
      final bills = <ServiceBill>[];
      for (final bill in await repo.entryBills(entryId)) {
        if (bill.lines.isNotEmpty || bill.id.isEmpty) {
          bills.add(bill);
          continue;
        }
        try {
          bills.add((await repo.getBill(bill.id)).bill);
        } catch (_) {
          bills.add(bill);
        }
      }
      final billable = await repo.entryBillable(entryId);
      if (!mounted) return;
      setState(() {
        _bills = bills;
        _billable = billable;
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

  String _status(ServiceBill bill) {
    if (bill.fullyReversed) return 'Reversed';
    switch (bill.paymentStatus) {
      case BillPaymentStatus.paid:
        return 'Paid';
      case BillPaymentStatus.partial:
        return 'Partial';
      case BillPaymentStatus.unpaid:
        return 'Unpaid';
    }
  }

  @override
  Widget build(BuildContext context) {
    final billed = _bills.fold<double>(0, (sum, bill) => sum + bill.total);
    final paid = _bills.fold<double>(0, (sum, bill) => sum + bill.paid);
    final due = _bills.fold<double>(0, (sum, bill) => sum + bill.outstanding);
    return NexScaffold(
      title:
          widget.serviceNo.isEmpty ? 'Billing' : 'Billing ${widget.serviceNo}',
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NexCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Billing',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Generate and collect bills per device',
                            style:
                                TextStyle(color: AppColors.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 10),
                          _BillFact('Billed', money(billed)),
                          _BillFact('Paid', money(paid)),
                          _BillFact('Due', money(due)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_billable.isNotEmpty)
                      NexCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Devices',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            for (final device in _billable)
                              _BillFact(
                                device.label.trim().isEmpty ||
                                        device.label == 'Device'
                                    ? (widget.serviceNo.isEmpty
                                        ? 'Device'
                                        : widget.serviceNo)
                                    : device.label,
                                device.canBill
                                    ? 'Ready to bill'
                                    : (device.reason.isEmpty
                                        ? 'Billed'
                                        : device.reason),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                                    if (_bills.isEmpty)
                  const Text(
                    'No bills yet.',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                    else
                      for (final bill in _bills)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: NexCard(
                            onTap: () => nexOpenFull(
                              context,
                              BillDetailPage(
                                  code: bill.billNo, billId: bill.id),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        bill.billNo,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    NexPill(
                                      _status(bill),
                                      tone: bill.fullyReversed
                                          ? NexTone.amber
                                          : bill.paymentStatus ==
                                                  BillPaymentStatus.paid
                                              ? NexTone.green
                                              : bill.paymentStatus ==
                                                      BillPaymentStatus.partial
                                                  ? NexTone.amber
                                                  : NexTone.red,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _BillFact('Invoice total', money(bill.total)),
                                _BillFact('Paid', money(bill.paid)),
                                _BillFact(
                                    'Balance due', money(bill.outstanding)),
                                if (bill.lines.isNotEmpty)
                                  for (final line in bill.lines)
                                    _BillFact(line.label, money(line.amount)),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
    );
  }
}

class _BillFact extends StatelessWidget {
  const _BillFact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class BillDetailPage extends StatefulWidget {
  const BillDetailPage({super.key, this.code = '', this.billId = ''});
  final String code;
  final String billId;

  @override
  State<BillDetailPage> createState() => _BillDetailPageState();
}

class _BillDetailPageState extends State<BillDetailPage> {
  late final BillDetailViewModel _model;
  var _billReload = 0;

  @override
  void initState() {
    super.initState();
    _model = BillDetailViewModel(
      context.read<ErpRepository>(),
      widget.billId,
      code: widget.code,
    );
    _model.addListener(_onModel);
    _model.load();
  }

  void _onModel() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _model.removeListener(_onModel);
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detail = _model.detail;
    final bill = detail?.bill;
    final title =
        bill == null || bill.billNo.isEmpty ? widget.code : bill.billNo;
    final deviceId = _billDeviceId(bill);
    final canOpenCollect = bill != null &&
        (bill.entryId.isNotEmpty || detail?.serviceNo.isNotEmpty == true);
    return NexScaffold(
      title: title.isEmpty ? 'Collect & Bill' : 'Bill $title',
      onRefresh: () async {
        await _model.load(silent: true);
        if (mounted) setState(() => _billReload++);
      },
      body: _model.loading
          ? const Center(child: CircularProgressIndicator())
          : _model.error != null || detail == null || bill == null
              ? Text(
                  _model.error ?? 'This bill could not be found.',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : Column(
                  children: [
                    NexCard(
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  detail.customerName.isEmpty
                                      ? bill.customerName
                                      : detail.customerName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (detail.customerPhone.isNotEmpty)
                                  Text(
                                    detail.customerPhone,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                if (detail.customerAddress.isNotEmpty)
                                  Text(
                                    detail.customerAddress,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                Text(
                                  '${formatDate(bill.createdAt)}${detail.branchName.isEmpty ? '' : ' · ${detail.branchName}'}',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          NexPill(
                            billStatusLabel(bill),
                            tone: bill.fullyReversed
                                ? NexTone.amber
                                : bill.paymentStatus == BillPaymentStatus.paid
                                    ? NexTone.green
                                    : bill.paymentStatus ==
                                            BillPaymentStatus.partial
                                        ? NexTone.amber
                                        : NexTone.red,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (canOpenCollect)
                      CollectBillView(
                        deviceId: deviceId,
                        entryId: bill.entryId,
                        serviceNo: detail.serviceNo,
                        title: detail.deviceLabels.isEmpty
                            ? ''
                            : detail.deviceLabels.first,
                        customer: detail.customerName,
                        branch: detail.branchName,
                        showSummary: true,
                        onChanged: () async => _model.load(),
                        reloadToken: _billReload,
                      )
                    else ...[
                      PostedBillCard(bill: bill),
                      const SizedBox(height: 8),
                      WarrantyDetailsCard(bill: bill),
                    ],
                  ],
                ),
    );
  }

  String _billDeviceId(ServiceBill? bill) {
    if (bill == null) return '';
    for (final line in bill.lines) {
      if (line.itemId.isNotEmpty) return line.itemId;
    }
    if (bill.deviceIds.isNotEmpty) return bill.deviceIds.first;
    return '';
  }
}
