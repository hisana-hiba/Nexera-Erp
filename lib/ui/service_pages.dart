import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/details.dart';
import '../core/model/drafts.dart';
import '../core/model/entities.dart';
import '../core/model/permissions.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'billing_pages.dart';
import 'booking_pages.dart';
import 'cash_pages.dart';
import 'job_pages.dart';
import 'kit.dart';
import 'qc_pages.dart';
import 'repair_pages.dart';
import 'request_pages.dart';
import 'return_pages.dart';
import 'shell_scope.dart';

void openDeviceScan(BuildContext context) {
  final controller = TextEditingController();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Scan device',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Type the service or device number printed on the sticker.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Service number',
                prefixIcon: Icon(Icons.qr_code_scanner),
              ),
            ),
            const SizedBox(height: 12),
            NexButton(
              'Find device',
              onPressed: () async {
                final query = controller.text.trim();
                Navigator.pop(sheetContext);
                if (query.isEmpty) {
                  nexToast(context, 'Enter a service or device number.');
                  return;
                }
                try {
                  final detail = await context
                      .read<ErpRepository>()
                      .entryByServiceNo(query);
                  if (!context.mounted) return;
                  nexOpenFull(
                    context,
                    EntryOverviewPage(
                      entryId: detail.entry.id,
                      code: detail.entry.serviceNo,
                    ),
                  );
                } catch (error) {
                  if (!context.mounted) return;
                  nexToast(context, '$error');
                }
              },
            ),
          ],
        ),
      );
    },
  );
}

class ServiceEntriesPage extends StatefulWidget {
  const ServiceEntriesPage({super.key});

  @override
  State<ServiceEntriesPage> createState() => _ServiceEntriesPageState();
}

class _ServiceEntriesPageState extends State<ServiceEntriesPage> {
  var _tab = 0;
  var _branch = 'All branches';
  var _stage = 'All stages';
  var _query = '';
  var _table = false;
  var _loading = true;
  String? _error;
  var _branchNames = const ['All branches'];
  List<EntrySummary> _entries = [];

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
      final branches = await repo.branches();
      final entries = await repo.listEntries(query: _query);
      if (!mounted) return;
      setState(() {
        _branchNames = [
          'All branches',
          for (final branch in branches) branch.name,
        ];
        _entries = entries;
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

  bool _visible(EntrySummary entry) {
    final open =
        entry.status == EntryStatus.open || entry.status == EntryStatus.ready;
    if (_tab == 1 && !open) return false;
    if (_tab == 2 && open) return false;
    if (_branch != 'All branches' && _branch != entry.branchName) return false;
    final query = _query.trim().toLowerCase();
    if (query.isNotEmpty &&
        !entry.serviceNo.toLowerCase().contains(query) &&
        !entry.customerName.toLowerCase().contains(query) &&
        !entry.devices.any(
          (device) => device.label.toLowerCase().contains(query),
        )) {
      return false;
    }
    if (_stage == 'All stages') return true;
    if (_stage == 'Ready') return entry.status == EntryStatus.ready;
    return entry.devices.any((device) => stageLabel(device.stage) == _stage);
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = context.watch<SessionViewModel>().user?.can(Perm.entryCreate) ?? false;
    final cards = <Widget>[
      for (final entry in _entries)
        if (_visible(entry))
          _EntryCard(
            entryId: entry.id,
            code: entry.serviceNo,
            customer: entry.customerName,
            phone: entry.customerPhone,
            status: entryStatusLabel(entry.status),
            tone:
                entry.status == EntryStatus.ready ||
                    entry.status == EntryStatus.closed
                ? NexTone.green
                : NexTone.blue,
            received:
                'Received ${formatDate(entry.receivedAt)} · ${entry.branchName}',
            canReturn: entry.status == EntryStatus.closed &&
                (context.read<SessionViewModel>().user?.can(Perm.returns) ?? false),
            devices: [
              for (final device in entry.devices)
                _Device(
                  device.label,
                  stageLabel(device.stage),
                  NexTone.blue,
                  Icons.devices_outlined,
                  outline: device.cantRepair || entry.hasCantRepair,
                  kind: '',
                ),
            ],
          ),
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => ShellScope.of(context).select(0),
          icon: const Icon(Icons.chevron_left_rounded, size: 28),
        ),
        title: const Text('Service entries'),
        actions: [
          IconButton(
            onPressed: () {
              _load();
              nexToast(context, 'Entries refreshed.');
            },
            icon: const Icon(Icons.refresh, color: AppColors.ink),
          ),
          if (canCreate)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: () => nexOpenFull(context, const NewEntryPage()),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New entry'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _EntrySearch(onChanged: (value) => setState(() => _query = value)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _EntrySelect(
                  _branch,
                  Icons.storefront_outlined,
                  onTap: () => nexPick(
                    context,
                    title: 'Branch',
                    options: _branchNames,
                    onPick: (value) => setState(() => _branch = value),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EntrySelect(
                  _stage,
                  Icons.account_tree_outlined,
                  onTap: () => nexPick(
                    context,
                    title: 'Stage',
                    options: const [
                      'All stages',
                      'Repair',
                      'QC',
                      'Collect & Bill',
                      'Ready',
                    ],
                    onPick: (value) => setState(() => _stage = value),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _EntryTabs(
            index: _tab,
            onChanged: (value) => setState(() => _tab = value),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _LayoutChip(
                'Cards',
                !_table,
                () => setState(() => _table = false),
              ),
              const SizedBox(width: 8),
              _LayoutChip('Table', _table, () => setState(() => _table = true)),
              const Spacer(),
              Text(
                '${cards.length} shown',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (cards.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Center(
                child: Text(
                  'No entries match.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else if (_table)
            _EntryTable(cards: cards)
          else
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              cards[i],
            ],
        ],
      ),
    );
  }
}

class _EntrySearch extends StatelessWidget {
  const _EntrySearch({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 18, color: Color(0xFF9AA1AE)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
              cursorColor: AppColors.primary,
              decoration: const InputDecoration(
                isCollapsed: true,
                isDense: true,
                filled: false,
                hintText: 'Entry number or customer',
                hintStyle: TextStyle(
                  color: Color(0xFF9AA1AE),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(width: 1, height: 18, color: const Color(0xFFE3E5EB)),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => openDeviceScan(context),
            child: const Icon(
              Icons.qr_code_scanner,
              size: 18,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _EntrySelect extends StatelessWidget {
  const _EntrySelect(this.value, this.icon, {required this.onTap});
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.ink),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppColors.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryTabs extends StatelessWidget {
  const _EntryTabs({required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['All', 'Open', 'Closed'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(i),
              child: Column(
                children: [
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: i == index ? AppColors.primary : AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 3,
                    width: 36,
                    decoration: BoxDecoration(
                      color: i == index
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _LayoutChip extends StatelessWidget {
  const _LayoutChip(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.soft : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE3E5EB),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? AppColors.primary : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

class _EntryTable extends StatelessWidget {
  const _EntryTable({required this.cards});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final rows = cards.whereType<_EntryCard>().toList();
    return NexCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Entry',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Customer',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Stage',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final row in rows)
            InkWell(
              onTap: () =>
                  nexOpenFull(context, EntryOverviewPage(code: row.code)),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        row.code,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        row.customer,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        row.devices.isEmpty
                            ? row.status
                            : row.devices.first.stage,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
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

class _Device {
  const _Device(
    this.name,
    this.stage,
    this.tone,
    this.icon, {
    this.outline = false,
    this.kind = '',
  });
  final String name;
  final String stage;
  final NexTone tone;
  final IconData icon;
  final bool outline;
  final String kind;
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.code,
    required this.customer,
    required this.status,
    required this.tone,
    required this.received,
    required this.devices,
    this.entryId = '',
    this.phone = '',
    this.canReturn = false,
  });

  final String code;
  final String entryId;
  final String customer;
  final String phone;
  final String status;
  final NexTone tone;
  final String received;
  final List<_Device> devices;
  final bool canReturn;

  @override
  Widget build(BuildContext context) {
    return NexCard(
      onTap: () =>
          nexOpenFull(context, EntryOverviewPage(code: code, entryId: entryId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                code,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const Spacer(),
              NexPill(status, tone: tone),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.person_outline,
                size: 16,
                color: Color(0xFF9AA1AE),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  phone.isEmpty ? customer : '$customer · $phone',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4B5160),
                  ),
                ),
              ),
            ],
          ),
          if (devices.isNotEmpty) const _EntryRule(),
          for (var i = 0; i < devices.length; i++) ...[
            _DeviceRow(devices[i]),
            if (i < devices.length - 1) const _EntryRule(),
          ],
          if (received.isNotEmpty) ...[
            const _EntryRule(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    received,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => nexOpenFull(
                    context,
                    EntryPrintPage(entryId: entryId, code: code),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.print_outlined,
                      size: 18,
                      color: Color(0xFF4B5160),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: const Color(0xFFE3E5EB),
                ),
                InkWell(
                  onTap: () => nexOpenFull(
                    context,
                    EntryPrintPage(entryId: entryId, code: code, sticker: true),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.sell_outlined,
                      size: 18,
                      color: Color(0xFF4B5160),
                    ),
                  ),
                ),
                if (canReturn) ...[
                  Container(
                    width: 1,
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: const Color(0xFFE3E5EB),
                  ),
                  InkWell(
                    onTap: () => nexOpenFull(
                      context,
                      NewReturnPage(
                        initial: ReturnEligibility(
                          deviceId: '',
                          entryId: entryId,
                          serviceNo: code,
                          customerName: customer,
                          deviceLabel: devices.isEmpty ? '' : devices.first.name,
                          paidAmount: 0,
                        ),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Text(
                        'Return',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow(this.device);
  final _Device device;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(device.icon, size: 20, color: const Color(0xFF3A4150)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (device.kind.isNotEmpty)
                  Text(
                    device.kind,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          if (device.outline)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.primary),
              ),
              child: const Text(
                "Can't repair",
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else ...[
            NexPill(device.stage, tone: device.tone),
            const Icon(Icons.chevron_right, size: 20, color: Color(0xFFC5CAD3)),
          ],
        ],
      ),
    );
  }
}

class _EntryRule extends StatelessWidget {
  const _EntryRule();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
    );
  }
}

class _CardDevice {
  _CardDevice({
    required this.name,
    required this.kind,
    required this.complaint,
    required this.accessories,
    this.deviceId = '',
    this.technician = 'Not assigned',
    this.service = 0,
    this.parts = 0,
    this.reached = 0,
    this.copies = 1,
    this.warranty = false,
    this.pattern = false,
    this.checked = true,
    this.cantRepair = false,
    JobSummary? summary,
  }) : view = reached,
       summary = summary ??
           JobSummary(
             serviceTypeName: kind,
             technicianName: technician == 'Not assigned' ? '' : technician,
             serviceEstimate: service,
             partsEstimate: parts,
             warrantyService: warranty,
           );

  final String name;
  final String kind;
  final String complaint;
  final String accessories;
  final String deviceId;
  String technician;
  double service;
  double parts;
  int reached;
  int view;
  int copies;
  bool warranty;
  JobSummary summary;
  bool pattern;
  bool checked;
  bool cantRepair;
  List<DeviceComplaint> complaints = [];
  List<PartIssue> issuedParts = [];
  List<PartIssue> billingParts = [];
  List<PartIssue> issuedConsumables = [];
  String note = '';
  bool spare = false;
  bool consumable = false;
  String rack = 'Not placed';
  String shelf = '—';

  double get estimate => (service + parts) * copies;
}

class EntryOverviewPage extends StatefulWidget {
  const EntryOverviewPage({
    super.key,
    this.entryId = '',
    this.code = '',
    this.fresh = false,
    this.advance = '',
    this.account = '',
    this.warranty = false,
    this.serviceAmount = 0,
    this.partsAmount = 0,
    this.copies = 1,
  });

  final String entryId;
  final String code;
  final bool fresh;
  final String advance;
  final String account;
  final bool warranty;
  final double serviceAmount;
  final double partsAmount;
  final int copies;

  @override
  State<EntryOverviewPage> createState() => _EntryOverviewPageState();
}

class _EntryOverviewPageState extends State<EntryOverviewPage> {
  List<String> _stages = const [
    'Service Entry',
    'Assign Technician',
    'Repair',
    'Quality Check',
    'Ready / Rack',
    'Collect & Bill',
  ];
  ItemWorkflow? _workflow;
  var _acting = false;

  late List<_CardDevice> _pieces;
  var _index = 0;
  var _billed = false;
  var _loading = false;
  String? _loadError;
  var _customer = '';
  var _phone = '';
  var _branch = '';
  var _received = '';
  var _ready = '';
  var _advance = '0';
  var _account = '';
  var _loadedEntryId = '';
  List<EntryBillable> _billable = [];
  List<ServiceBill> _entryBills = [];
  Map<String, BillPreview> _previews = {};
  var _advanceCollected = 0.0;
  var _advanceRemaining = 0.0;
  List<ActivityEvent> _events = [];
  var _reveal = false;
  var _chargeMode = 'Single charge';
  var _discount = 'None';
  late bool _showFlow;

  _CardDevice get _device => _pieces[_index];

  @override
  void initState() {
    super.initState();
    _showFlow = widget.fresh;
    if (widget.fresh) {
      _advance = widget.advance.trim().isEmpty ? '0' : widget.advance.trim();
      _account = widget.account;
      _pieces = [
        _CardDevice(
          name: 'New device',
          kind: '',
          complaint: '',
          accessories: '',
          service: widget.serviceAmount,
          parts: widget.partsAmount,
          copies: widget.copies < 1 ? 1 : widget.copies,
          warranty: widget.warranty,
          reached: 0,
          checked: false,
        ),
      ];
    } else {
      _advance = '0';
      _account = '';
      _pieces = [
        _CardDevice(
          name: '',
          kind: '',
          complaint: '',
          accessories: '',
          service: 0,
          parts: 0,
          reached: 0,
        ),
      ];
    }
    _loading = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEntry());
  }

  int _stageIndex(DeviceStage stage, {ItemWorkflow? workflow}) {
    final rail = [
      for (final item in workflow?.stages ?? const <WorkflowStage>[])
        if (item.type != 'SPARE_REQUEST') item,
    ];
    if (rail.isNotEmpty) {
      final type = workflow?.currentStageType ?? '';
      if (type == 'SPARE_REQUEST') {
        final repair = rail.indexWhere((item) => item.type == 'WORK');
        return repair < 0 ? 2 : repair;
      }
      final byId = rail.indexWhere((item) => item.id == workflow?.currentStageId);
      if (byId >= 0) return byId;
      final byType = rail.indexWhere((item) => item.type == type);
      if (byType >= 0) return byType;
    }
    switch (stage) {
      case DeviceStage.serviceEntry:
      case DeviceStage.cancelled:
        return 0;
      case DeviceStage.incoming:
        return 1;
      case DeviceStage.repair:
      case DeviceStage.waitingSpare:
        return 2;
      case DeviceStage.qualityCheck:
        return 3;
      case DeviceStage.readyRack:
        return 4;
      case DeviceStage.collectBill:
      case DeviceStage.completed:
        return 5;
    }
  }

  Future<void> _loadWorkflow() async {
    final deviceId = _device.deviceId;
    if (deviceId.isEmpty) return;
    try {
      final workflow = await context.read<ErpRepository>().itemWorkflow(deviceId);
      if (!mounted) return;
      final rail = [
        for (final stage in workflow.stages)
          if (stage.type != 'SPARE_REQUEST') stage.name,
      ];
      setState(() {
        _workflow = workflow;
        if (rail.isNotEmpty) _stages = rail;
        _device.reached = _stageIndex(stageFrom(workflow.currentStageType), workflow: workflow);
        _device.view = _device.reached;
        if (workflow.technicianName.isNotEmpty) {
          _device.technician = workflow.technicianName;
          _device.summary = _device.summary.copyWith(
            technicianName: workflow.technicianName,
          );
        }
      });
    } catch (_) {}
  }

  Future<void> _runAction(WorkflowAction action) async {
    final deviceId = _device.deviceId;
    if (_acting) return;
    if (deviceId.isEmpty) {
      nexToast(context, 'This device is still loading.');
      return;
    }
    final repo = context.read<ErpRepository>();
    setState(() => _acting = true);
    try {
      switch (action.condition) {
        case 'REJECT':
          final reason = await _askReason('Reject assignment');
          if (reason == null) return;
          await repo.advanceTransition(deviceId, action.transitionId, note: reason);
          break;
        case 'ASSIGN':
          await _pickTechnician();
          break;
        case 'REQUEST_SPARE':
          await _openPage(PartsChargesPage(deviceId: deviceId, title: _device.name));
          break;
        case 'REQUEST_COMPLAINT_APPROVAL':
          await _openPage(RequestComplaintPage(deviceId: deviceId, title: _device.name, complaint: _device.complaint));
          break;
        case 'CANT_RESOLVE':
          await _openPage(CannotRepairPage(deviceId: deviceId, title: _device.name, complaint: _device.complaint));
          break;
        case 'RESOLVED':
        case 'TO_QC':
        case 'REPAIRED':
          if (!await confirmConsumablesBeforeQc(context, deviceId: deviceId)) return;
          if (!mounted) return;
          await repo.advanceTransition(deviceId, action.transitionId);
          break;
        case 'REASSIGN':
        case 'HANDOFF':
          await _openPage(TransferDevicePage(
            deviceId: deviceId,
            title: _device.name,
            technician: _device.technician,
            entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
          ));
          break;
        case 'PASS':
        case 'QC_PASS':
          await _openPage(QcChecklistPage(deviceId: deviceId, title: _device.name, subtitle: _device.complaint));
          break;
        case 'FAIL':
        case 'QC_FAIL':
          await _sendBackToRepair(deviceId, action);
          break;
        default:
          if (_workflow?.currentStageType == 'ASSIGN' &&
              (_device.technician.isEmpty || _device.technician == 'Not assigned')) {
            await _pickTechnician();
            return;
          }
          if (_sendsToQualityCheck(action)) {
            if (!await confirmConsumablesBeforeQc(context, deviceId: deviceId)) return;
            if (!mounted) return;
          }
          await repo.advanceTransition(deviceId, action.transitionId);
      }
      if (!mounted) return;
      await _loadEntry();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<String?> _askReason(String title) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Reason'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.isEmpty) return null;
    return reason;
  }

  bool _isHandoffAction(WorkflowAction action) {
    final condition = action.condition.toUpperCase();
    if (condition == 'HANDOFF' || condition == 'REASSIGN') return true;
    final label = action.label.toLowerCase();
    return label.contains('hand to another technician') || label.contains('hand to next technician');
  }

  bool _sendsToQualityCheck(WorkflowAction action) {
    final condition = action.condition.toUpperCase();
    if (condition == 'RESOLVED' || condition == 'TO_QC' || condition == 'REPAIRED') return true;
    if (action.toStageType.toUpperCase() == 'QC') return true;
    return _actionLabel(action) == 'Send to Quality Check';
  }

  Future<void> _sendBackToRepair(String deviceId, WorkflowAction action) async {
    final repo = context.read<ErpRepository>();
    try {
      if (action.transitionId.isNotEmpty) {
        await repo.advanceTransition(
          deviceId,
          action.transitionId,
          note: 'Returned from quality check',
        );
      } else {
        await repo.failQualityCheck(deviceId, note: 'Returned from quality check');
      }
      if (!mounted) return;
      nexToast(context, 'Sent back to Repair.');
    } catch (_) {
      if (!mounted) return;
      await _openPage(QcChecklistPage(
        deviceId: deviceId,
        title: _device.name,
        subtitle: _device.complaint,
      ));
    }
  }

  Future<void> _loadEntry() async {
    try {
      final repo = context.read<ErpRepository>();
      final detail = widget.entryId.isNotEmpty
          ? await repo.getEntry(widget.entryId)
          : await repo.entryByServiceNo(widget.code);
      if (!mounted) return;
      final entryId = detail.entry.id.isNotEmpty ? detail.entry.id : widget.entryId;
      final billable = <EntryBillable>[];
      final bills = <ServiceBill>[];
      final events = <ActivityEvent>[];
      var advanceCollected = 0.0;
      var advanceRemaining = 0.0;
      if (entryId.isNotEmpty) {
        try {
          billable.addAll(await repo.entryBillable(entryId));
        } catch (_) {}
        try {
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
        } catch (_) {}
        try {
          final advances = await repo.entryAdvances(entryId);
          advanceCollected = advances.collected;
          advanceRemaining = advances.remaining;
        } catch (_) {}
      }
      events.addAll(detail.activities);
      for (final item in detail.devices) {
        events.addAll(item.device.activity);
      }
      final partsByDevice = <String, List<PartIssue>>{};
      final billingPartsByDevice = <String, List<PartIssue>>{};
      final consumablesByDevice = <String, List<PartIssue>>{};
      final notesByDevice = <String, String>{};
      final previews = <String, BillPreview>{};
      for (final item in detail.devices) {
        if (item.device.id.isEmpty) continue;
        partsByDevice[item.device.id] = [...item.parts];
        billingPartsByDevice[item.device.id] = [];
        consumablesByDevice[item.device.id] = [
          ...item.consumables,
          for (final charge in item.device.charges)
            if (charge.kind == ChargeKind.consumable)
              PartIssue(
                id: charge.id,
                deviceId: item.device.id,
                productId: charge.productId ?? '',
                productName: charge.label,
                unitPrice: charge.amount,
                qtyIssued: charge.qty <= 0 ? 1 : charge.qty,
                chargeId: charge.id,
              ),
        ];
        final saved = item.device.diagnosis.trim().isNotEmpty
            ? item.device.diagnosis.trim()
            : item.device.notes.map((note) => note.text.trim()).where((text) => text.isNotEmpty).join('\n');
        notesByDevice[item.device.id] = saved;
        try {
          for (final event in await repo.itemActivity(item.device.id)) {
            events.add(
              ActivityEvent(
                id: event.id,
                title: event.title,
                detail: event.detail,
                actor: event.actor,
                at: event.at,
                deviceId: event.deviceId ?? item.device.id,
              ),
            );
          }
        } catch (_) {}
        if (partsByDevice[item.device.id]!.isEmpty) {
          try {
            partsByDevice[item.device.id] = await repo.itemParts(item.device.id);
          } catch (_) {}
        }
        if (notesByDevice[item.device.id]!.isEmpty) {
          try {
            notesByDevice[item.device.id] = await repo.itemWorkNote(item.device.id);
          } catch (_) {}
        }
        try {
          consumablesByDevice[item.device.id] = await repo.itemConsumables(item.device.id);
        } catch (_) {}
        try {
          billingPartsByDevice[item.device.id] = await repo.itemIssuedSpares(item.device.id);
        } catch (_) {}
        final billedHere = bills.any((bill) => _billHasDevice(bill, item.device.id));
        if (!billedHere && entryId.isNotEmpty) {
          try {
            previews[item.device.id] = await repo.previewBill(
              entryId,
              0,
              itemIds: [item.device.id],
              serviceCharge: item.device.estimate,
              spareRates: [
                for (final part in billingPartsByDevice[item.device.id] ?? const <PartIssue>[])
                  {'sourceId': part.id, 'unitPrice': part.unitPrice},
              ],
            );
          } catch (_) {}
        }
      }
      if (!mounted) return;
      setState(() {
        _loadedEntryId = entryId;
        _billable = billable;
        _entryBills = bills;
        _previews = previews;
        _advanceCollected = advanceCollected;
        _advanceRemaining = advanceRemaining;
        if (advanceCollected > 0) {
          _advance = advanceCollected.toStringAsFixed(advanceCollected.truncateToDouble() == advanceCollected ? 0 : 2);
        }
        _events = events;
        _customer = detail.customer.name;
        _phone = detail.customer.phone;
        _branch = detail.branch.name;
        _received = formatDate(detail.entry.receivedAt);
        _ready = detail.entry.estimatedReady == null
            ? ''
            : formatDate(detail.entry.estimatedReady!);
        _billed = detail.devices.isNotEmpty &&
            detail.devices.every((item) => item.device.stage == DeviceStage.completed);
        final loaded = [
          for (final item in detail.devices)
            _CardDevice(
              deviceId: item.device.id,
              name: item.label,
              kind: item.serviceType.name,
              complaint: item.device.complaints.isEmpty
                  ? item.device.description
                  : item.device.complaints
                        .map((complaint) => complaint.title)
                        .join(', '),
              accessories: item.device.accessories.join(', '),
              technician: item.technicianName ?? 'Not assigned',
              service: _listedAmount(item, billable, parts: false),
              parts: _listedAmount(item, billable, parts: true),
              reached: _stageIndex(item.device.stage),
              warranty: item.device.inWarranty,
              checked: item.device.complaints.isNotEmpty && item.device.complaints.every((complaint) => complaint.resolved),
              cantRepair: item.device.cantRepair,
              summary: (item.jobSummary ??
                      JobSummary(
                        serviceTypeName: item.serviceType.name,
                        technicianName: item.technicianName ?? '',
                        serviceEstimate: item.device.estimate,
                        partsEstimate: item.device.spareEstimate,
                        rackName: item.rackName ?? '',
                        warrantyService: item.device.inWarranty,
                      ))
                  .copyWith(
                    technicianName: item.technicianName ??
                        item.jobSummary?.technicianName ??
                        '',
                    serviceEstimate: item.device.estimate,
                    partsEstimate: item.device.spareEstimate,
                    rackName: item.rackName ?? item.jobSummary?.rackName ?? '',
                    warrantyService: item.device.inWarranty,
                  ),
            )
              ..complaints = [
                for (final complaint in item.device.complaints)
                  DeviceComplaint(
                    id: complaint.id,
                    title: complaint.title,
                    resolved: complaint.resolved,
                    unresolvedReason: complaint.unresolvedReason,
                    addedFromRequest: complaint.addedFromRequest,
                  ),
              ]
              ..issuedParts = partsByDevice[item.device.id] ?? item.parts
              ..billingParts = billingPartsByDevice[item.device.id] ?? const []
              ..issuedConsumables = consumablesByDevice[item.device.id] ?? item.consumables
              ..note = notesByDevice[item.device.id] ?? ''
              ..rack = item.rackName ?? 'Not placed',
        ];
        _pieces = loaded.isEmpty
            ? [
                _CardDevice(
                  name: 'No devices',
                  kind: '',
                  complaint: '',
                  accessories: '',
                  service: 0,
                  parts: 0,
                  reached: 0,
                ),
              ]
            : loaded;
        _loading = false;
        _loadError = null;
      });
      await _loadWorkflow();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$error';
      });
    }
  }

  String get _status {
    if (_billed) return 'Delivered';
    final stage = _pieces
        .map((piece) => piece.reached)
        .reduce((a, b) => a > b ? a : b);
    if (stage >= 4) return 'Ready';
    if (stage >= 2) return 'In progress';
    return 'Open';
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  double _listedAmount(DeviceContext item, List<EntryBillable> rows, {required bool parts}) {
    final fromCharges = item.device.charges
        .where(
          (charge) => parts
              ? charge.kind == ChargeKind.part || charge.kind == ChargeKind.consumable
              : charge.kind != ChargeKind.part && charge.kind != ChargeKind.consumable,
        )
        .fold<double>(0, (sum, charge) => sum + charge.amount);
    if (fromCharges > 0) return fromCharges;
    for (final row in rows) {
      if (row.id != item.device.id) continue;
      final amount = parts ? row.partsAmount : row.serviceAmount;
      if (amount > 0) return amount;
    }
    return parts ? item.device.spareEstimate : item.device.estimate;
  }

  List<({String name, int qty, double price})> get _deviceSpares {
    final rows = <({String name, int qty, double price})>[];
    final seen = <String>{};
    for (final part in _device.issuedParts) {
      final name = part.productName.trim();
      if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
      rows.add((name: name, qty: part.qtyIssued <= 0 ? 1 : part.qtyIssued, price: part.unitPrice));
    }
    for (final bill in _entryBills) {
      for (final line in bill.lines) {
        if (line.kind != ChargeKind.part || !_lineOnDevice(bill, line)) continue;
        final name = line.label.trim();
        if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
        rows.add((name: name, qty: line.qty <= 0 ? 1 : line.qty, price: line.unitPrice));
      }
    }
    return rows;
  }

  List<({String name, int qty, double price})> get _deviceConsumables {
    final rows = <({String name, int qty, double price})>[];
    final seen = <String>{};
    for (final part in _device.issuedConsumables) {
      final name = part.productName.trim();
      if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
      rows.add((name: name, qty: part.qtyIssued <= 0 ? 1 : part.qtyIssued, price: part.unitPrice));
    }
    for (final bill in _entryBills) {
      for (final line in bill.lines) {
        if (line.kind != ChargeKind.consumable || !_lineOnDevice(bill, line)) continue;
        final name = line.label.trim();
        if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
        rows.add((name: name, qty: line.qty <= 0 ? 1 : line.qty, price: line.unitPrice));
      }
    }
    return rows;
  }

  bool _lineOnDevice(ServiceBill bill, BillLine line) {
    if (line.itemId.isNotEmpty) return line.itemId == _device.deviceId;
    if (bill.deviceIds.isNotEmpty) return bill.deviceIds.contains(_device.deviceId);
    if (line.deviceLabel.isNotEmpty && _device.name.isNotEmpty) return line.deviceLabel == _device.name;
    return _pieces.length <= 1;
  }

  bool _billHasDevice(ServiceBill bill, String deviceId) {
    if (bill.fullyReversed) return false;
    if (bill.lines.any((line) => line.itemId == deviceId)) return true;
    if (bill.lines.isEmpty) return false;
    if (bill.deviceIds.contains(deviceId)) return true;
    return false;
  }

  ServiceBill? get _deviceBill {
    for (final bill in _entryBills) {
      if (_billHasDevice(bill, _device.deviceId)) return bill;
    }
    return null;
  }

  BillPreview? get _devicePreview => _previews[_device.deviceId];

  List<PartIssue> get _billingParts => _device.billingParts;

  double get _previewServiceCharge {
    final preview = _devicePreview;
    if (preview != null && preview.serviceAmount > 0) return preview.serviceAmount;
    return _device.summary.serviceEstimate;
  }

  double get _previewPartsCharge {
    final preview = _devicePreview;
    if (preview != null && preview.partsAmount > 0) return preview.partsAmount;
    return _billingParts.fold<double>(0, (sum, part) => sum + part.unitPrice * (part.qtyIssued <= 0 ? 1 : part.qtyIssued));
  }

  EntryBillable? get _deviceQuote {
    for (final row in _billable) {
      if (row.id == _device.deviceId) return row;
    }
    return null;
  }

  double get _discountValue {
    final base = _device.service + _device.parts;
    if (_discount == '₹100') return 100;
    if (_discount == '10%') return base * 0.10;
    return 0;
  }

  double get _billTotal {
    final total = _device.service + _device.parts - _discountValue;
    return total < 0 ? 0 : total;
  }

  bool get _hasAdvance => (double.tryParse(_advance) ?? 0) > 0;

  void _show(int stage) {
    if (stage > _device.reached) return;
    setState(() => _device.view = stage);
  }

  Future<void> _pickTechnician({bool rejected = false}) async {
    final name = await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => AssignTechnicianPage(
          rejected: rejected,
          reason: rejected ? 'Returned from Assign Technician' : '',
          entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
          serviceNo: widget.code,
          devices: [
            for (final piece in _pieces)
              if (piece.deviceId.isNotEmpty)
                AssignDevice(id: piece.deviceId, title: piece.name, subtitle: piece.complaint),
          ],
        ),
      ),
    );
    if (!mounted || name == null) return;
    await _loadEntry();
  }

  Future<void> _openPage(Widget page) {
    return Navigator.of(
      context,
      rootNavigator: true,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final tone = _status == 'Ready' || _status == 'Delivered'
        ? NexTone.green
        : NexTone.blue;
    return NexScaffold(
      title: _showFlow ? null : 'Job details',
      titleWidget: _showFlow
          ? Row(
              children: [
                Text(
                  widget.code,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                NexPill(_status, tone: tone),
              ],
            )
          : null,
      onBack: _showFlow && !widget.fresh
          ? () => setState(() => _showFlow = false)
          : null,
      actions: [
        IconButton(onPressed: _more, icon: const Icon(Icons.more_horiz)),
      ],
      footer: _loading || _loadError != null
          ? null
          : _showFlow
          ? _footer()
          : NexButton(
              'Open service flow',
              onPressed: () => setState(() => _showFlow = true),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Text(
              _loadError!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            )
          : _showFlow
          ? _flow()
          : _jobDetails(),
    );
  }

  Widget _flow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 10),
        _actions(),
        if (_pieces.length > 1) ...[
          const SizedBox(height: 12),
          _devicePicker(),
        ],
        const SizedBox(height: 12),
        _rail(),
        const SizedBox(height: 12),
        _panel(),
        const SizedBox(height: 12),
        _summary(),
        const SizedBox(height: 8),
        _activity(),
      ],
    );
  }

  Widget _jobDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.code,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          '$_status · ${_stages[_device.reached]}',
          style: const TextStyle(
            color: AppColors.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (_pieces.length > 1) ...[
          const SizedBox(height: 12),
          _devicePicker(),
        ],
        const SizedBox(height: 12),
        const Text(
          'Job details',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        NexCard(
          child: Column(
            children: [
              _pair('Customer', '$_customer · $_phone'),
              _pair('Branch', _branch),
              _pair('Received', _received),
              _pair('Ready', _ready),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _summary(),
        const SizedBox(height: 8),
        _activity(),
      ],
    );
  }

  void _more() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Refresh'),
              onTap: () {
                Navigator.pop(sheetContext);
                _loadEntry();
              },
            ),
            ListTile(
              leading: const Icon(Icons.print_outlined),
              title: const Text('Print entry'),
              onTap: () {
                Navigator.pop(sheetContext);
                nexOpenFull(
                  context,
                  EntryPrintPage(
                    entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                    code: widget.code,
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel_outlined),
              title: const Text('Cancel entry'),
              onTap: () {
                Navigator.pop(sheetContext);
                nexOpenFull(
                  context,
                  CancelEntryPage(
                    entryId: widget.entryId,
                    serviceNo: widget.code,
                    customer: _customer,
                    branch: _branch,
                    device: _device.name,
                    deviceCount: _pieces.length,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _customer,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              CircleAvatar(
                backgroundColor: AppColors.soft,
                child: IconButton(
                  onPressed: () => nexToast(context, 'Calling $_customer'),
                  icon: const Icon(Icons.phone, color: AppColors.primary),
                ),
              ),
            ],
          ),
          Text(
            _phone,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const Divider(),
          _Meta(Icons.storefront_outlined, 'Branch', _branch),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _Meta(
                  Icons.calendar_today_outlined,
                  'Received',
                  _received,
                ),
              ),
              Expanded(child: _Meta(Icons.event_outlined, 'Ready', _ready)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final open = _status == 'Open' || _status == 'In progress';
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _chip(
          _hasAdvance
              ? 'Advance · ${_money(double.tryParse(_advance) ?? 0)}'
              : 'Advance',
          Icons.payments_outlined,
          () => showModalBottomSheet<void>(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (sheetContext) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Advance received',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _hasAdvance
                          ? _money(double.tryParse(_advance) ?? 0)
                          : 'No advance',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    if (_hasAdvance)
                      Text(
                        'Received in $_account',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    const SizedBox(height: 6),
                    const Text(
                      'Posts a receipt against the job card and nets off the bill later.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    NexButton(
                      'Close',
                      outline: true,
                      onPressed: () => Navigator.pop(sheetContext),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (open)
          _chip(
            'Assign technicians',
            Icons.person_add_alt_1_outlined,
            _pickTechnician,
          ),
        if (!open)
          _chip(
            'Manage warranty',
            Icons.shield_outlined,
            () => nexOpenFull(
              context,
              WarrantyPage(
                deviceId: _device.deviceId,
                title: _device.name,
                complaint: _device.complaint,
                sourceIds: [for (final complaint in _device.complaints) if (complaint.id.isNotEmpty) complaint.id],
              ),
            ),
          ),
        if (!open)
          _chip(
            'View all bills',
            Icons.receipt_long_outlined,
            () => nexOpenFull(
              context,
              EntryBillingPage(
                entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                serviceNo: widget.code,
              ),
            ),
          ),
      ],
    );
  }

  Widget _chip(String label, IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _devicePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Devices (${_pieces.length})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _pieces.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: NexCard(
              onTap: () {
                setState(() {
                  _index = i;
                  _reveal = false;
                });
                _loadWorkflow();
              },
              color: _index == i ? AppColors.soft : Colors.white,
              borderColor: _index == i ? AppColors.primary : AppColors.line,
              child: Row(
                children: [
                  Icon(
                    _pieces[i].kind == 'Mobile'
                        ? Icons.smartphone
                        : Icons.laptop_mac_outlined,
                    color: AppColors.ink,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}. ${_pieces[i].name}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${_pieces[i].complaint} · ${_stages[_pieces[i].reached]}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _index == i
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: _index == i ? AppColors.primary : AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _rail() {
    return SizedBox(
      height: 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _stages.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final locked = index > _device.reached;
          final current = index == _device.view;
          final done = index < _device.reached;
          final color = locked
              ? AppColors.muted
              : current
              ? AppColors.primary
              : const Color(0xFF16A34A);
          return InkWell(
            onTap: locked ? null : () => _show(index),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 112,
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              decoration: BoxDecoration(
                color: current ? AppColors.soft : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: current ? AppColors.primary : const Color(0xFFE3E5EB),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 10,
                    backgroundColor: color,
                    child: Text(
                      done ? '✓' : '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _stages[index],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: locked ? AppColors.muted : AppColors.ink,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _panel() {
    final rail = [
      for (final stage in _workflow?.stages ?? const <WorkflowStage>[])
        if (stage.type != 'SPARE_REQUEST') stage,
    ];
    final type = (_device.view >= 0 && _device.view < rail.length) ? rail[_device.view].type : '';
    switch (type) {
      case 'INTAKE':
        return _intake();
      case 'ASSIGN':
        return _assign();
      case 'WORK':
        return _repair();
      case 'QC':
        return _qc();
      case 'RACK':
        return _rack();
      case 'DELIVERY':
        return _bill();
    }
    switch (_device.view) {
      case 0:
        return _intake();
      case 1:
        return _assign();
      case 2:
        return _repair();
      case 3:
        return _qc();
      case 4:
        return _rack();
      default:
        return _bill();
    }
  }

  Widget _intake() {
    final name = _device.copies > 1
        ? '${_device.name} × ${_device.copies}'
        : _device.name;
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service Entry',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'The device intake details recorded at check-in.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          _pair('Device', name),
          _pair('Accessories', _device.accessories),
          _pair('Service', _device.kind),
          _pair('Received', _received),
          _pair('Complaints', _device.complaint),
          _pair('Estimated date', _ready),
          _pair('Estimate', _money(_device.estimate)),
          _pair(
            'Warranty',
            _device.warranty ? 'On · period chosen at billing' : 'Off',
          ),
          const SizedBox(height: 8),
          const Text(
            'Device access',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  _device.pattern
                      ? (_reveal
                            ? 'Pattern · L shape'
                            : 'Pattern recorded · ••••')
                      : 'None / open',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (_device.pattern)
                TextButton(
                  onPressed: () => setState(() => _reveal = !_reveal),
                  child: Text(_reveal ? 'Hide' : 'Reveal'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Device photos',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _chip(
                'Device photos',
                Icons.photo_outlined,
                () => nexToast(
                  context,
                  'Photos are stored on the service item. Open this device on the web app to add or review intake photos.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _assign() {
    final assigned = _device.technician != 'Not assigned';
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Assign Technician',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Choose who will handle this device.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          _pair(
            'Current assignment',
            assigned ? _device.technician : 'Not assigned',
          ),
          const SizedBox(height: 8),
          NexButton(
            'Select technician',
            outline: true,
            onPressed: _pickTechnician,
          ),
          const SizedBox(height: 8),
          NexButton(
            'Change technician',
            outline: true,
            onPressed: _pickTechnician,
          ),
          if (_device.view == _device.reached) ...[
            const SizedBox(height: 10),
            NexInfo(
              assigned
                  ? 'Accept to start work in Repair, or reject to send it back.'
                  : 'Assign a technician before moving on.',
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _toggleComplaint(DeviceComplaint complaint) async {
    final next = !complaint.resolved;
    setState(() {
      complaint.resolved = next;
      _device.checked = _device.complaints.every((item) => item.resolved);
    });
    if (_device.deviceId.isEmpty || complaint.id.isEmpty) return;
    try {
      await context.read<ErpRepository>().setComplaintResolution(_device.deviceId, complaint.id, next, '');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        complaint.resolved = !next;
        _device.checked = _device.complaints.every((item) => item.resolved);
      });
      nexToast(context, '$error');
    }
  }

  Widget _complaintCheck(String title, bool on, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              on ? Icons.check_circle : Icons.circle_outlined,
              color: on ? const Color(0xFF16A34A) : AppColors.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _repair() {
    final editable = _device.view == _device.reached;
    return Column(
      children: [
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_device.name} · ${_device.kind}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Technician: ${_device.technician}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ),
                  TextButton(
                    onPressed: editable ? _pickTechnician : null,
                    child: const Text('Change'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Work through the complaints, parts and notes for this device.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            children: [
              NexMenuTile(
                icon: Icons.history,
                title: 'Job details & history',
                onTap: () => setState(() => _showFlow = false),
              ),
              NexMenuTile(
                icon: Icons.playlist_add_check,
                title: 'Repair checklist',
                subtitle: _device.complaints.isEmpty
                    ? (_device.checked ? '1 of 1 complete' : '0 of 1 complete')
                    : '${_device.complaints.where((complaint) => complaint.resolved).length} of ${_device.complaints.length} complete',
                trailing: const SizedBox.shrink(),
              ),
              NexMenuTile(
                icon: Icons.add_comment_outlined,
                title: 'Request complaint',
                onTap: editable
                    ? () => nexOpenFull(
                          context,
                          RequestComplaintPage(
                            deviceId: _device.deviceId,
                            title: _device.name,
                            complaint: _device.complaint,
                          ),
                        )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexCard(
          child: Column(
            children: [
              if (_device.complaints.isEmpty)
                _complaintCheck(
                  _device.complaint.isEmpty ? 'Complaint' : _device.complaint,
                  _device.checked,
                  editable ? () => setState(() => _device.checked = !_device.checked) : () {},
                )
              else
                for (final complaint in _device.complaints)
                  _complaintCheck(
                    complaint.title,
                    complaint.resolved,
                    editable ? () => _toggleComplaint(complaint) : () {},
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
                'Technician notes',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(_device.note.isEmpty ? 'No notes yet.' : _device.note),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: !editable
                      ? null
                      : () async {
                    await _openPage(RepairNotesPage(deviceId: _device.deviceId, title: _device.name));
                    if (!mounted) return;
                    await _loadEntry();
                  },
                  child: const Text('Add note'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Spares',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: !editable
                        ? null
                        : () async {
                      await _openPage(PartsChargesPage(deviceId: _device.deviceId, title: _device.name));
                      if (!mounted) return;
                      await _loadEntry();
                    },
                    child: const Text('Request spare'),
                  ),
                ],
              ),
              if (_deviceSpares.isEmpty)
                const Text('No spares recorded.')
              else
                for (final spare in _deviceSpares)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(spare.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text('${spare.qty} × ${_money(spare.price)}'),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Consumables',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: !editable
                        ? null
                        : () async {
                      await _openPage(PartsChargesPage(deviceId: _device.deviceId, title: _device.name));
                      if (!mounted) return;
                      await _loadEntry();
                    },
                    child: const Text('Add consumable'),
                  ),
                ],
              ),
              if (_deviceConsumables.isEmpty)
                const Text('No consumables recorded.')
              else
                for (final item in _deviceConsumables)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text('${item.qty} × ${_money(item.price)}'),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexButton(
          "Can't repair",
          outline: true,
          onPressed: !editable
              ? null
              : () => nexOpenFull(
                    context,
                    CannotRepairPage(deviceId: _device.deviceId, title: _device.name, complaint: _device.complaint),
                  ),
        ),
      ],
    );
  }

  Widget _qc() {
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quality Check',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Verify the repair and ensure the device is working as expected.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          NexMenuTile(
            icon: Icons.fact_check_outlined,
            title: 'Open QC checklist',
            subtitle: 'Display, touch and fit',
            showDivider: false,
            onTap: () async {
              await _openPage(QcChecklistPage(deviceId: _device.deviceId, title: _device.name, subtitle: _device.complaint));
              if (!mounted) return;
              await _loadEntry();
            },
          ),
          const SizedBox(height: 8),
          NexInfo(
            _device.reached > 3
                ? 'Quality check passed.'
                : 'Pass to move the device to Ready / Rack, or send it back to Repair.',
          ),
        ],
      ),
    );
  }

  Widget _rack() {
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ready / Rack',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Store the device where the team can find it.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          const NexInfo(
            'Quality check passed.',
            tone: NexTone.green,
            icon: Icons.check_circle_outline,
          ),
          const SizedBox(height: 10),
          _pair('Rack location', _device.rack),
          _pair('Shelf', _device.shelf),
          _pair('Device', _device.name),
          _pair('Accessories', _device.accessories),
          _pair('Condition', 'Repair completed'),
          _pair('Estimated date', _ready),
          const SizedBox(height: 8),
          NexButton(
            'Place on rack',
            outline: true,
            onPressed: () async {
              await _openPage(AllocateRackPage(
                deviceId: _device.deviceId,
                entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                label: _device.name,
                customer: _customer,
                serviceNo: widget.code,
              ));
              if (!mounted) return;
              await _loadEntry();
            },
          ),
        ],
      ),
    );
  }

  Widget _bill() {
    if (_device.cantRepair) {
      return NexCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Collect & Bill',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Prepare handover, collect payment and close this device\'s billing.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 10),
            const NexInfo(
              'Could not be repaired. Return the device to the customer. No bill is needed — hand it over to finish the job and close the card.',
              tone: NexTone.amber,
            ),
            const SizedBox(height: 10),
            NexButton(
              'Hand over unrepaired',
              onPressed: _device.deviceId.isEmpty
                  ? null
                  : () async {
                      try {
                        await context.read<ErpRepository>().completeHandover(_device.deviceId);
                        if (!mounted) return;
                        nexToast(context, 'Device handed over.');
                        await _loadEntry();
                      } catch (error) {
                        if (!mounted) return;
                        nexToast(context, '$error');
                      }
                    },
            ),
          ],
        ),
      );
    }
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Collect & Bill',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
         
          const SizedBox(height: 10),
          if (_device.summary.hasEstimates)
            _pair('Estimate', money(_device.summary.deviceEstimate)),
          const Text(
            'Parts (spare charges)',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          if (_deviceBill != null)
            for (final line in _deviceBill!.lines.where((line) => line.kind == ChargeKind.part))
              _pair(line.label, '${line.qty} × ${money(line.unitPrice)}')
          else if (_billingParts.isEmpty)
            const Text('No parts for this device.')
          else
            for (final part in _billingParts)
              _pair(part.productName, '${part.qtyIssued <= 0 ? 1 : part.qtyIssued} × ${money(part.unitPrice)}'),
          const SizedBox(height: 8),
          const Text(
            'Service charge',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _mode('By complaint'),
              const SizedBox(width: 8),
              _mode('Single charge'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _chargeMode == 'By complaint'
                ? 'One charge for ${_device.complaint}'
                : 'One charge for the whole device',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          if (_deviceBill != null)
            for (final line in _deviceBill!.lines) ...[
              _pair(line.label, money(line.amount)),
              _pair('Qty', '${line.qty}'),
              _pair('Rate', money(line.unitPrice)),
              _pair('Tax', money(line.taxAmount)),
              _pair('Total', money(line.amount)),
            ]
          else ...[
            _pair('Parts', money(_previewPartsCharge)),
            _pair('Service', money(_previewServiceCharge)),
          ],
          const SizedBox(height: 4),
          _pair(
            'Subtotal',
            money(_deviceBill?.subtotal ?? _devicePreview?.subtotal ?? (_previewPartsCharge + _previewServiceCharge)),
          ),
          if ((_deviceBill?.discount ?? _devicePreview?.discount ?? 0) > 0)
            _pair('Discount', money(_deviceBill?.discount ?? _devicePreview!.discount)),
          if (_deviceBill != null && _deviceBill!.taxRows.isNotEmpty)
            for (final tax in _deviceBill!.taxRows) _pair(tax.name, money(tax.taxAmount))
          else if (_devicePreview != null && _devicePreview!.taxRows.isNotEmpty)
            for (final tax in _devicePreview!.taxRows) _pair(tax.name, money(tax.taxAmount))
          else
            _pair('Tax', money(_deviceBill?.taxAmount ?? _devicePreview?.taxAmount ?? 0)),
          _pair(
            'Grand total',
            money(_deviceBill?.total ?? _devicePreview?.total ?? (_previewPartsCharge + _previewServiceCharge)),
          ),
          _pair('Amount paid', money(_deviceBill?.paid ?? 0)),
          _pair(
            'Balance due',
            money(_deviceBill?.outstanding ?? _devicePreview?.total ?? (_previewPartsCharge + _previewServiceCharge)),
          ),
          _pair('Advance collected', money(_advanceCollected)),
          _pair('Advance remaining', money(_advanceRemaining)),
          if (_deviceQuote != null && !_deviceQuote!.canBill && _deviceQuote!.reason.isNotEmpty)
            Text(_deviceQuote!.reason, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          const Divider(),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Warranty / return coverage',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => nexOpenFull(
                  context,
                  WarrantyPage(
                    deviceId: _device.deviceId,
                    title: _device.name,
                    complaint: _device.complaint,
                    sourceIds: [for (final complaint in _device.complaints) if (complaint.id.isNotEmpty) complaint.id],
                  ),
                ),
                child: const Text('Manage'),
              ),
            ],
          ),
          Text(
            _device.warranty
                ? 'Warranty will be applied when this bill is generated.'
                : 'No warranty on this bill. Tick Manage to cover a product or complaint.',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _mode(String label) {
    final on = _chargeMode == label;
    return InkWell(
      onTap: () => setState(() => _chargeMode = label),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: on ? AppColors.soft : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: on ? AppColors.primary : const Color(0xFFE3E5EB),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: on ? AppColors.primary : AppColors.ink,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _summary() {
    final summary = _device.summary;
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Job summary',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          _summaryRow('Device', summary.deviceName),
          _summaryRow(
            'Technician',
            summary.technicianLabel,
            valueColor: summary.technicianName.trim().isEmpty
                ? AppColors.primary
                : AppColors.ink,
          ),
          if (summary.hasEstimates) ...[
            _summaryRow('Service estimate', money(summary.serviceEstimate)),
            _summaryRow('Parts estimate', money(summary.partsEstimate)),
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 8),
              child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
            ),
            _summaryRow(
              'Device estimate',
              money(summary.deviceEstimate),
              boldLabel: true,
              boldValue: true,
            ),
          ],
          if (summary.rackName.trim().isNotEmpty)
            _summaryRow('Rack', summary.rackName.trim()),
          if (summary.warrantyService)
            _summaryRow(
              'Warranty service',
              'Yes',
              valueColor: AppColors.success,
            ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    Color? valueColor,
    bool boldLabel = false,
    bool boldValue = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: boldLabel ? AppColors.ink : AppColors.muted,
                fontSize: 13,
                fontWeight: boldLabel ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: boldValue ? FontWeight.w800 : FontWeight.w700,
                color: valueColor ?? AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<ActivityEvent> get _deviceEvents {
    final id = _device.deviceId;
    final seen = <String>{};
    final events = [
      for (final event in _events)
        if ((event.deviceId == null || event.deviceId == id || id.isEmpty) &&
            seen.add('${event.id}|${event.title}|${event.at.toIso8601String()}|${event.detail}'))
          event,
    ];
    events.sort((a, b) => b.at.compareTo(a.at));
    return events;
  }

  Widget _activity() {
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Activity',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          if (_deviceEvents.isEmpty)
            const Text('No activity recorded.', style: TextStyle(color: AppColors.muted))
          else
            for (final event in _deviceEvents) ...[
              Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                '${event.actor} · ${formatDate(event.at)}${event.detail.isEmpty ? '' : '\n${event.detail}'}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Widget _pair(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _footer() {
    if (_device.view != _device.reached) {
      final reached = _device.reached.clamp(0, _stages.length - 1);
      return NexButton(
        'Back to ${_stages[reached]}',
        outline: true,
        onPressed: () => _show(_device.reached),
      );
    }
    final actions = [
      for (final action in _workflow?.actions ?? const <WorkflowAction>[])
        if (action.condition != 'REQUEST_SPARE' &&
            action.condition != 'REQUEST_COMPLAINT_APPROVAL' &&
            action.condition != 'APPROVE_COMPLAINT' &&
            action.condition != 'REJECT_COMPLAINT' &&
            !_isHandoffAction(action))
          action,
    ];
    if (actions.isNotEmpty) {
      if (actions.length == 1) {
        return NexButton(
          _actionLabel(actions.first),
          onPressed: _acting ? null : () => _runAction(actions.first),
        );
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final action in actions)
            SizedBox(
              width: actions.length == 2 ? (MediaQuery.sizeOf(context).width - 48) / 2 : double.infinity,
              child: NexButton(
                _actionLabel(action),
                outline: action.condition == 'REJECT' || action.condition == 'FAIL' || action.condition == 'QC_FAIL' || action.condition == 'CANT_RESOLVE',
                onPressed: _acting ? null : () => _runAction(action),
              ),
            ),
        ],
      );
    }
    if (_device.reached >= _stages.length - 1 || (_workflow?.currentStageType == 'DELIVERY')) {
      if (_device.cantRepair) {
        return NexButton(
          'Hand over unrepaired',
          onPressed: _device.deviceId.isEmpty
              ? null
              : () async {
                  try {
                    await context.read<ErpRepository>().completeHandover(_device.deviceId);
                    if (!mounted) return;
                    nexToast(context, 'Device handed over.');
                    await _loadEntry();
                  } catch (error) {
                    if (!mounted) return;
                    nexToast(context, '$error');
                  }
                },
        );
      }
      return NexButton(
        _deviceBill != null ? 'Complete collection' : 'Generate bill',
        onPressed: () async {
          final existing = _deviceBill;
          if (existing != null) {
            nexOpenFull(
              context,
              CollectBillHandoverPage(
                deviceId: _device.deviceId,
                entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                serviceNo: widget.code,
                title: _device.name,
                customer: _customer,
                branch: _branch,
                billNo: existing.billNo,
                billId: existing.id,
                amount: existing.outstanding > 0 ? existing.outstanding : existing.total,
              ),
            );
            return;
          }
          final entryId = _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId;
          if (entryId.isEmpty) {
            nexToast(context, 'This job is not ready to bill.');
            return;
          }
          try {
            final bill = await context.read<ErpRepository>().generateBill(
              entryId,
              [if (_device.deviceId.isNotEmpty) _device.deviceId],
              0,
              serviceCharge: _previewServiceCharge,
              spareRates: [
                for (final part in _billingParts)
                  {'sourceId': part.id, 'unitPrice': part.unitPrice},
              ],
            );
            if (!mounted) return;
            setState(() {
              _billed = true;
              _entryBills = [bill, ..._entryBills];
            });
            nexToast(context, 'Bill ${bill.billNo} generated.');
            await _loadEntry();
            if (!mounted) return;
            nexOpenFull(context, BillDetailPage(code: bill.billNo, billId: bill.id));
          } catch (error) {
            if (!mounted) return;
            nexToast(context, '$error');
          }
        },
      );
    }
    return null;
  }

  String _actionLabel(WorkflowAction action) {
    switch (action.condition) {
      case 'RESOLVED':
        return 'Send to Quality Check';
      case 'CANT_RESOLVE':
        return "Can't repair";
      case 'ACCEPT':
        return 'Accept job';
      case 'REJECT':
        return 'Reject';
      case 'PASS':
      case 'QC_PASS':
        return 'Pass quality check';
      case 'FAIL':
      case 'QC_FAIL':
        return 'Send back to repair';
      case 'ASSIGN':
        return 'Assign technician';
      case 'DEFAULT':
        return action.toStageName.isEmpty ? (action.label.isEmpty ? 'Continue' : action.label) : 'Continue to ${action.toStageName}';
      default:
        return action.label.isEmpty ? action.condition : action.label;
    }
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.title, this.value);
  final IconData icon;
  final String title;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.muted),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (value.isNotEmpty)
              Text(
                value,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ],
        ),
      ],
    );
  }
}

class SelectCustomerPage extends StatefulWidget {
  const SelectCustomerPage({super.key, this.onPicked});
  final ValueChanged<Customer>? onPicked;

  @override
  State<SelectCustomerPage> createState() => _SelectCustomerPageState();
}

class _SelectCustomerPageState extends State<SelectCustomerPage> {
  final _search = TextEditingController();
  var _selected = 0;
  var _loading = true;
  String? _error;
  var _branch = '';
  List<Customer> _people = [];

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
      final branches = await repo.branches();
      final people = await repo.searchCustomers(_search.text);
      if (!mounted) return;
      setState(() {
        _branch = branches.isEmpty ? '' : branches.first.name;
        _people = people;
        _selected = 0;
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
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = [for (var i = 0; i < _people.length; i++) i];
    return NexScaffold(
      title: 'Select customer',
      titleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select customer',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: AppColors.muted,
              ),
              const SizedBox(width: 4),
              Text(
                _branch.isEmpty ? 'Branch' : _branch,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
      footer: SizedBox(
        height: 44,
        child: FilledButton(
          onPressed: matches.isEmpty
              ? null
              : () {
                  final customer =
                      _people[matches[_selected.clamp(0, matches.length - 1)]];
                  if (widget.onPicked != null) {
                    widget.onPicked!(customer);
                    Navigator.pop(context);
                  } else {
                    nexToast(context, '${customer.name} selected.');
                    Navigator.pop(context);
                  }
                },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFF3C3D1),
            minimumSize: const Size.fromHeight(44),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: const Text('Use selected customer'),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE3E5EB)),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: 18, color: Color(0xFF9AA1AE)),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => _load(),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                    cursorColor: AppColors.primary,
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      isDense: true,
                      filled: false,
                      hintText: 'Name, mobile or ID',
                      hintStyle: TextStyle(
                        color: Color(0xFFB0B6C0),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (_search.text.isNotEmpty)
                  InkWell(
                    onTap: () {
                      _search.clear();
                      setState(() {});
                    },
                    child: const Icon(
                      Icons.close,
                      size: 16,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Search by name, mobile or customer ID',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 10),
          Text(
            _loading ? 'Searching…' : '${matches.length} matches',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (!_loading && matches.isEmpty)
            const Text(
              'No customers match.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          for (var n = 0; n < matches.length; n++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: NexCard(
                onTap: () => setState(() => _selected = n),
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                color: _selected == n ? AppColors.soft : Colors.white,
                borderColor: _selected == n
                    ? AppColors.primary
                    : AppColors.line,
                child: Row(
                  children: [
                    NexAvatar(initials(_people[matches[n]].name), radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _people[matches[n]].name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_people[matches[n]].code}${_people[matches[n]].phone.isEmpty ? '' : ' · ${_people[matches[n]].phone}'}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                _branch.isEmpty ? 'Branch' : _branch,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _selected == n
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      size: 22,
                      color: _selected == n
                          ? AppColors.primary
                          : const Color(0xFFD0D5DD),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            height: 46,
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => nexOpenFull(context, const CreateCustomerPage()),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create customer'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.primary, width: 1.2),
                minimumSize: const Size.fromHeight(46),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CreateCustomerPage extends StatefulWidget {
  const CreateCustomerPage({super.key});

  @override
  State<CreateCustomerPage> createState() => _CreateCustomerPageState();
}

class _CreateCustomerPageState extends State<CreateCustomerPage> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _line1 = TextEditingController();
  final _line2 = TextEditingController();
  var _code = '+91';
  var _branch = '';
  var _branches = <Branch>[];
  var _types = <({String id, String name})>[];
  var _state = '';
  var _type = '';
  var _credit = 'No credit';
  var _taxOpen = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final types = await repo.customerTypes();
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _types = types;
        if (_branch.isEmpty && branches.isNotEmpty)
          _branch = branches.first.name;
        if (_type.isEmpty && types.isNotEmpty) _type = types.first.name;
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  String _creditCode(String label) {
    if (label.toLowerCase().contains('credit') &&
        !label.toLowerCase().contains('no'))
      return 'CREDIT';
    return 'CASH';
  }

  Future<void> _save() async {
    final name = '${_first.text.trim()} ${_last.text.trim()}'.trim();
    if (name.isEmpty || _mobile.text.trim().isEmpty) {
      nexToast(context, 'Name and mobile number are required.');
      return;
    }
    final branch = _branches.cast<Branch?>().firstWhere(
      (item) => item?.name == _branch,
      orElse: () => null,
    );
    final type = _types.cast<({String id, String name})?>().firstWhere(
      (item) => item?.name == _type,
      orElse: () => null,
    );
    setState(() => _saving = true);
    try {
      final draft = CustomerDraft()
        ..name = name
        ..phone = '$_code${_mobile.text.trim()}'
        ..email = _email.text.trim()
        ..address = [
          _line1.text.trim(),
          _line2.text.trim(),
          _state.trim(),
        ].where((part) => part.isNotEmpty).join(', ')
        ..branchId = branch?.id
        ..customerTypeId = type?.id
        ..creditType = _creditCode(_credit);
      final created = await context.read<ErpRepository>().createCustomer(draft);
      if (!mounted) return;
      nexToast(context, '${created.name} created.');
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _mobile.dispose();
    _email.dispose();
    _line1.dispose();
    _line2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Create customer',
      footer: NexButton(
        _saving ? 'Creating…' : 'Create customer',
        onPressed: _saving ? null : _save,
      ),
      body: Column(
        children: [
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Basic details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                const _CustLabel('Branch', Icons.storefront_outlined),
                _CustDrop(
                  _branch.isEmpty ? 'Branch' : _branch,
                  onTap: () => nexPick(
                    context,
                    title: 'Branch',
                    options: _branches.isEmpty
                        ? const ['No branches']
                        : [for (final branch in _branches) branch.name],
                    onPick: (v) => setState(() => _branch = v),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _CustInput(
                        'First name',
                        Icons.person_outline,
                        controller: _first,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _CustInput(
                        'Last name',
                        Icons.person_outline,
                        controller: _last,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _CustLabel('Mobile number', Icons.phone_outlined),
                _CustMobile(
                  code: _code,
                  controller: _mobile,
                  onCode: () => nexPick(
                    context,
                    title: 'Code',
                    options: const ['+91', '+971', '+1', '+44'],
                    onPick: (v) => setState(() => _code = v),
                  ),
                ),
                const SizedBox(height: 12),
                const _CustLabel('Email', Icons.mail_outline, optional: true),
                _CustBox(controller: _email, hint: 'Enter email'),
                const SizedBox(height: 12),
                const _CustLabel(
                  'Address',
                  Icons.location_on_outlined,
                  optional: true,
                ),
                _CustBox(controller: _line1, hint: 'Address line 1'),
                const SizedBox(height: 8),
                _CustBox(controller: _line2, hint: 'Address line 2'),
                const SizedBox(height: 12),
                const _CustLabel('State', Icons.map_outlined),
                _CustDrop(
                  _state,
                  onTap: () => nexPick(
                    context,
                    title: 'State',
                    options: const ['Kerala', 'Karnataka', 'Tamil Nadu'],
                    onPick: (v) => setState(() => _state = v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Customer & credit',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                const _CustLabel('Customer type', Icons.person_outline),
                _CustDrop(
                  _type.isEmpty ? 'Customer type' : _type,
                  onTap: () => nexPick(
                    context,
                    title: 'Customer type',
                    options: _types.isEmpty
                        ? const ['No types']
                        : [for (final type in _types) type.name],
                    onPick: (v) => setState(() => _type = v),
                  ),
                ),
                const SizedBox(height: 12),
                const _CustLabel('Credit type', Icons.storage_outlined),
                _CustDrop(
                  _credit,
                  onTap: () => nexPick(
                    context,
                    title: 'Credit type',
                    options: const ['No credit', '15 days', '30 days'],
                    onPick: (v) => setState(() => _credit = v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NexCard(
            onTap: () => setState(() => _taxOpen = !_taxOpen),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.sell_outlined,
                      size: 18,
                      color: Color(0xFF3A4150),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tax, interstate & loyalty',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Icon(
                      _taxOpen ? Icons.expand_less : Icons.expand_more,
                      color: const Color(0xFF6B7280),
                    ),
                  ],
                ),
                if (_taxOpen)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'GST unregistered · Intrastate · No loyalty plan',
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Customer ID is generated automatically.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustLabel extends StatelessWidget {
  const _CustLabel(this.text, this.icon, {this.optional = false});
  final String text;
  final IconData icon;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF3A4150)),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (optional) ...[
            const SizedBox(width: 4),
            const Text(
              'optional',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustInput extends StatelessWidget {
  const _CustInput(this.label, this.icon, {required this.controller});
  final String label;
  final IconData icon;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CustLabel(label, icon),
        _CustBox(controller: controller),
      ],
    );
  }
}

class _CustBox extends StatelessWidget {
  const _CustBox({required this.controller, this.hint});
  final TextEditingController controller;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.ink,
        ),
        cursorColor: AppColors.primary,
        decoration: InputDecoration(
          isCollapsed: true,
          isDense: true,
          filled: false,
          hintText: hint,
          hintStyle: const TextStyle(
            color: Color(0xFFB0B6C0),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

class _CustDrop extends StatelessWidget {
  const _CustDrop(this.value, {required this.onTap});
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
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
      ),
    );
  }
}

class _CustMobile extends StatelessWidget {
  const _CustMobile({
    required this.code,
    required this.controller,
    required this.onCode,
  });
  final String code;
  final TextEditingController controller;
  final VoidCallback onCode;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onCode,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Text(
                    code,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: Color(0xFF6B7280),
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1, height: 20, color: const Color(0xFFE3E5EB)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.phone,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink,
                ),
                cursorColor: AppColors.primary,
                decoration: const InputDecoration(
                  isCollapsed: true,
                  isDense: true,
                  filled: false,
                  hintText: 'Enter mobile number',
                  hintStyle: TextStyle(
                    color: Color(0xFFB0B6C0),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NewEntryPage extends StatefulWidget {
  const NewEntryPage({
    super.key,
    this.customer,
    this.customerId,
    this.notes,
    this.bookingId,
    this.branchId,
  });

  final String? customer;
  final String? customerId;
  final String? notes;
  final String? bookingId;
  final String? branchId;

  @override
  State<NewEntryPage> createState() => _NewEntryPageState();
}

class _NewEntryPageState extends State<NewEntryPage> {
  var _branch = '';
  var _branchId = '';
  List<Branch> _branches = [];
  Customer? _customer;
  var _customerLabel = 'Select customer';
  DateTime _receivedDate = DateTime.now();
  DateTime _expectedDate = DateTime.now().add(const Duration(days: 2));
  var _copies = 1;
  var _selectedPiece = 0;
  var _account = 'Select cash or bank';
  List<({String id, String name})> _accounts = [];
  var _warranty = false;
  late final TextEditingController _notes;
  late final TextEditingController _advance;

  @override
  void initState() {
    super.initState();
    if ((widget.customer ?? '').isNotEmpty) _customerLabel = widget.customer!;
    _notes = TextEditingController(text: widget.notes ?? '');
    _advance = TextEditingController();
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final accounts = await repo.paymentMethods();
      Customer? selected;
      if ((widget.customerId ?? '').isNotEmpty) {
        try {
          selected = await repo.customerById(widget.customerId!);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _accounts = accounts;
        if ((widget.branchId ?? '').isNotEmpty) {
          final match = branches.cast<Branch?>().firstWhere((branch) => branch?.id == widget.branchId, orElse: () => null);
          if (match != null) {
            _branch = match.name;
            _branchId = match.id;
          }
        }
        if (_branchId.isEmpty && branches.isNotEmpty) {
          _branch = branches.first.name;
          _branchId = branches.first.id;
        }
        if (selected != null) {
          _customer = selected;
          _customerLabel = selected.name;
        }
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _pickDate({required bool received}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: received ? _receivedDate : _expectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (received) {
        _receivedDate = picked;
      } else {
        _expectedDate = picked;
      }
    });
  }

  void _openDevice() {
    if (_branchId.isEmpty || _customer == null) {
      nexToast(context, 'Choose a branch and customer first.');
      return;
    }
    nexOpenFull(
      context,
      AddDevicePage(
        advance: _advance.text.trim(),
        account: _account.startsWith('Select') ? '' : _account,
        copies: _copies,
        warranty: _warranty,
        branchId: _branchId,
        branchName: _branch,
        customerId: _customer!.id,
        customerName: _customer!.name,
        received: _receivedDate,
        expectedReady: _expectedDate,
        notes: _notes.text.trim(),
        bookingId: widget.bookingId ?? '',
      ),
    );
  }

  @override
  void dispose() {
    _notes.dispose();
    _advance.dispose();
    super.dispose();
  }

  bool get _advanceEntered => (double.tryParse(_advance.text.trim()) ?? 0) > 0;

  Future<void> _bulkAdd() async {
    final quantity = await showBulkIdenticalSheet(
      context,
      deviceName: 'Device',
      complaints: 0,
      estimate: 'Not set',
      warranty: _warranty,
      initial: _copies < 2 ? 2 : _copies,
    );
    if (!mounted || quantity == null) return;
    setState(() {
      _copies = quantity;
      _selectedPiece = 0;
    });
    nexToast(context, 'Created ${quantity - 1} identical device entries.');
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
          'New service entry',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.ink,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
        children: [
          Row(
            children: [
              Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  '1 of 3 · Intake',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => nexOpenFull(context, const ServiceBookingsPage()),
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'View bookings',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const _StepBar(value: 0.34),
          const SizedBox(height: 14),
          _IntakeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _EntryLabel('Branch *'),
                _EntryField(
                  icon: Icons.storefront_outlined,
                  text: _branch.isEmpty ? 'Branch' : _branch,
                  onTap: () => nexPick(
                    context,
                    title: 'Branch',
                    options: _branches.isEmpty
                        ? const ['No branches']
                        : [for (final branch in _branches) branch.name],
                    onPick: (value) {
                      final match = _branches.cast<Branch?>().firstWhere(
                        (item) => item?.name == value,
                        orElse: () => null,
                      );
                      setState(() {
                        _branch = value;
                        _branchId = match?.id ?? '';
                      });
                    },
                  ),
                ),
                const SizedBox(height: 14),
                const _EntryLabel('Customer *'),
                _EntryField(
                  icon: Icons.person_outline,
                  text: _customerLabel,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 1,
                        height: 22,
                        color: const Color(0xFFE4E6EC),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Change',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  onTap: () => nexOpenFull(
                    context,
                    SelectCustomerPage(
                      onPicked: (customer) => setState(() {
                        _customer = customer;
                        _customerLabel = customer.code.isEmpty
                            ? customer.name
                            : '${customer.name}, ${customer.code}';
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _EntryLabel('Received'),
                          _EntryField(
                            icon: Icons.calendar_today_outlined,
                            text: formatDate(_receivedDate),
                            onTap: () => _pickDate(received: true),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _EntryLabel('Expected ready'),
                          _EntryField(
                            icon: Icons.calendar_today_outlined,
                            text: formatDate(_expectedDate),
                            onTap: () => _pickDate(received: false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const _EntryLabel('Notes'),
                TextField(
                  controller: _notes,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                    border: _entryBorder,
                    enabledBorder: _entryBorder,
                    focusedBorder: _entryBorder.copyWith(
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _EntryLabel(
                  _advanceEntered
                      ? 'Advance received *'
                      : 'Advance received (optional)',
                ),
                TextField(
                  controller: _advance,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    prefixText: '₹ ',
                    hintText: '0.00',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: _entryBorder,
                    enabledBorder: _entryBorder,
                    focusedBorder: _entryBorder.copyWith(
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _EntryLabel(
                  _advanceEntered
                      ? 'Received in (cash / bank) *'
                      : 'Received in (cash / bank)',
                ),
                _EntryField(
                  icon: Icons.account_balance_wallet_outlined,
                  text: _account,
                  onTap: () => nexPick(
                    context,
                    title: 'Account that received the advance',
                    options: _accounts.isEmpty
                        ? const ['No payment methods']
                        : [for (final account in _accounts) account.name],
                    onPick: (value) => setState(() => _account = value),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Posts a receipt against the job card and nets off the bill later. Leave the amount blank if none.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _IntakeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Devices ($_copies)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Warranty service',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Switch(
                      value: _warranty,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.primary,
                      inactiveThumbColor: Colors.white,
                      inactiveTrackColor: const Color(0xFFE5E7EB),
                      trackOutlineColor: const WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                      onChanged: (value) => setState(() => _warranty = value),
                    ),
                  ],
                ),
                const Text(
                  'The warranty period is chosen when the device is billed.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < _copies; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Material(
                    color: _selectedPiece == i ? AppColors.soft : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => setState(() => _selectedPiece = i),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedPiece == i
                                ? AppColors.primary
                                : const Color(0xFFE6E8EE),
                            width: _selectedPiece == i ? 1.4 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.laptop_mac_outlined,
                              size: 22,
                              color: AppColors.ink,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Device ${i + 1}',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      if (i > 0)
                                        const NexPill(
                                          'Same piece',
                                          tone: NexTone.blue,
                                        ),
                                      if (_warranty)
                                        const NexPill(
                                          'Warranty',
                                          tone: NexTone.green,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Details on the next step',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _selectedPiece == i
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: _selectedPiece == i
                                  ? AppColors.primary
                                  : const Color(0xFFD0D5DD),
                              size: 20,
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: _openDevice,
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 20,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _openDevice,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add device'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(
                          color: AppColors.primary,
                          width: 1.3,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    TextButton.icon(
                      onPressed: _bulkAdd,
                      icon: const Icon(Icons.layers_outlined, size: 18),
                      label: const Text('Bulk add identical'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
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
            onPressed: () {
              if (_advanceEntered && _account.startsWith('Select')) {
                nexToast(
                  context,
                  'Choose the cash or bank account that received the advance.',
                );
                return;
              }
              _openDevice();
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Continue to devices'),
          ),
        ),
      ),
    );
  }
}

const _entryBorder = OutlineInputBorder(
  borderRadius: BorderRadius.all(Radius.circular(12)),
  borderSide: BorderSide(color: Color(0xFFE3E5EB)),
);

class _EntryLabel extends StatelessWidget {
  const _EntryLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
      ),
    );
  }
}

class _EntryField extends StatelessWidget {
  const _EntryField({required this.text, this.icon, this.trailing, this.onTap});

  final String text;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: const Color(0xFF4B5160)),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
              trailing ??
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: Color(0xFF6B7280),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntakeCard extends StatelessWidget {
  const _IntakeCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9EF)),
      ),
      child: child,
    );
  }
}

class _StepBar extends StatelessWidget {
  const _StepBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 4,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fill = constraints.maxWidth * value;
            return Stack(
              children: [
                const ColoredBox(
                  color: Color(0xFFE6E8EE),
                  child: SizedBox.expand(),
                ),
                SizedBox(
                  width: fill,
                  child: const ColoredBox(color: AppColors.primary),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class AddDevicePage extends StatefulWidget {
  const AddDevicePage({
    super.key,
    this.advance = '',
    this.account = '',
    this.copies = 1,
    this.warranty = false,
    this.branchId = '',
    this.branchName = '',
    this.customerId = '',
    this.customerName = '',
    this.received,
    this.expectedReady,
    this.notes = '',
    this.bookingId = '',
  });

  final String advance;
  final String account;
  final int copies;
  final bool warranty;
  final String branchId;
  final String branchName;
  final String customerId;
  final String customerName;
  final DateTime? received;
  final DateTime? expectedReady;
  final String notes;
  final String bookingId;

  @override
  State<AddDevicePage> createState() => _AddDevicePageState();
}

class _AddDevicePageState extends State<AddDevicePage> {
  final _model = TextEditingController();
  final _serial = TextEditingController();
  final _problem = TextEditingController();
  var _type = 'Device type';
  var _typeId = '';
  var _brand = 'Brand';
  var _modelId = '';
  List<ServiceType> _types = [];
  List<DeviceModel> _models = [];
  List<String> _brands = [];
  var _charger = true;
  var _bag = false;
  var _lock = 'None / open';
  var _showFields = false;
  var _photos = 0;
  late bool _warranty;
  final _serviceCharge = TextEditingController();
  final _partsCharge = TextEditingController();
  final _complaints = <String>[];
  final _plannedSpares = <CatalogProduct>[];
  var _spareCatalog = <CatalogProduct>[];
  final _imei = TextEditingController();
  final _color = TextEditingController();
  final _storage = TextEditingController();

  @override
  void initState() {
    super.initState();
    _warranty = widget.warranty;
    _loadLookups();
  }

  String get _spareBranchId {
    if (widget.branchId.trim().isNotEmpty) return widget.branchId.trim();
    return context.read<SessionViewModel>().branchId ?? '';
  }

  Future<void> _openSparePicker() async {
    FocusScope.of(context).unfocus();
    var products = [
      for (final product in _spareCatalog)
        if (!_plannedSpares.any((spare) => spare.id == product.id)) product,
    ];
    if (products.isEmpty) {
      try {
        final loaded = await context.read<ErpRepository>().searchProducts(
          '',
          _spareBranchId,
          ProductKind.spare,
        );
        if (!mounted) return;
        _spareCatalog = loaded;
        products = [
          for (final product in loaded)
            if (!_plannedSpares.any((spare) => spare.id == product.id)) product,
        ];
      } catch (error) {
        if (!mounted) return;
        nexToast(context, '$error');
        return;
      }
    }
    if (!mounted) return;
    final labels = [for (final product in products) product.name];
    await nexPick(
      context,
      title: 'Suggested spares',
      options: labels.isEmpty ? const ['No spares'] : labels,
      onPick: (value) {
        if (value == 'No spares') return;
        final index = labels.indexOf(value);
        if (index < 0) return;
        _addSpare(products[index]);
      },
    );
  }

  void _addSpare(CatalogProduct product) {
    if (_plannedSpares.any((spare) => spare.id == product.id)) return;
    setState(() {
      _plannedSpares.add(product);
      final parts = _plannedSpares.fold<double>(0, (sum, spare) => sum + spare.price);
      if (parts > 0) _partsCharge.text = parts.toStringAsFixed(parts.truncateToDouble() == parts ? 0 : 2);
    });
  }

  Future<void> _loadLookups() async {
    try {
      final repo = context.read<ErpRepository>();
      final types = await repo.serviceTypes();
      final models = await repo.models();
      final brands = await repo.brands();
      List<CatalogProduct> spares = const [];
      try {
        spares = await repo.searchProducts('', _spareBranchId, ProductKind.spare);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _types = types;
        _models = models;
        _brands = brands;
        _spareCatalog = spares;
        if (types.isNotEmpty) {
          _type = types.first.name;
          _typeId = types.first.id;
        }
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  List<DeviceModel> get _modelsForType {
    if (_typeId.isEmpty) return _models;
    final matched = _models.where((model) => model.serviceTypeId == _typeId).toList();
    return matched.isEmpty ? _models : matched;
  }

  void _openReview() {
    if (_typeId.isEmpty) {
      nexToast(context, 'Choose a device type.');
      return;
    }
    final description = [
      _model.text.trim(),
      _serial.text.trim(),
      _problem.text.trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
    nexOpenFull(
      context,
      ReviewEntryPage(
        serviceAmount: _serviceValue,
        partsAmount: _partsValue,
        warranty: _warranty,
        copies: widget.copies,
        advance: widget.advance,
        account: widget.account,
        branchId: widget.branchId,
        branchName: widget.branchName,
        customerId: widget.customerId,
        customerName: widget.customerName.isEmpty ? 'Customer' : widget.customerName,
        received: widget.received,
        expectedReady: widget.expectedReady,
        notes: widget.notes,
        bookingId: widget.bookingId,
        serviceTypeId: _typeId,
        modelId: _modelId,
        modelName: _model.text.trim().isEmpty ? _type : _model.text.trim(),
        description: description,
        complaints: List<String>.from(_complaints),
        plannedSpares: [
          for (final spare in _plannedSpares)
            PlannedSpareDraft(
              productId: spare.id,
              productName: spare.name,
              estimatedUnitPrice: spare.price,
            ),
        ],
      ),
    );
  }

  double get _serviceValue =>
      double.tryParse(_serviceCharge.text.replaceAll(',', '')) ?? 0;
  double get _partsValue =>
      double.tryParse(_partsCharge.text.replaceAll(',', '')) ?? 0;

  @override
  void dispose() {
    _model.dispose();
    _serial.dispose();
    _problem.dispose();
    _imei.dispose();
    _color.dispose();
    _storage.dispose();
    _serviceCharge.dispose();
    _partsCharge.dispose();
    super.dispose();
  }

  void _addPhoto(String message) {
    if (_photos >= 5) {
      nexToast(context, 'Five photos is the limit.');
      return;
    }
    setState(() => _photos += 1);
    nexToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Add device',
      footer: NexButton(
        'Save device',
        onPressed: _openReview,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '2 of 3 · Device details',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(
              value: 0.66,
              minHeight: 6,
              color: AppColors.primary,
              backgroundColor: Color(0xFFE6E8EE),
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
                    const _AddLabel('Device type *'),
                    _AddDrop(
                      _type,
                      icon: Icons.laptop_mac_outlined,
                      onTap: () => nexPick(
                        context,
                        title: 'Device type',
                        options: _types.isEmpty
                            ? const ['No types']
                            : [for (final type in _types) type.name],
                        onPick: (value) {
                          final match = _types.cast<ServiceType?>().firstWhere(
                            (item) => item?.name == value,
                            orElse: () => null,
                          );
                          setState(() {
                            _type = value;
                            _typeId = match?.id ?? '';
                            _model.clear();
                            _modelId = '';
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _AddLabel('Brand'),
                    _AddDrop(
                      _brand,
                      onTap: () => nexPick(
                        context,
                        title: 'Brand',
                        options: _brands.isEmpty ? const ['No brands'] : _brands,
                        onPick: (value) => setState(() => _brand = value),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const _AddLabel('Model *'),
          _AddDrop(
            _model.text.trim().isEmpty ? 'Select model' : _model.text,
            icon: Icons.search,
            onTap: () {
              final options = [
                for (final model in _modelsForType)
                  model.brand.isEmpty ? model.name : '${model.brand} ${model.name}',
              ];
              nexPick(
                context,
                title: 'Model',
                options: options.isEmpty ? const ['No models'] : options,
                onPick: (value) {
                  final match = _modelsForType.cast<DeviceModel?>().firstWhere(
                    (item) =>
                        item != null &&
                        (item.brand.isEmpty ? item.name : '${item.brand} ${item.name}') == value,
                    orElse: () => null,
                  );
                  setState(() {
                    _model.text = match?.name ?? value;
                    _modelId = match?.id ?? '';
                    if ((match?.brand ?? '').isNotEmpty) _brand = match!.brand;
                  });
                },
              );
            },
          ),
          const SizedBox(height: 10),
          const _AddLabel('Serial number'),
          _AddField(controller: _serial),
          const SizedBox(height: 10),
          const _AddLabel('Complaints *'),
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE3E5EB)),
            ),
            child: Row(
              children: [
                for (final item in _complaints) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F4),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => setState(() => _complaints.remove(item)),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                InkWell(
                  onTap: () => nexPick(
                    context,
                    title: 'Complaint',
                    options: const [
                      'Battery issue',
                      'No power',
                      'Screen damage',
                    ],
                    onPick: (value) => setState(() {
                      if (!_complaints.contains(value)) _complaints.add(value);
                    }),
                  ),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: AppColors.primary),
                    ),
                    child: const Text(
                      '+ Add',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const _AddLabel('Problem description'),
          _AddField(controller: _problem, height: 64, maxLines: 2),
          const SizedBox(height: 10),
          const _AddLabel('Suggested spares (optional)'),
          _AddDrop(
            'Search and select a spare…',
            icon: Icons.search,
            onTap: _openSparePicker,
          ),
          if (_plannedSpares.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final spare in _plannedSpares)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: NexCard(
                  child: Row(
                    children: [
                      Expanded(child: Text(spare.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                      Text(money(spare.price), style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => setState(() {
                          _plannedSpares.removeWhere((item) => item.id == spare.id);
                          final parts = _plannedSpares.fold<double>(0, (sum, item) => sum + item.price);
                          _partsCharge.text = parts <= 0 ? '' : parts.toStringAsFixed(parts.truncateToDouble() == parts ? 0 : 2);
                        }),
                        child: const Icon(Icons.close, size: 16, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 10),
          const _AddLabel('Estimate (told to the customer)'),
          Row(
            children: [
              Expanded(
                child: _MoneyBox(
                  'Service charge',
                  _serviceCharge,
                  onChanged: () => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MoneyBox(
                  'Spare / parts',
                  _partsCharge,
                  onChanged: () => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          NexCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Estimated total',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '₹${(_serviceValue + _partsValue).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Enter service and parts separately, or put the whole amount in one. You can adjust it at billing.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Warranty service',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Switch(
                      value: _warranty,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.primary,
                      inactiveThumbColor: Colors.white,
                      inactiveTrackColor: const Color(0xFFE5E7EB),
                      trackOutlineColor: const WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                      onChanged: (value) => setState(() => _warranty = value),
                    ),
                  ],
                ),
                const Text(
                  'The warranty period is chosen when the device is billed.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final quantity = await showBulkIdenticalSheet(
                  context,
                  deviceName: '$_brand ${_model.text}',
                  complaints: _complaints.length,
                  estimate:
                      '₹${(_serviceValue + _partsValue).toStringAsFixed(2)}',
                  warranty: _warranty,
                );
                if (!context.mounted || quantity == null) return;
                nexToast(
                  context,
                  '$quantity identical devices will be saved with this piece.',
                );
              },
              icon: const Icon(Icons.layers_outlined, size: 18),
              label: const Text('Bulk add identical'),
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              children: [
                InkWell(
                  onTap: () => setState(() => _showFields = !_showFields),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.tune,
                        size: 18,
                        color: Color(0xFF3A4150),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Custom fields',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Icon(
                        _showFields ? Icons.expand_less : Icons.chevron_right,
                        color: const Color(0xFFC5CAD3),
                      ),
                    ],
                  ),
                ),
                if (_showFields) ...[
                  const SizedBox(height: 8),
                  _AddField(controller: _imei, hint: 'IMEI'),
                  const SizedBox(height: 8),
                  _AddField(controller: _color, hint: 'Color'),
                  const SizedBox(height: 8),
                  _AddField(controller: _storage, hint: 'Storage'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Collected items',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _AddCheck(
                        'Charger',
                        _charger,
                        () => setState(() => _charger = !_charger),
                      ),
                    ),
                    Expanded(
                      child: _AddCheck(
                        'Bag',
                        _bag,
                        () => setState(() => _bag = !_bag),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            onTap: () => nexPick(
              context,
              title: 'Device lock',
              options: const ['None / open', 'PIN', 'Pattern', 'Password'],
              onPick: (value) => setState(() => _lock = value),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: Color(0xFF3A4150),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Device lock',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  _lock,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.image_outlined,
                      size: 18,
                      color: Color(0xFF3A4150),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Photos  $_photos/5',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const _PhotoThumb(),
                    const SizedBox(width: 8),
                    _DashAction(
                      Icons.photo_camera_outlined,
                      onTap: () => _addPhoto('Camera photo added.'),
                    ),
                    const SizedBox(width: 8),
                    _DashAction(
                      Icons.upload_outlined,
                      onTap: () => _addPhoto('Photo attached.'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddLabel extends StatelessWidget {
  const _AddLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _AddDrop extends StatelessWidget {
  const _AddDrop(this.value, {this.icon, required this.onTap});
  final String value;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: const Color(0xFF3A4150)),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddField extends StatelessWidget {
  const _AddField({
    required this.controller,
    this.icon,
    this.clearable = false,
    this.height = 40,
    this.maxLines = 1,
    this.hint,
    this.onChanged,
  });
  final TextEditingController controller;
  final IconData? icon;
  final bool clearable;
  final double height;
  final int maxLines;
  final String? hint;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final multiline = maxLines > 1;
    return Container(
      height: height,
      padding: EdgeInsets.fromLTRB(
        10,
        multiline ? 8 : 0,
        10,
        multiline ? 8 : 0,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Row(
              crossAxisAlignment: multiline
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: const Color(0xFF9AA1AE)),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: TextField(
                    controller: controller,
                    maxLines: maxLines,
                    onChanged: onChanged,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                    cursorColor: AppColors.primary,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      isDense: true,
                      filled: false,
                      hintText: hint,
                      hintStyle: const TextStyle(
                        color: Color(0xFF9AA1AE),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (clearable)
                  InkWell(
                    onTap: controller.clear,
                    child: const Icon(
                      Icons.close,
                      size: 16,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (multiline)
            const Positioned(
              right: 0,
              bottom: 0,
              child: Icon(
                Icons.open_in_full,
                size: 12,
                color: Color(0xFFC5CAD3),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddCheck extends StatelessWidget {
  const _AddCheck(this.label, this.on, this.onTap);
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: on ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: on ? AppColors.primary : const Color(0xFFD0D5DD),
                  width: 1.4,
                ),
              ),
              child: on
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: const SizedBox(
        width: 64,
        height: 64,
        child: CustomPaint(painter: _LaptopShotPainter()),
      ),
    );
  }
}

class _LaptopShotPainter extends CustomPainter {
  const _LaptopShotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF3F4F6),
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 14, size.width - 16, size.height - 28),
      const Radius.circular(3),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF1F2937));
    final screen = RRect.fromRectAndRadius(
      Rect.fromLTWH(12, 17, size.width - 24, size.height - 36),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF60A5FA), Color(0xFF1D4ED8)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(screen.outerRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4, size.height - 16, size.width - 8, 6),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF9CA3AF),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DashAction extends StatelessWidget {
  const _DashAction(this.icon, {required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: CustomPaint(
        painter: _DashPainter(),
        child: SizedBox(
          width: 64,
          height: 64,
          child: Icon(icon, size: 20, color: const Color(0xFF6B7280)),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD0D5DD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Offset(1, 1) & Size(62, 62),
          const Radius.circular(8),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 4), paint);
        distance += 7;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MoneyBox extends StatelessWidget {
  const _MoneyBox(this.label, this.controller, {required this.onChanged});
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => onChanged(),
          style: const TextStyle(fontWeight: FontWeight.w700),
          decoration: const InputDecoration(isDense: true, prefixText: '₹ '),
        ),
      ],
    );
  }
}

Future<int?> showBulkIdenticalSheet(
  BuildContext context, {
  required String deviceName,
  required int complaints,
  required String estimate,
  required bool warranty,
  int initial = 2,
}) {
  var quantity = initial.clamp(2, 100);
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          final added = quantity - 1;
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bulk add identical devices',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deviceName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$complaints complaint${complaints == 1 ? '' : 's'} will be copied',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Estimate $estimate',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        warranty
                            ? 'Warranty service on'
                            : 'Warranty service off',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Total quantity',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _QtyStep(
                      Icons.remove,
                      () => setSheet(
                        () => quantity = (quantity - 1).clamp(2, 100),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        '$quantity',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _QtyStep(
                      Icons.add,
                      () => setSheet(
                        () => quantity = (quantity + 1).clamp(2, 100),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Includes the current device. Up to 100 devices can be created at once.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                const NexInfo(
                  'Model, complaints, problem description, estimates, warranty, and collected items will be copied. Photos, custom fields, and the device lock stay empty.',
                ),
                const SizedBox(height: 8),
                Text(
                  '$added new device${added == 1 ? '' : 's'} will be added, for $quantity total.',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                NexButton(
                  'Create $quantity devices',
                  onPressed: () => Navigator.pop(sheetContext, quantity),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _QtyStep extends StatelessWidget {
  const _QtyStep(this.icon, this.onTap);
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFFE3E5EB)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: AppColors.primary),
        ),
      ),
    );
  }
}

class ReviewEntryPage extends StatefulWidget {
  const ReviewEntryPage({
    super.key,
    this.serviceAmount = 0,
    this.partsAmount = 0,
    this.warranty = false,
    this.copies = 1,
    this.advance = '',
    this.account = '',
    this.branchId = '',
    this.branchName = '',
    this.customerId = '',
    this.customerName = '',
    this.received,
    this.expectedReady,
    this.notes = '',
    this.bookingId = '',
    this.serviceTypeId = '',
    this.modelId = '',
    this.modelName = 'Device',
    this.description = '',
    this.complaints = const [],
    this.plannedSpares = const [],
  });

  final double serviceAmount;
  final double partsAmount;
  final bool warranty;
  final int copies;
  final String advance;
  final String account;
  final String branchId;
  final String branchName;
  final String customerId;
  final String customerName;
  final DateTime? received;
  final DateTime? expectedReady;
  final String notes;
  final String bookingId;
  final String serviceTypeId;
  final String modelId;
  final String modelName;
  final String description;
  final List<String> complaints;
  final List<PlannedSpareDraft> plannedSpares;

  @override
  State<ReviewEntryPage> createState() => _ReviewEntryPageState();
}

class _ReviewEntryPageState extends State<ReviewEntryPage> {
  late final TextEditingController _dellService;
  late final TextEditingController _dellParts;
  late bool _dellWarranty;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _dellService = TextEditingController(
      text: '₹${widget.serviceAmount.toStringAsFixed(0)}',
    );
    _dellParts = TextEditingController(
      text: '₹${widget.partsAmount.toStringAsFixed(0)}',
    );
    _dellWarranty = widget.warranty;
  }

  @override
  void dispose() {
    _dellService.dispose();
    _dellParts.dispose();
    super.dispose();
  }

  double _money(TextEditingController controller) {
    final raw = controller.text.replaceAll('₹', '').replaceAll(',', '').trim();
    return double.tryParse(raw) ?? 0;
  }

  Future<void> _save() async {
    if (widget.branchId.isEmpty || widget.customerId.isEmpty) {
      nexToast(context, 'Choose a branch and customer first.');
      return;
    }
    if (widget.serviceTypeId.isEmpty) {
      nexToast(context, 'Choose a device type first.');
      return;
    }
    setState(() => _saving = true);
    try {
      final draft = EntryDraft()
        ..branchId = widget.branchId
        ..customerId = widget.customerId
        ..received = widget.received ?? DateTime.now()
        ..estimatedReady = widget.expectedReady
        ..notes = widget.notes
        ..bookingId = widget.bookingId.isEmpty ? null : widget.bookingId;
      final copies = widget.copies < 1 ? 1 : widget.copies;
      for (var i = 0; i < copies; i++) {
        final device = DeviceDraft()
          ..serviceTypeId = widget.serviceTypeId
          ..modelId = widget.modelId.isEmpty ? null : widget.modelId
          ..description = widget.description
          ..estimate = _money(_dellService) + _money(_dellParts)
          ..serviceAmount = _money(_dellService)
          ..spareAmount = _money(_dellParts)
          ..inWarranty = _dellWarranty;
        device.complaints.addAll(widget.complaints);
        device.plannedSpares.addAll(widget.plannedSpares);
        draft.devices.add(device);
      }
      final created = await context.read<ErpRepository>().createEntry(draft);
      if (widget.bookingId.isNotEmpty) {
        try {
          await context.read<ErpRepository>().convertBookingToIntake(widget.bookingId);
        } catch (_) {}
      }
      if (!mounted) return;
      nexToast(context, '${created.serviceNo} saved.');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => EntryOverviewPage(
            entryId: created.id,
            code: created.serviceNo,
            fresh: true,
            advance: widget.advance,
            account: widget.account,
            warranty: _dellWarranty,
            serviceAmount: _money(_dellService),
            partsAmount: _money(_dellParts),
            copies: copies,
          ),
        ),
        (route) => route.isFirst,
      );
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Review entry',
      footer: NexButton(
        _saving ? 'Saving…' : 'Save service entry',
        onPressed: _saving ? null : _save,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '3 of 3 · Review & estimate',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(
              value: 1,
              minHeight: 6,
              color: AppColors.primary,
              backgroundColor: Color(0xFFE6E8EE),
            ),
          ),
          const SizedBox(height: 12),
          NexCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.soft,
                  child: Icon(
                    Icons.person_outline,
                    size: 20,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.customerName.isEmpty ? 'Customer' : widget.customerName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (widget.branchName.isNotEmpty) widget.branchName,
                          if (widget.received != null) formatDate(widget.received!),
                          if (widget.expectedReady != null) formatDate(widget.expectedReady!),
                        ].join(' · '),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Devices (${widget.copies < 1 ? 1 : widget.copies})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 15,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Edit',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _EstimateCard(
            icon: Icons.laptop_mac_outlined,
            name: widget.copies > 1
                ? '${widget.modelName} × ${widget.copies}'
                : widget.modelName,
            chips: [
              for (final complaint in widget.complaints) (complaint, NexTone.blue),
              if (widget.copies > 1) const ('Same piece', NexTone.blue),
            ],
            note: widget.description,
            service: _dellService,
            parts: _dellParts,
            warranty: _dellWarranty,
            onWarranty: (value) => setState(() => _dellWarranty = value),
          ),
          const SizedBox(height: 8),
          NexCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Estimated total',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Before tax',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹${((_money(_dellService) + _money(_dellParts)) * (widget.copies < 1 ? 1 : widget.copies)).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          if (widget.advance.isNotEmpty) ...[
            const SizedBox(height: 8),
            NexCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Advance received',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹${widget.advance}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  if (widget.account.isNotEmpty)
                    Text(
                      'Received in ${widget.account}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  const SizedBox(height: 4),
                  const Text(
                    'Nets off the bill when it is generated.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          NexButton(
            'Add another device',
            icon: Icons.add,
            outline: true,
            onPressed: () => nexOpenFull(context, const AddDevicePage()),
          ),
        ],
      ),
    );
  }
}

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({
    required this.icon,
    required this.name,
    required this.chips,
    required this.service,
    required this.parts,
    required this.warranty,
    required this.onWarranty,
    this.note = '',
  });

  final IconData icon;
  final String name;
  final List<(String, NexTone)> chips;
  final String note;
  final TextEditingController service;
  final TextEditingController parts;
  final bool warranty;
  final ValueChanged<bool> onWarranty;

  @override
  Widget build(BuildContext context) {
    return NexCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: const Color(0xFF3A4150)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final chip in chips) _ReviewPill(chip.$1, chip.$2),
                      ],
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        note,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _Money('Service charge', service)),
              const SizedBox(width: 8),
              Expanded(child: _Money('Parts', parts)),
            ],
          ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Warranty service',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              Transform.scale(
                scale: 0.78,
                alignment: Alignment.centerRight,
                child: Switch(
                  value: warranty,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppColors.primary,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: const Color(0xFFE5E7EB),
                  trackOutlineColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                  onChanged: onWarranty,
                ),
              ),
            ],
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'The warranty period is chosen when the device is billed.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewPill extends StatelessWidget {
  const _ReviewPill(this.label, this.tone);
  final String label;
  final NexTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Money extends StatelessWidget {
  const _Money(this.label, this.controller);
  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 40,
          padding: const EdgeInsets.only(left: 10, right: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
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
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const Icon(
                Icons.edit_outlined,
                size: 15,
                color: Color(0xFF9AA1AE),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CancelEntryPage extends StatefulWidget {
  const CancelEntryPage({
    super.key,
    this.entryId = '',
    this.serviceNo = '',
    this.customer = '',
    this.branch = '',
    this.device = '',
    this.deviceCount = 0,
  });

  final String entryId;
  final String serviceNo;
  final String customer;
  final String branch;
  final String device;
  final int deviceCount;

  @override
  State<CancelEntryPage> createState() => _CancelEntryPageState();
}

class _CancelEntryPageState extends State<CancelEntryPage> {
  var _reason = 'Duplicate service entry';
  var _checked = false;

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Cancel service entry',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NexButton('Keep entry', onPressed: () => Navigator.pop(context)),
          const SizedBox(height: 8),
          NexButton(
            'Cancel entry',
            outline: true,
            onPressed: _checked
                ? () async {
                    if (widget.entryId.isEmpty) {
                      nexToast(context, 'This entry is no longer available.');
                      return;
                    }
                    try {
                      await context.read<ErpRepository>().cancelEntry(widget.entryId, _reason);
                      if (!context.mounted) return;
                      nexToast(context, '${widget.serviceNo.isEmpty ? 'Entry' : widget.serviceNo} cancelled.');
                      Navigator.pop(context);
                    } catch (error) {
                      if (!context.mounted) return;
                      nexToast(context, '$error');
                    }
                  }
                : null,
          ),
        ],
      ),
      body: Column(
        children: [
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.description_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.serviceNo.isEmpty ? 'Service entry' : widget.serviceNo}${widget.branch.isEmpty ? '' : ' · ${widget.branch}'}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        widget.customer.isEmpty ? 'Customer' : widget.customer,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Text(
                        '${widget.deviceCount == 0 ? 1 : widget.deviceCount} device',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.smartphone_outlined),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.device.isEmpty ? 'Device' : widget.device,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const NexPill('Awaiting assignment', tone: NexTone.blue),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Reason for cancellation *'),
                NexSelect(
                  value: _reason,
                  onTap: () => nexPick(
                    context,
                    title: 'Reason',
                    options: const [
                      'Duplicate service entry',
                      'Customer withdrew',
                      'Created by mistake',
                    ],
                    onPick: (v) => setState(() => _reason = v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexInfo(
            'This cancels the entire entry. For an unrepaired device, use Cannot repair instead.',
            tone: NexTone.amber,
            icon: Icons.warning_amber_rounded,
          ),
          const SizedBox(height: 10),
          NexCard(
            child: NexCheckRow(
              label: 'I have checked the entry number.',
              value: _checked,
              onChanged: (v) => setState(() => _checked = v),
            ),
          ),
        ],
      ),
    );
  }
}

class EntryPrintPage extends StatefulWidget {
  const EntryPrintPage({
    super.key,
    this.entryId = '',
    this.code = '',
    this.sticker = false,
  });

  final String entryId;
  final String code;
  final bool sticker;

  @override
  State<EntryPrintPage> createState() => _EntryPrintPageState();
}

class _EntryPrintPageState extends State<EntryPrintPage> {
  var _loading = true;
  String? _error;
  EntryDetail? _detail;
  Map<String, dynamic> _sticker = {};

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
      final detail = widget.entryId.isNotEmpty
          ? await repo.getEntry(widget.entryId)
          : await repo.entryByServiceNo(widget.code);
      Map<String, dynamic> sticker = {};
      if (widget.sticker) {
        try {
          sticker = await repo.stickerConfig();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _sticker = sticker;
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
    final detail = _detail;
    return NexScaffold(
      title: widget.sticker ? 'Print sticker' : 'Print entry',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))
              : detail == null
                  ? const Text('Entry not found.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NexCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(detail.entry.serviceNo, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 6),
                              Text('${detail.customer.name} · ${detail.customer.phone}'),
                              Text(detail.branch.name, style: const TextStyle(color: AppColors.muted)),
                              Text('Received ${formatDate(detail.entry.receivedAt)}', style: const TextStyle(color: AppColors.muted)),
                              if (widget.sticker && _sticker.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Sticker ${_sticker['size'] ?? ''} · ${_sticker['template'] ?? 'standard'}',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final item in detail.devices) ...[
                          NexCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.label, style: const TextStyle(fontWeight: FontWeight.w800)),
                                Text(item.serviceType.name, style: const TextStyle(color: AppColors.muted)),
                                if (item.device.complaints.isNotEmpty)
                                  Text(item.device.complaints.map((complaint) => complaint.title).join(', ')),
                                if (item.device.accessories.isNotEmpty)
                                  Text('Accessories: ${item.device.accessories.join(', ')}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
    );
  }
}
