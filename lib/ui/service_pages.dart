import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/layout/responsive.dart';
import '../core/model/collect_bill.dart';
import '../core/model/details.dart';
import '../core/model/drafts.dart';
import '../core/model/entities.dart';
import '../core/model/permissions.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import '../core/util/intake_photo_session.dart';
import 'billing_pages.dart';
import 'booking_pages.dart';
import 'collect_bill_view.dart';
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
                      .resolveEntry(serviceNo: query);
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
    final canCreate =
        context.watch<SessionViewModel>().user?.can(Perm.entryCreate) ?? false;
    final cards = <Widget>[
      for (final entry in _entries)
        if (_visible(entry))
          _EntryCard(
            entryId: entry.id,
            code: entry.serviceNo,
            customer: entry.customerName,
            phone: entry.customerPhone,
            status: entryStatusLabel(entry.status),
            tone: entry.status == EntryStatus.ready ||
                    entry.status == EntryStatus.closed
                ? NexTone.green
                : NexTone.blue,
            received:
                'Received ${formatDate(entry.receivedAt)} · ${entry.branchName}',
            canReturn: entry.status == EntryStatus.closed &&
                (context.read<SessionViewModel>().user?.can(Perm.returns) ??
                    false),
            hasCantRepair: entry.hasCantRepair,
            devices: [
              for (final device in entry.devices)
                _Device(
                  device.label,
                  stageLabel(device.stage),
                  NexTone.blue,
                  Icons.devices_outlined,
                  outline: device.cantRepair,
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
          if (canCreate)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: MediaQuery.sizeOf(context).width < 380
                  ? IconButton.filled(
                      onPressed: () =>
                          nexOpenFull(context, const NewEntryPage()),
                      icon: const Icon(Icons.add, size: 18),
                      tooltip: 'New entry',
                    )
                  : FilledButton.icon(
                      onPressed: () =>
                          nexOpenFull(context, const NewEntryPage()),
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
      body: NexResponsiveBody(
        child: NexRefresh(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: NexLayout.pagePadding(context),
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
                _LayoutChip(
                  'Table',
                  _table,
                  () => setState(() => _table = true),
                ),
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
      ),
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
                      color:
                          i == index ? AppColors.primary : Colors.transparent,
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
    final table = NexCard(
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
              onTap: () => nexOpenFull(
                context,
                EntryOverviewPage(code: row.code, entryId: row.entryId),
              ),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 420) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: 420, child: table),
        );
      },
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
    this.hasCantRepair = false,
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
  final bool hasCantRepair;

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
              if (hasCantRepair) ...[
                const NexPill("Can't repair", tone: NexTone.red),
                const SizedBox(width: 6),
              ],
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
                          deviceLabel:
                              devices.isEmpty ? '' : devices.first.name,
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
          if (device.outline) ...[
            const NexPill("Can't repair", tone: NexTone.red),
            const SizedBox(width: 6),
          ],
          NexPill(device.stage, tone: device.tone),
          const Icon(Icons.chevron_right, size: 20, color: Color(0xFFC5CAD3)),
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
    this.securityType = '',
    this.securityValue = '',
    List<DevicePhoto>? photos,
    this.checked = true,
    this.cantRepair = false,
    this.cantRepairExplanation = '',
    this.cantRepairFromStage = '',
    this.cantRepairToStage = '',
    JobSummary? summary,
  })  : view = reached,
        photos = photos ?? [],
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
  String securityType;
  String securityValue;
  List<DevicePhoto> photos;
  bool checked;

  bool get hasLock {
    final type = securityType.toUpperCase();
    return (type == 'PIN' || type == 'PATTERN' || type == 'PASSWORD') &&
        securityValue.trim().isNotEmpty;
  }

  bool get pattern => securityType.toUpperCase() == 'PATTERN';

  String get lockLabel {
    switch (securityType.toUpperCase()) {
      case 'PATTERN':
        return 'Pattern recorded';
      case 'PIN':
        return 'PIN recorded';
      case 'PASSWORD':
        return 'Password recorded';
      default:
        return 'None / open';
    }
  }

  List<int> get patternDots {
    final dots = <int>[];
    for (final part in securityValue.split('-')) {
      final dot = int.tryParse(part.trim());
      if (dot != null && dot >= 0 && dot <= 8) dots.add(dot);
    }
    return dots;
  }

  bool cantRepair;
  String cantRepairExplanation;
  String cantRepairFromStage;
  String cantRepairToStage;
  List<DeviceComplaint> complaints = [];
  List<PartIssue> issuedParts = [];
  List<PartIssue> plannedSpares = [];
  List<PartIssue> billingParts = [];
  List<PartIssue> issuedConsumables = [];
  List<SpareRequest> spareRequests = [];
  String note = '';
  bool spare = false;
  bool consumable = false;
  String rackId = '';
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
  var _billReload = 0;
  String? _loadError;
  var _customer = '';
  var _phone = '';
  var _branch = '';
  var _branchId = '';
  var _received = '';
  var _ready = '';
  var _advance = '0';
  var _entryNotes = '';
  var _entryStatusCode = '';
  var _entryCancelled = false;
  var _loadedEntryId = '';
  List<String> _activeDeviceIds = [];
  List<ServiceBill> _entryBills = [];
  List<ActivityEvent> _events = [];
  var _reveal = false;
  var _photoBusy = false;
  var _pickingPhoto = false;
  final _photoCache = <String, Uint8List>{};
  final _localPhotos = <IntakePickedPhoto>[];
  List<StorageRack> _rackOptions = [];
  var _rackChoiceId = '';
  var _rackChoiceName = '';
  var _savingRack = false;
  final _rackShelf = TextEditingController();

  _CardDevice get _device => _pieces[_index];

  @override
  void initState() {
    super.initState();
    if (widget.fresh) {
      _advance = '0';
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
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadEntry();
      await _recoverLostIntakePhotos();
    });
  }

  @override
  void dispose() {
    _rackShelf.dispose();
    if (!_pickingPhoto) {
      IntakePhotoSession.clear();
    }
    super.dispose();
  }

  Future<void> _holdPhotoPick() async {
    if (mounted) {
      setState(() => _pickingPhoto = true);
    } else {
      _pickingPhoto = true;
    }
  }

  Future<void> _releasePhotoPick() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) {
      _pickingPhoto = false;
      return;
    }
    setState(() => _pickingPhoto = false);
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
        return (repair < 0 ? 2 : repair).clamp(0, rail.length - 1);
      }
      final byId = rail.indexWhere(
        (item) => item.id == workflow?.currentStageId,
      );
      if (byId >= 0) return byId;
      final byType = rail.indexWhere((item) => item.type == type);
      if (byType >= 0) return byType;
    }
    final fallback = _fallbackStageIndex(stage);
    if (rail.isNotEmpty) return fallback.clamp(0, rail.length - 1);
    return fallback;
  }

  int _fallbackStageIndex(DeviceStage stage) {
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
      final workflow = await context.read<ErpRepository>().itemWorkflow(
            deviceId,
          );
      if (!mounted) return;
      final rail = [
        for (final stage in workflow.stages)
          if (stage.type != 'SPARE_REQUEST') stage.name,
      ];
      setState(() {
        _workflow = workflow;
        if (rail.isNotEmpty) _stages = rail;
        final closed = deviceStatusClosed(workflow.status) ||
            deviceStatusClosed(workflow.currentStageType) ||
            deviceStatusClosed(workflow.currentStageName);
        _device.reached = closed
            ? _stages.length - 1
            : _stageIndex(
                stageFrom(workflow.currentStageType),
                workflow: workflow,
              );
        _device.view = _device.reached;
        if (closed) {
          for (final piece in _pieces) {
            if (piece.deviceId == deviceId) {
              piece.reached = _device.reached;
              piece.view = _device.reached;
            }
          }
        }
        final workflowStatus = workflow.status.toUpperCase();
        if (workflowStatus.contains('CANT_REPAIR') ||
            workflowStatus.contains('CANNOT_REPAIR')) {
          _device.cantRepair = true;
        }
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
    final condition = action.condition.toUpperCase();
    if (_spareApprovalLocked &&
        (condition == 'RESOLVED' ||
            condition == 'TO_QC' ||
            condition == 'REPAIRED' ||
            condition == 'CANT_RESOLVE')) {
      nexToast(
        context,
        'Resolve pending spare requests before moving to Quality Check.',
      );
      return;
    }
    final repo = context.read<ErpRepository>();
    setState(() => _acting = true);
    try {
      switch (action.condition) {
        case 'REJECT':
          final reason = await _askReason('Reject assignment');
          if (reason == null) return;
          await repo.advanceTransition(
            deviceId,
            action.transitionId,
            note: reason,
          );
          break;
        case 'ASSIGN':
          await _pickTechnician();
          break;
        case 'REQUEST_SPARE':
          await _openPage(
            PartsChargesPage(
              deviceId: deviceId,
              title: _device.name,
              branchId: _branchId,
            ),
          );
          break;
        case 'REQUEST_COMPLAINT_APPROVAL':
          await _openPage(
            RequestComplaintPage(
              deviceId: deviceId,
              title: _device.name,
              complaint: _device.complaint,
            ),
          );
          break;
        case 'CANT_RESOLVE':
          final cantRepair = await _askRequiredReason(
            title: '',
            message: '',
            hint: '',
          );
          if (cantRepair == null) return;
          await repo.advanceTransition(
            deviceId,
            action.transitionId,
            note: cantRepair,
          );
          break;
        case 'RESOLVED':
        case 'TO_QC':
        case 'REPAIRED':
          if (!await _sendRepairForward(action)) return;
          break;
        case 'REASSIGN':
          if (!await _reassignWithReason(action)) return;
          break;
        case 'HANDOFF':
          if (!await _handToNextTechnician(action)) return;
          break;
        case 'PASS':
        case 'QC_PASS':
          await _openPage(_qcChecklist());
          break;
        case 'FAIL':
        case 'QC_FAIL':
          final sendBack = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Text('Send back to repair'),
              content: const Text('Back to Repair. Continue?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Not yet'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Yes'),
                ),
              ],
            ),
          );
          if (sendBack != true) return;
          await repo.advanceTransition(deviceId, action.transitionId);
          break;
        default:
          if (_workflow?.currentStageType == 'ASSIGN' &&
              (_device.technician.isEmpty ||
                  _device.technician == 'Not assigned')) {
            await _pickTechnician();
            return;
          }
          if (_sendsToQualityCheck(action)) {
            if (!await _sendRepairForward(action)) return;
            break;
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
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _SimpleReasonDialog(title: title),
    );
    if (reason == null || reason.isEmpty) return null;
    return reason;
  }

  WorkflowAction? get _reassignAction => _actionByCondition(const ['REASSIGN']);

  WorkflowAction? get _handoffAction => _actionByCondition(const ['HANDOFF']);

  WorkflowAction? get _cantRepairAction =>
      _actionByCondition(const ['CANT_RESOLVE']);

  List<SpareRequest> get _pendingSpareRequests => [
        for (final request in _device.spareRequests)
          if (request.status == SpareRequestStatus.pending) request,
      ];

  bool get _spareApprovalLocked => _pendingSpareRequests.isNotEmpty;

  WorkflowAction? get _qualityCheckAction =>
      _actionByCondition(const ['RESOLVED', 'TO_QC', 'REPAIRED']);

  WorkflowAction? _actionByCondition(List<String> conditions) {
    for (final action in _workflow?.actions ?? const <WorkflowAction>[]) {
      if (conditions.contains(action.condition.toUpperCase())) return action;
    }
    return null;
  }

  List<DeviceComplaint> get _unresolvedComplaints => [
        for (final complaint in _device.complaints)
          if (!complaint.resolved) complaint,
      ];

  Future<String?> _askRequiredReason({
    required String title,
    required String message,
    required String hint,
  }) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) =>
          _RequiredReasonDialog(title: title, message: message, hint: hint),
    );
    if (reason == null || reason.isEmpty) return null;
    return reason;
  }

  Future<String?> _askOptionalHandoffNote() {
    return showDialog<String>(
      context: context,
      builder: (_) => const _HandoffNoteDialog(),
    );
  }

  Future<bool> _reassignWithReason(WorkflowAction action) async {
    final reason = await _askRequiredReason(
      title: 'Hand to another technician',
      message:
          'Record the reason — this note is required and is kept on the device.',
      hint:
          'Reason (e.g. needs a specialist, board-level damage, part discontinued)…',
    );
    if (reason == null || !mounted) return false;
    await context.read<ErpRepository>().advanceTransition(
          _device.deviceId,
          action.transitionId,
          note: reason,
        );
    return true;
  }

  Future<bool> _handToNextTechnician(WorkflowAction action) async {
    final note = await _askOptionalHandoffNote();
    if (note == null || !mounted) return false;
    return _advanceAfterRepairGates(action, note: note);
  }

  Future<bool> _sendRepairForward(WorkflowAction action) async {
    final unresolved = _unresolvedComplaints;
    if (unresolved.isNotEmpty) {
      final choice = await _askUnresolvedComplaintNotes(unresolved);
      if (choice == null || !mounted) return false;
      await context.read<ErpRepository>().saveComplaintNotes(_device.deviceId, [
        for (final complaint in unresolved)
          (id: complaint.id, note: choice.notes[complaint.id] ?? ''),
      ]);
      if (!mounted) return false;
      if (choice.handoff) {
        final handoff = _handoffAction;
        if (handoff == null) {
          nexToast(context, 'Hand to next technician is not available.');
          return false;
        }
        return _advanceAfterRepairGates(handoff);
      }
    }
    return _advanceAfterRepairGates(action);
  }

  Future<({bool handoff, Map<String, String> notes})?>
      _askUnresolvedComplaintNotes(List<DeviceComplaint> unresolved) {
    return showDialog<({bool handoff, Map<String, String> notes})>(
      context: context,
      builder: (_) => _UnresolvedNotesDialog(
        unresolved: unresolved,
        canHandoff: _handoffAction != null,
      ),
    );
  }

  Future<bool> _advanceAfterRepairGates(
    WorkflowAction action, {
    String? note,
  }) async {
    if (!await _returnUnusedSparesIfNeeded()) return false;
    if (!mounted) return false;
    if (!await confirmConsumablesBeforeQc(
      context,
      deviceId: _device.deviceId,
    )) {
      return false;
    }
    if (!mounted) return false;
    await context.read<ErpRepository>().advanceTransition(
          _device.deviceId,
          action.transitionId,
          note: note,
        );
    return true;
  }

  Future<bool> _returnUnusedSparesIfNeeded() async {
    final unused = [
      for (final spare in _device.issuedParts)
        if (spare.unused > 0 && spare.id.isNotEmpty) spare,
    ];
    if (unused.isEmpty) {
      try {
        final loaded = await context.read<ErpRepository>().itemIssuedSpares(
              _device.deviceId,
            );
        unused.addAll([
          for (final spare in loaded)
            if (spare.unused > 0 && spare.id.isNotEmpty) spare,
        ]);
      } catch (_) {}
    }
    if (unused.isEmpty || !mounted) return unused.isEmpty;
    final selected = <String>{};
    final qty = {for (final spare in unused) spare.id: spare.unused};
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Text('Return unused spares'),
              content: SizedBox(
                width: NexLayout.dialogWidth(context),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select any spare that was issued but not used. It will be removed from this repair and returned to its original stock batch.',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final spare in unused)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: selected.contains(spare.id),
                          title: Text(spare.productName),
                          subtitle: Text('Issued ${spare.unused}'),
                          onChanged: (checked) {
                            setDialog(() {
                              if (checked == true) {
                                selected.add(spare.id);
                              } else {
                                selected.remove(spare.id);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Continue'),
                ),
                TextButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Return selected and continue'),
                ),
              ],
            );
          },
        );
      },
    );
    if (proceed == null || !mounted) return false;
    if (proceed) return true;
    await context.read<ErpRepository>().returnUnusedSpares(_device.deviceId, [
      for (final spare in unused)
        if (selected.contains(spare.id))
          {'spareId': spare.id, 'quantity': qty[spare.id] ?? spare.unused},
    ]);
    return true;
  }

  Future<void> _cancelSpareRequest(SpareRequest request) async {
    try {
      await context.read<ErpRepository>().cancelSpare(request.id);
      if (!mounted) return;
      nexToast(context, 'Spare request cancelled.');
      await _loadEntry();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _requestPlannedSpare(PartIssue spare) async {
    try {
      await context.read<ErpRepository>().requestPlannedSpare(spare.id);
      if (!mounted) return;
      nexToast(context, 'Spare requested.');
      await _loadEntry();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _deletePlannedSpare(PartIssue spare) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete suggested spare?'),
        content: Text(
          '${spare.productName} will be removed from this repair suggestion.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<ErpRepository>().deletePlannedSpare(spare.id);
      if (!mounted) return;
      await _loadEntry();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  bool _isHandoffAction(WorkflowAction action) {
    final condition = action.condition.toUpperCase();
    if (condition == 'HANDOFF' || condition == 'REASSIGN') return true;
    final label = action.label.toLowerCase();
    return label.contains('hand to another technician') ||
        label.contains('hand to next technician');
  }

  bool _sendsToQualityCheck(WorkflowAction action) {
    final condition = action.condition.toUpperCase();
    if (condition == 'RESOLVED' ||
        condition == 'TO_QC' ||
        condition == 'REPAIRED') return true;
    if (action.toStageType.toUpperCase() == 'QC') return true;
    return _actionLabel(action) == 'Send to Quality Check';
  }

  Future<void> _loadEntry() async {
    try {
      final repo = context.read<ErpRepository>();
      final detail = await repo.resolveEntry(
        id: widget.entryId,
        serviceNo: widget.code,
      );
      if (!mounted) return;
      final entryId =
          detail.entry.id.isNotEmpty ? detail.entry.id : widget.entryId;
      final billable = <EntryBillable>[];
      final bills = <ServiceBill>[];
      final events = <ActivityEvent>[];
      var advanceCollected = 0.0;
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
          advanceCollected = (await repo.entryAdvanceLedger(entryId)).collected;
        } catch (_) {}
      }
      events.addAll(detail.activities);
      for (final item in detail.devices) {
        events.addAll(item.device.activity);
      }
      final partsByDevice = <String, List<PartIssue>>{};
      final plannedByDevice = <String, List<PartIssue>>{};
      final billingPartsByDevice = <String, List<PartIssue>>{};
      final consumablesByDevice = <String, List<PartIssue>>{};
      final requestsByDevice = <String, List<SpareRequest>>{};
      final notesByDevice = <String, String>{};
      for (final item in detail.devices) {
        if (item.device.id.isEmpty) continue;
        partsByDevice[item.device.id] = [...item.parts];
        plannedByDevice[item.device.id] = [];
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
            : item.device.notes
                .map((note) => note.text.trim())
                .where((text) => text.isNotEmpty)
                .join('\n');
        notesByDevice[item.device.id] = saved;
        try {
          final activity = await repo.itemActivity(item.device.id);
          applyCantRepairActivity(item.device, activity);
          for (final event in activity) {
            events.add(
              ActivityEvent(
                id: event.id,
                title: event.title,
                detail: event.detail,
                actor: event.actor,
                at: event.at,
                deviceId: event.deviceId ?? item.device.id,
                outcome: event.outcome,
                fromStageName: event.fromStageName,
                toStageName: event.toStageName,
              ),
            );
          }
        } catch (_) {}
        try {
          partsByDevice[item.device.id] = await repo.itemIssuedSpares(
            item.device.id,
          );
        } catch (_) {
          if (partsByDevice[item.device.id]!.isEmpty) {
            try {
              partsByDevice[item.device.id] = await repo.itemParts(
                item.device.id,
              );
            } catch (_) {}
          }
        }
        try {
          plannedByDevice[item.device.id] = await repo.itemPlannedSpares(
            item.device.id,
          );
        } catch (_) {}
        try {
          requestsByDevice[item.device.id] = await repo.itemSpareRequests(
            item.device.id,
          );
        } catch (_) {
          try {
            requestsByDevice[item.device.id] = [
              for (final request in await repo.spareRequests())
                if (request.deviceId == item.device.id) request,
            ];
          } catch (_) {}
        }
        if (notesByDevice[item.device.id]!.isEmpty) {
          try {
            notesByDevice[item.device.id] = await repo.itemWorkNote(
              item.device.id,
            );
          } catch (_) {}
        }
        try {
          final loaded = await repo.itemConsumables(item.device.id);
          if (loaded.isNotEmpty) {
            consumablesByDevice[item.device.id] = loaded;
          }
        } catch (_) {}
        try {
          billingPartsByDevice[item.device.id] = await repo.itemIssuedSpares(
            item.device.id,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _loadedEntryId = entryId;
        _entryBills = bills;
        _advance = advanceCollected.toStringAsFixed(
          advanceCollected.truncateToDouble() == advanceCollected ? 0 : 2,
        );
        _entryNotes = detail.entry.notes;
        _entryStatusCode = detail.statusCode;
        _entryCancelled = detail.entry.cancelled;
        _activeDeviceIds = [
          for (final item in detail.devices)
            if (item.device.stage != DeviceStage.cancelled &&
                item.device.id.isNotEmpty)
              item.device.id,
        ];
        _events = events;
        _customer = detail.customer.name;
        _phone = detail.customer.phone;
        _branch = detail.branch.name;
        _branchId = detail.entry.branchId.isNotEmpty
            ? detail.entry.branchId
            : detail.branch.id;
        _received = formatDate(detail.entry.receivedAt);
        _ready = detail.entry.estimatedReady == null
            ? ''
            : formatDate(detail.entry.estimatedReady!);
        _billed = detail.devices.isNotEmpty &&
            detail.devices.every(
              (item) => item.device.stage == DeviceStage.completed,
            );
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
              securityType: item.device.securityType,
              securityValue: item.device.securityValue,
              photos: [
                for (final photo in item.device.photos)
                  if (photo.id.isNotEmpty) photo,
              ],
              checked: item.device.complaints.isNotEmpty &&
                  item.device.complaints.every(
                    (complaint) => complaint.resolved,
                  ),
              cantRepair: item.device.cantRepair,
              cantRepairExplanation: item.device.cantRepairExplanation,
              cantRepairFromStage: item.device.cantRepairFromStage,
              cantRepairToStage: item.device.cantRepairToStage,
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
                rackName: item.rackName ?? '',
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
              ..plannedSpares = plannedByDevice[item.device.id] ?? const []
              ..billingParts = billingPartsByDevice[item.device.id] ?? const []
              ..issuedConsumables =
                  consumablesByDevice[item.device.id] ?? item.consumables
              ..spareRequests = requestsByDevice[item.device.id] ?? const []
              ..note = notesByDevice[item.device.id] ?? ''
              ..rackId = (item.device.rackId ?? '').trim()
              ..rack = (item.rackName ?? '').trim().isEmpty
                  ? 'Not placed'
                  : item.rackName!.trim()
              ..shelf = (item.device.shelf ?? '').trim().isEmpty
                  ? '—'
                  : item.device.shelf!.trim(),
        ];
        _reveal = false;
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
      await _loadRackOptions();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$error';
      });
    }
  }

  String get _status {
    if (_billed) return 'Closed';
    final working = _pieces.any((piece) => piece.reached < 4);
    if (working) {
      final stage =
          _pieces.map((piece) => piece.reached).reduce((a, b) => a > b ? a : b);
      return stage >= 2 ? 'In progress' : 'Open';
    }
    return 'Ready';
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  double _listedAmount(
    DeviceContext item,
    List<EntryBillable> rows, {
    required bool parts,
  }) {
    final fromCharges = item.device.charges
        .where(
          (charge) => parts
              ? charge.kind == ChargeKind.part ||
                  charge.kind == ChargeKind.consumable
              : charge.kind != ChargeKind.part &&
                  charge.kind != ChargeKind.consumable,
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
      final planned = _device.plannedSpares.any(
        (spare) =>
            spare.id == part.id ||
            (spare.productId.isNotEmpty && spare.productId == part.productId),
      );
      if (planned) continue;
      final name = part.productName.trim();
      if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
      rows.add((
        name: name,
        qty: part.qtyIssued <= 0 ? 1 : part.qtyIssued,
        price: part.unitPrice,
      ));
    }
    for (final bill in _entryBills) {
      for (final line in bill.lines) {
        if (line.kind != ChargeKind.part || !_lineOnDevice(bill, line))
          continue;
        final name = line.label.trim();
        if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
        rows.add((
          name: name,
          qty: line.qty <= 0 ? 1 : line.qty,
          price: line.unitPrice,
        ));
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
      rows.add((
        name: name,
        qty: part.qtyIssued <= 0 ? 1 : part.qtyIssued,
        price: part.unitPrice,
      ));
    }
    for (final bill in _entryBills) {
      for (final line in bill.lines) {
        if (line.kind != ChargeKind.consumable || !_lineOnDevice(bill, line))
          continue;
        final name = line.label.trim();
        if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
        rows.add((
          name: name,
          qty: line.qty <= 0 ? 1 : line.qty,
          price: line.unitPrice,
        ));
      }
    }
    return rows;
  }

  bool _lineOnDevice(ServiceBill bill, BillLine line) {
    if (line.itemId.isNotEmpty) return line.itemId == _device.deviceId;
    if (bill.deviceIds.isNotEmpty)
      return bill.deviceIds.contains(_device.deviceId);
    if (line.deviceLabel.isNotEmpty && _device.name.isNotEmpty)
      return line.deviceLabel == _device.name;
    return _pieces.length <= 1;
  }

  bool get _hasAdvance => (double.tryParse(_advance) ?? 0) > 0;

  bool get _allBilled {
    if (_activeDeviceIds.isEmpty) return false;
    return _activeDeviceIds.every(
      (id) => _entryBills.any(
        (bill) =>
            bill.lines.any((line) => line.itemId == id) ||
            bill.deviceIds.contains(id),
      ),
    );
  }

  bool get _advanceEditable {
    if (_entryCancelled) return false;
    final code = _entryStatusCode.toUpperCase();
    return code != 'CANCELLED' && code != 'CLOSED';
  }

  Future<void> _openAdvance() async {
    final entryId = _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId;
    if (entryId.isEmpty) {
      nexToast(context, 'Save the service entry first.');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _CustomerAdvanceSheet(
        entryId: entryId,
        branchId: _branchId,
        editable: _advanceEditable,
        allBilled: _allBilled,
      ),
    );
    if (!mounted) return;
    await _loadEntry();
  }

  void _show(int stage) {
    if (_skippedStage(stage) || stage > _device.reached) return;
    setState(() => _device.view = stage);
  }

  List<WorkflowStage> get _railStages => [
        for (final stage in _workflow?.stages ?? const <WorkflowStage>[])
          if (stage.type != 'SPARE_REQUEST') stage,
      ];

  bool _skippedStage(int index) {
    if (!_device.cantRepair) return false;
    final rail = _railStages;
    if (rail.isEmpty) return index == 3 || index == 4;
    if (index < 0 || index >= rail.length) return false;
    final from = rail.indexWhere(
      (stage) =>
          stage.name == _device.cantRepairFromStage ||
          (stage.type == 'WORK' && _device.cantRepairFromStage.isEmpty),
    );
    final to = rail.indexWhere(
      (stage) =>
          stage.name == _device.cantRepairToStage ||
          (stage.type == 'DELIVERY' && _device.cantRepairToStage.isEmpty),
    );
    if (from >= 0 && to > from) return index > from && index < to;
    final work = rail.indexWhere((stage) => stage.type == 'WORK');
    final delivery = rail.indexWhere((stage) => stage.type == 'DELIVERY');
    if (work < 0 || delivery <= work) {
      final type = rail[index].type.toUpperCase();
      return type == 'QC' || type == 'RACK';
    }
    return index > work && index < delivery;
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
                AssignDevice(
                  id: piece.deviceId,
                  title: piece.name,
                  subtitle: piece.complaint,
                ),
          ],
        ),
      ),
    );
    if (!mounted || name == null) return;
    await _loadEntry();
  }

  QcChecklistPage _qcChecklist() {
    return QcChecklistPage(
      deviceId: _device.deviceId,
      entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
      serviceNo: widget.code,
      title: _device.name,
      subtitle: _device.complaint,
      fromJobOverview: true,
      flowLabels: _stages,
      flowTypes: [for (final stage in _railStages) stage.type],
      flowView: _device.view,
      flowReached: _device.reached,
    );
  }

  Future<void> _openPage(Widget page) {
    return Navigator.of(
      context,
      rootNavigator: true,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final tone = _status == 'Ready' || _status == 'Closed'
        ? NexTone.green
        : NexTone.blue;
    final footer = _loading || _loadError != null ? null : _footer();
    return PopScope(
      canPop: !_pickingPhoto,
      child: NexScaffold(
        background: const Color(0xFFEEF2F7),
        onRefresh: () async {
          await _loadEntry();
          if (mounted) setState(() => _billReload++);
        },
        titleWidget: Row(
          children: [
            Flexible(
              child: Text(
                widget.code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            NexPill(_status, tone: tone),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Print entry',
            onPressed: () => nexOpenFull(
              context,
              EntryPrintPage(
                entryId:
                    _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                code: widget.code,
              ),
            ),
            icon: const Icon(Icons.print_outlined),
          ),
          IconButton(
            tooltip: 'Print sticker',
            onPressed: () => nexOpenFull(
              context,
              EntryPrintPage(
                entryId:
                    _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                code: widget.code,
                sticker: true,
              ),
            ),
            icon: const Icon(Icons.sell_outlined),
          ),
          IconButton(onPressed: _more, icon: const Icon(Icons.more_horiz)),
        ],
        padding: EdgeInsets.fromLTRB(14, 4, 14, footer == null ? 18 : 0),
        footer: footer,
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
                : _flow(),
      ),
    );
  }

  Widget _flow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 12),
        _actions(),
        if (_device.cantRepair) ...[
          const SizedBox(height: 12),
          _cantRepairBanner(),
        ],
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
        const SizedBox(height: 12),
        _activity(),
      ],
    );
  }

  String _stageName(int reached) {
    if (_stages.isEmpty) return '';
    return _stages[reached.clamp(0, _stages.length - 1)];
  }

  void _more() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD6DEEA),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.print_outlined),
              title: const Text('Print entry'),
              onTap: () {
                Navigator.pop(sheetContext);
                nexOpenFull(
                  context,
                  EntryPrintPage(
                    entryId: _loadedEntryId.isEmpty
                        ? widget.entryId
                        : _loadedEntryId,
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
    final initial =
        _customer.trim().isEmpty ? '?' : _customer.trim()[0].toUpperCase();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1E293B),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE2185A), Color(0xFFB01048)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _customer,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      _phone,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: const Color(0xFFFFF1F4),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => nexToast(context, 'Calling $_customer'),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.phone,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Meta(Icons.storefront_outlined, 'Branch', _branch),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Meta(
                  Icons.calendar_today_outlined,
                  'Received',
                  _received,
                ),
              ),
              const SizedBox(width: 8),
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
        if (!_allBilled)
          _chip(
            _hasAdvance
                ? 'Advance · ${_money(double.tryParse(_advance) ?? 0)}'
                : 'Advance',
            Icons.payments_outlined,
            _openAdvance,
          ),
        if (open)
          _chip(
            'Assign technicians',
            Icons.person_add_alt_1_outlined,
            _pickTechnician,
          ),
        if (!open ||
            _pieces.any(
              (piece) =>
                  piece.cantRepair || piece.reached >= _stages.length - 1,
            ))
          _chip(
            'Manage warranty',
            Icons.shield_outlined,
            () => nexOpenFull(
              context,
              WarrantyPage(
                deviceId: _device.deviceId,
                entryId:
                    _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
                serviceNo: widget.code,
                title: _device.name,
                complaint: _device.complaint,
                sourceIds: [
                  for (final complaint in _device.complaints)
                    if (complaint.id.isNotEmpty) complaint.id,
                ],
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
                entryId:
                    _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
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
                  _syncRackChoice();
                });
                _loadWorkflow();
                _loadRackOptions();
              },
              color: _index == i ? const Color(0xFFFFF1F4) : Colors.white,
              borderColor:
                  _index == i ? AppColors.primary : const Color(0xFFE2E8F0),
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
                          '${_pieces[i].complaint} · ${_stageName(_pieces[i].reached)}',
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

  Widget _cantRepairBanner() {
    final reason = _device.cantRepairExplanation.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x14EF4444),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x66EF4444)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cancel_outlined, size: 20, color: Color(0xFFEF4444)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Could not be repaired',
                  style: TextStyle(
                    color: Color(0xFFDC2626),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    reason,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rail() {
    return NexWorkflowRail(
      labels: _stages,
      types: [for (final stage in _railStages) stage.type],
      view: _device.view,
      reached: _device.reached,
      skipped: _skippedStage,
      onSelect: _show,
    );
  }

  Widget _panel() {
    final rail = [
      for (final stage in _workflow?.stages ?? const <WorkflowStage>[])
        if (stage.type != 'SPARE_REQUEST') stage,
    ];
    final type = (_device.view >= 0 && _device.view < rail.length)
        ? rail[_device.view].type
        : '';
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
      borderColor: const Color(0xFFE2E8F0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service Entry',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          const Text(
            'The device intake details recorded at check-in.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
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
                  _device.hasLock
                      ? (_reveal
                          ? _device.lockLabel
                          : '${_device.lockLabel} · ••••')
                      : 'None / open',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (_device.hasLock)
                TextButton(
                  onPressed: () => setState(() => _reveal = !_reveal),
                  child: Text(_reveal ? 'Hide' : 'Reveal'),
                ),
            ],
          ),
          if (_device.hasLock && _reveal) ...[
            const SizedBox(height: 6),
            if (_device.pattern)
              Center(
                child: _PatternLock(
                  value: _device.patternDots,
                  enabled: false,
                  onCompleted: (_) {},
                ),
              )
            else
              Text(
                _device.securityValue,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
          ],
          const SizedBox(height: 6),
          const Text(
            'Device photos',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final photo in _device.photos)
                _IntakePhotoThumb(
                  photoId: photo.id,
                  load: _photoBytes,
                  onTap: () => _previewPhoto(photo.id),
                ),
              for (final photo in _localPhotos)
                InkWell(
                  onTap: () => _previewLocalPhoto(photo),
                  borderRadius: BorderRadius.circular(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      photo.bytes,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: Color(0xFFE8EDF4),
                        child:
                            Icon(Icons.image_outlined, color: AppColors.muted),
                      ),
                    ),
                  ),
                ),
              if (_device.photos.length + _localPhotos.length < 5) ...[
                _IntakePhotoAction(
                  icon: Icons.add,
                  label: _photoBusy ? 'Uploading' : 'Add photos',
                  onTap:
                      _photoBusy ? null : () => _addIntakePhotos(camera: false),
                ),
                _IntakePhotoAction(
                  icon: Icons.photo_camera_outlined,
                  label: 'Camera',
                  onTap:
                      _photoBusy ? null : () => _addIntakePhotos(camera: true),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _assign() {
    final assigned = _device.technician != 'Not assigned';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EDF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Assign Technician',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Choose who will handle this device.',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: assigned
                      ? const Color(0xFFECFDF3)
                      : const Color(0xFFFFF1F4),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      assigned && _device.technician.trim().isNotEmpty
                          ? _device.technician.trim()[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: assigned
                            ? const Color(0xFF15803D)
                            : AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      assigned ? _device.technician : 'Not assigned',
                      style: TextStyle(
                        color: assigned
                            ? const Color(0xFF166534)
                            : AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Current assignment  ·  ${assigned ? _device.technician : 'Not assigned'}',
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _assignChip(
                  'Select technician',
                  filled: true,
                  onPressed: _pickTechnician,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _assignChip(
                  'Change technician',
                  onPressed: _pickTechnician,
                ),
              ),
            ],
          ),
          if (_device.view == _device.reached) ...[
            const SizedBox(height: 8),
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
      await context.read<ErpRepository>().setComplaintResolution(
            _device.deviceId,
            complaint.id,
            next,
            '',
          );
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
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(
              on ? Icons.check_circle : Icons.circle_outlined,
              size: 18,
              color: on ? const Color(0xFF16A34A) : AppColors.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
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
          borderColor: const Color(0xFFE2E8F0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_device.name} · ${_device.kind}',
                style: const TextStyle(
                  fontSize: 15,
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
                    onPressed: editable && _reassignAction != null
                        ? () => _runAction(_reassignAction!)
                        : null,
                    child: const Text('Change'),
                  ),
                ],
              ),
              // const SizedBox(height: 4),
              // const Text(
              //   'Work through the complaints, parts and notes for this device.',
              //   style: TextStyle(color: AppColors.muted, fontSize: 13),
              // ),
              const SizedBox(height: 8),
              NexMenuTile(
                icon: Icons.description_outlined,
                title: 'Job details & history',
                showDivider: false,
                dense: true,
                flow: true,
                onTap: _showJobHistory,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexCard(
          color: AppColors.soft,
          borderColor: const Color(0xFFF3B4C8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Complaints',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 4),
              NexMenuTile(
                icon: Icons.playlist_add_check,
                title: 'Repair checklist',
                dense: true,
                flow: true,
                subtitle: _device.complaints.isEmpty
                    ? (_device.checked ? '1 of 1 complete' : '0 of 1 complete')
                    : '${_device.complaints.where((complaint) => complaint.resolved).length} of ${_device.complaints.length} complete',
                trailing: const SizedBox.shrink(),
              ),
              NexMenuTile(
                icon: Icons.add_comment_outlined,
                title: 'Request complaint',
                dense: true,
                flow: true,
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
              const SizedBox(height: 4),
              if (_device.complaints.isEmpty)
                _complaintCheck(
                  _device.complaint.isEmpty ? 'Complaint' : _device.complaint,
                  _device.checked,
                  editable
                      ? () => setState(() => _device.checked = !_device.checked)
                      : () {},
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
          borderColor: const Color(0xFFE2E8F0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Spares',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: !editable
                        ? null
                        : () async {
                            await _openPage(
                              PartsChargesPage(
                                deviceId: _device.deviceId,
                                title: _device.name,
                                branchId: _branchId,
                              ),
                            );
                            if (!mounted) return;
                            await _loadEntry();
                          },
                    child: const Text('Request spare'),
                  ),
                ],
              ),
              if (_device.plannedSpares.isNotEmpty) ...[
                const Text(
                  'Suggested at service entry',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final spare in _device.plannedSpares)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${spare.productName} × ${spare.qtyIssued <= 0 ? 1 : spare.qtyIssued}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              _money(
                                spare.unitPrice *
                                    (spare.qtyIssued <= 0
                                        ? 1
                                        : spare.qtyIssued),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            TextButton(
                              onPressed: !editable || spare.id.isEmpty
                                  ? null
                                  : () => _requestPlannedSpare(spare),
                              child: const Text('Request'),
                            ),
                            TextButton(
                              onPressed: !editable || spare.id.isEmpty
                                  ? null
                                  : () => _deletePlannedSpare(spare),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
              if (_deviceSpares.isEmpty)
                const Text('No spares recorded.')
              else
                for (final spare in _deviceSpares)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            spare.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text('${spare.qty} × ${_money(spare.price)}'),
                      ],
                    ),
                  ),
              for (final request in _device.spareRequests)
                if (request.status != SpareRequestStatus.cancelled)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            request.productName,
                            if (request.unitPrice > 0)
                              _money(request.unitPrice),
                            '× ${request.qty <= 0 ? 1 : request.qty}',
                          ].join(' · '),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            NexPill(
                              spareStatusLabel(request.status),
                              tone:
                                  request.status == SpareRequestStatus.fulfilled
                                      ? NexTone.green
                                      : request.status ==
                                              SpareRequestStatus.rejected
                                          ? NexTone.red
                                          : NexTone.amber,
                            ),
                            const Spacer(),
                            if (request.status == SpareRequestStatus.pending &&
                                request.id.isNotEmpty)
                              TextButton(
                                onPressed: !editable
                                    ? null
                                    : () => _cancelSpareRequest(request),
                                child: const Text('Cancel'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NexCard(
          borderColor: const Color(0xFFE2E8F0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Consumables',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: !editable
                        ? null
                        : () async {
                            await _openPage(
                              PartsChargesPage(
                                deviceId: _device.deviceId,
                                title: _device.name,
                                branchId: _branchId,
                              ),
                            );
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
                        Expanded(
                          child: Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text('${item.qty} × ${_money(item.price)}'),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        // const SizedBox(height: 8),
        // NexCard(
        //   borderColor: const Color(0xFFE2E8F0),
        //   child: Column(
        //     crossAxisAlignment: CrossAxisAlignment.start,
        //     children: [
        //       const Text(
        //         'Notes',
        //         style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        //       ),
        //       const SizedBox(height: 4),
        //       Text(
        //         _entryNotes.trim().isEmpty ? 'No notes.' : _entryNotes.trim(),
        //       ),
        //     ],
        //   ),
        // ),
        const SizedBox(height: 8),
        NexCard(
          borderColor: const Color(0xFFE2E8F0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Technician notes',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(_device.note.isEmpty ? 'No notes yet.' : _device.note),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: !editable
                      ? null
                      : () async {
                          await _openPage(
                            RepairNotesPage(
                              deviceId: _device.deviceId,
                              title: _device.name,
                            ),
                          );
                          if (!mounted) return;
                          await _loadEntry();
                        },
                  child: const Text('Add note'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _qc() {
    return NexCard(
      borderColor: const Color(0xFFE2E8F0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quality Check',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          const Text(
            'Verify the repair and ensure the device is working as expected.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          NexMenuTile(
            icon: Icons.fact_check_outlined,
            title: 'Open QC checklist',
            subtitle: 'Complete the configured quality checks',
            showDivider: false,
            dense: true,
            flow: true,
            onTap: () async {
              await _openPage(_qcChecklist());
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

  bool get _canEditRack {
    final allowed =
        context.read<SessionViewModel>().user?.can(Perm.rackUpdate) ?? false;
    final atRack =
        (_workflow?.currentStageType ?? '').toUpperCase() == 'RACK' ||
            _device.reached ==
                _stageIndex(DeviceStage.readyRack, workflow: _workflow);
    return allowed && atRack && _device.view == _device.reached;
  }

  String get _thisJobRackLabel {
    final name = _device.rack.trim();
    if (name.isEmpty || name == 'Not placed') return 'Not placed';
    return name;
  }

  String get _thisJobShelfLabel {
    final shelf = _device.shelf.trim();
    if (shelf.isEmpty || shelf == '—') return '—';
    return shelf;
  }

  Future<void> _loadRackOptions() async {
    _syncRackChoice();
    if (_branchId.trim().isEmpty) return;
    try {
      final racks = await context.read<ErpRepository>().racks(
            branchId: _branchId,
          );
      if (!mounted) return;
      final currentId = _device.rackId.trim();
      setState(() {
        _rackOptions = [
          for (final rack in racks)
            if (rack.isActive &&
                (rack.branchId.isEmpty || rack.branchId == _branchId) &&
                (rack.free > 0 || rack.id == currentId))
              rack,
        ];
        if (currentId.isNotEmpty &&
            _rackOptions.every((rack) => rack.id != currentId)) {
          _rackOptions = [
            StorageRack(
              id: currentId,
              branchId: _branchId,
              name: _thisJobRackLabel == 'Not placed'
                  ? 'Rack'
                  : _thisJobRackLabel,
            ),
            ..._rackOptions,
          ];
        }
        _syncRackChoice();
      });
    } catch (_) {
      if (!mounted) return;
      setState(_syncRackChoice);
    }
  }

  void _syncRackChoice() {
    _rackChoiceId = _device.rackId.trim();
    _rackChoiceName =
        _thisJobRackLabel == 'Not placed' ? '' : _thisJobRackLabel;
    _rackShelf.text = _thisJobShelfLabel == '—' ? '' : _thisJobShelfLabel;
  }

  Future<void> _saveRackLocation() async {
    if (_device.deviceId.isEmpty || _rackChoiceId.trim().isEmpty) {
      nexToast(context, 'Choose a rack location');
      return;
    }
    setState(() => _savingRack = true);
    try {
      await context.read<ErpRepository>().setRack(
            _device.deviceId,
            _rackChoiceId,
            _rackShelf.text,
            branchId: _branchId,
            entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
          );
      if (!mounted) return;
      nexToast(context, 'Rack location saved');
      await _loadEntry();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _savingRack = false);
    }
  }

  void _showJobHistory() {
    final events = _deviceEvents;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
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
                'Job details & history',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.code} · ${_device.name}',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              if (events.isEmpty)
                const Text('No history recorded for this device.')
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.55,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final event in events)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                [
                                  if (event.actor.trim().isNotEmpty)
                                    event.actor,
                                  formatDate(event.at),
                                  if (event.detail.trim().isNotEmpty)
                                    event.detail,
                                ].join(' · '),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _rack() {
    final editable = _canEditRack;
    final rackDirty = _rackChoiceId.trim() != _device.rackId.trim() ||
        _rackShelf.text.trim() !=
            (_thisJobShelfLabel == '—' ? '' : _thisJobShelfLabel);
    return NexCard(
      borderColor: const Color(0xFFE2E8F0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ready / Rack',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          const Text(
            'Store the device where the team can find it.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          const NexInfo(
            'Quality check passed.',
            tone: NexTone.green,
            icon: Icons.check_circle_outline,
          ),
          const SizedBox(height: 10),
          if (editable) ...[
            const Text(
              'Rack location',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 6),
            NexSelect(
              value: _rackChoiceName,
              hint: _rackOptions.isEmpty
                  ? 'No racks configured for this branch'
                  : 'Choose a rack…',
              onTap: () => nexPick(
                context,
                title: 'Rack location',
                options: _rackOptions.isEmpty
                    ? const ['No racks configured for this branch']
                    : [for (final rack in _rackOptions) rack.name],
                onPick: (value) {
                  if (_rackOptions.isEmpty) return;
                  setState(() {
                    for (final rack in _rackOptions) {
                      if (rack.name == value) {
                        _rackChoiceId = rack.id;
                        _rackChoiceName = rack.name;
                      }
                    }
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Shelf (optional)',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _rackShelf,
              maxLength: 80,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'e.g. Middle, Top, Row 2',
                counterText: '',
              ),
            ),
            const SizedBox(height: 8),
            _jobButton(
              'Save rack location',
              onPressed:
                  _savingRack || _rackChoiceId.trim().isEmpty || !rackDirty
                      ? null
                      : _saveRackLocation,
            ),
          ] else ...[
            _pair('Rack location', _thisJobRackLabel),
            _pair('Shelf', _thisJobShelfLabel),
          ],
          const SizedBox(height: 8),
          _pair('Device', _device.name),
          _pair(
            'Accessories',
            _device.accessories.trim().isEmpty ? '—' : _device.accessories,
          ),
          _pair('Condition', 'Repair completed'),
          _pair('Estimated date', _ready),
        ],
      ),
    );
  }

  Widget _bill() {
    return CollectBillView(
      key: ValueKey(_device.deviceId),
      deviceId: _device.deviceId,
      entryId: _loadedEntryId.isEmpty ? widget.entryId : _loadedEntryId,
      serviceNo: widget.code,
      title: _device.name,
      customer: _customer,
      branch: _branch,
      onChanged: _loadEntry,
      reloadToken: _billReload,
    );
  }

  Widget _summary() {
    final summary = _device.summary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Job summary',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 10),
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
            seen.add(
              '${event.id}|${event.title}|${event.at.toIso8601String()}|${event.detail}',
            ))
          event,
    ];
    events.sort((a, b) => b.at.compareTo(a.at));
    return events;
  }

  Widget _activity() {
    final events = _deviceEvents;
    return SizedBox(
      width: double.infinity,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Activity',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              const Text(
                'No activity recorded.',
                style: TextStyle(color: AppColors.muted),
              )
            else
              for (var i = 0; i < events.length; i++) ...[
                Text(
                  events[i].title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${events[i].actor} · ${formatDate(events[i].at)}${events[i].detail.isEmpty ? '' : '\n${events[i].detail}'}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                if (i < events.length - 1) const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  Future<Uint8List?> _photoBytes(String id) async {
    final cached = _photoCache[id];
    if (cached != null) return cached;
    try {
      final bytes = await context.read<ErpRepository>().servicePhoto(id);
      _photoCache[id] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> _previewPhoto(String id) async {
    final bytes = await _photoBytes(id);
    if (!mounted || bytes == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          child: InteractiveViewer(
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text('This image format cannot be previewed.'),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _previewLocalPhoto(IntakePickedPhoto photo) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          child: InteractiveViewer(
            child: Image.memory(
              photo.bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text('This image format cannot be previewed.'),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _recoverLostIntakePhotos() async {
    final session = await IntakePhotoSession.load();
    if (session == null || '${session['screen']}' != 'entry_overview') {
      return;
    }
    if ('${session['entryId']}' != widget.entryId &&
        '${session['code']}' != widget.code) {
      return;
    }
    var photos = await IntakePhotoSession.photosFromSession(session);
    if (photos.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      photos = await IntakePhotoSession.photosFromSession(session);
    }
    if (photos.isEmpty || !mounted) {
      await IntakePhotoSession.clear();
      return;
    }
    await _uploadIntakePhotos(photos);
  }

  Future<void> _uploadIntakePhotos(List<IntakePickedPhoto> photos) async {
    final itemId = _device.deviceId.trim();
    if (itemId.isEmpty) {
      nexToast(context, 'This device is not ready for photos yet.');
      return;
    }
    final remaining = 5 - _device.photos.length;
    if (remaining <= 0) {
      nexToast(context, 'A device can have at most 5 photos.');
      return;
    }
    setState(() {
      _localPhotos
        ..clear()
        ..addAll(photos.take(remaining));
      _photoBusy = true;
    });
    try {
      final repo = context.read<ErpRepository>();
      for (final photo in photos.take(remaining)) {
        await repo.addItemPhoto(
          itemId,
          bytes: photo.bytes,
          filename: photo.name,
          contentType: photo.mimeType,
        );
      }
      if (!mounted) return;
      await _loadEntry();
      if (!mounted) return;
      setState(() => _localPhotos.clear());
      await IntakePhotoSession.clear();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _addIntakePhotos({required bool camera}) async {
    final itemId = _device.deviceId.trim();
    if (itemId.isEmpty) {
      nexToast(context, 'This device is not ready for photos yet.');
      return;
    }
    final remaining = 5 - _device.photos.length - _localPhotos.length;
    if (remaining <= 0) {
      nexToast(context, 'A device can have at most 5 photos.');
      return;
    }
    await _holdPhotoPick();
    await IntakePhotoSession.save({
      'screen': 'entry_overview',
      'entryId': widget.entryId,
      'code': widget.code,
      'photos': [for (final photo in _localPhotos) photo.toJson()],
    });
    List<XFile> picked = const [];
    try {
      picked = await pickIntakeImages(camera: camera, remaining: remaining);
      if (picked.isEmpty) {
        picked = await IntakePhotoSession.takeLostFiles();
      }
    } catch (_) {
      if (!mounted) return;
      nexToast(
        context,
        camera
            ? 'Could not open the camera. Check camera permission.'
            : 'Could not open photos. Check photo permission.',
      );
      return;
    } finally {
      await _releasePhotoPick();
    }
    if (picked.isEmpty || !mounted) return;
    if (picked.length > remaining) {
      nexToast(context, 'A device can have at most 5 photos.');
    }
    final photos = <IntakePickedPhoto>[];
    for (final file in picked.take(remaining)) {
      final photo = await IntakePickedPhoto.fromXFile(file);
      if (photo != null) photos.add(photo);
    }
    if (photos.isEmpty || !mounted) return;
    setState(() {
      _localPhotos
        ..clear()
        ..addAll(photos);
    });
    await IntakePhotoSession.save({
      'screen': 'entry_overview',
      'entryId': widget.entryId,
      'code': widget.code,
      'photos': [for (final photo in photos) photo.toJson()],
    });
    await _uploadIntakePhotos(photos);
  }

  Widget _pair(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _assignChip(
    String label, {
    required VoidCallback onPressed,
    bool filled = false,
  }) {
    return SizedBox(
      height: 34,
      child: filled
          ? FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                backgroundColor: const Color(0xFFF8FAFC),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
    );
  }

  Widget _jobButton(
    String label, {
    VoidCallback? onPressed,
    bool outline = false,
  }) {
    final child = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 15,
        color: outline ? AppColors.ink : Colors.white,
      ),
    );
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: outline
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFD6DEEA), width: 1.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: child,
            )
          : FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: child,
            ),
    );
  }

  Widget? _footer() {
    if (_device.view != _device.reached) {
      final reached = _device.reached.clamp(0, _stages.length - 1);
      return _jobButton(
        'Back to ${_stages[reached]}',
        outline: true,
        onPressed: () => _show(_device.reached),
      );
    }
    final stageType = (_workflow?.currentStageType ?? '').toUpperCase();
    if (_spareApprovalLocked &&
        (stageType == 'WORK' ||
            stageType == 'SPARE_REQUEST' ||
            stageType.isEmpty)) {
      return _lockedSpareFooter();
    }
    if (stageType == 'SPARE_REQUEST') {
      return const NexInfo(
        'Resolve pending spare requests before moving to Quality Check.',
        tone: NexTone.amber,
      );
    }
    if (stageType == 'WORK') return _repairFooter();
    final atQc = stageType == 'QC';
    final actions = [
      for (final action in _workflow?.actions ?? const <WorkflowAction>[])
        if (action.condition != 'REQUEST_SPARE' &&
            action.condition != 'REQUEST_COMPLAINT_APPROVAL' &&
            action.condition != 'APPROVE_COMPLAINT' &&
            action.condition != 'REJECT_COMPLAINT' &&
            !_isHandoffAction(action) &&
            !(atQc &&
                (action.condition == 'PASS' ||
                    action.condition == 'QC_PASS' ||
                    action.condition == 'FAIL' ||
                    action.condition == 'QC_FAIL')))
          action,
    ];
    if (atQc) {
      final pass = _actionByCondition(const ['PASS', 'QC_PASS']);
      final fail = _actionByCondition(const ['FAIL', 'QC_FAIL']);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _jobButton(
            'Pass quality check',
            onPressed: _acting
                ? null
                : () async {
                    await _openPage(_qcChecklist());
                    if (!mounted) return;
                    await _loadEntry();
                  },
          ),
          if (fail != null) ...[
            const SizedBox(height: 8),
            _jobButton(
              'Send back to repair',
              outline: true,
              onPressed: _acting ? null : () => _runAction(fail),
            ),
          ],
          if (pass == null && fail == null)
            _jobButton(
              'Perform quality check',
              onPressed: _acting
                  ? null
                  : () async {
                      await _openPage(_qcChecklist());
                      if (!mounted) return;
                      await _loadEntry();
                    },
            ),
        ],
      );
    }
    if (actions.isNotEmpty) {
      if (actions.length == 1) {
        return _jobButton(
          _actionLabel(actions.first),
          onPressed: _acting ? null : () => _runAction(actions.first),
        );
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final action in actions)
            SizedBox(
              width: actions.length == 2
                  ? (width - 8) / 2
                  : double.infinity,
              child: _jobButton(
                _actionLabel(action),
                outline: action.condition == 'REJECT' ||
                    action.condition == 'FAIL' ||
                    action.condition == 'QC_FAIL' ||
                    action.condition == 'CANT_RESOLVE',
                onPressed: _acting ? null : () => _runAction(action),
              ),
            ),
        ],
          );
        },
      );
    }
    if (_device.reached >= _stages.length - 1 ||
        (_workflow?.currentStageType == 'DELIVERY')) {
      return null;
    }
    return null;
  }

  Widget _lockedSpareFooter() {
    final sendQc = _qualityCheckAction;
    final cantRepair = _cantRepairAction;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NexInfo(
          'Next stage locked until spare approval. Resolve pending spare requests before moving to Quality Check.',
          tone: NexTone.amber,
        ),
        if (sendQc != null) ...[
          const SizedBox(height: 8),
          _jobButton('Send to Quality Check', onPressed: null),
        ],
        if (cantRepair != null) ...[
          const SizedBox(height: 8),
          _jobButton("Can't repair", outline: true, onPressed: null),
        ],
      ],
    );
  }

  Widget? _repairFooter() {
    final sendQc = _qualityCheckAction;
    final handoff = _handoffAction;
    final cantRepair = _cantRepairAction;
    final showHandoff = handoff != null && _unresolvedComplaints.isNotEmpty;
    if (sendQc == null && !showHandoff && cantRepair == null) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sendQc != null)
          _jobButton(
            'Send to Quality Check',
            onPressed: _acting ? null : () => _runAction(sendQc),
          ),
        if (sendQc != null && (showHandoff || cantRepair != null))
          const SizedBox(height: 8),
        if (showHandoff || cantRepair != null)
          Row(
            children: [
              if (showHandoff)
                Expanded(
                  child: _jobButton(
                    'Hand to Next Technician',
                    outline: true,
                    onPressed: _acting ? null : () => _runAction(handoff),
                  ),
                ),
              if (showHandoff && cantRepair != null) const SizedBox(width: 8),
              if (cantRepair != null)
                Expanded(
                  child: _jobButton(
                    "Can't repair",
                    outline: true,
                    onPressed: _acting ? null : () => _runAction(cantRepair),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  String _actionLabel(WorkflowAction action) {
    switch (action.condition) {
      case 'RESOLVED':
        return 'Send to Quality Check';
      case 'CANT_RESOLVE':
        return "Can't repair";
      case 'HANDOFF':
        return 'Hand to Next Technician';
      case 'REASSIGN':
        return 'Hand to another technician';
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
        return action.toStageName.isEmpty
            ? (action.label.isEmpty ? 'Continue' : action.label)
            : 'Continue to ${action.toStageName}';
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
          if (value.isNotEmpty)
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
        ],
      ),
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
      onRefresh: _load,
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
              Flexible(
                child: Text(
                  _branch.isEmpty ? 'Branch' : _branch,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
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
                borderColor:
                    _selected == n ? AppColors.primary : AppColors.line,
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
                              Flexible(
                                child: Text(
                                  _branch.isEmpty ? 'Branch' : _branch,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                    height: 1.25,
                                  ),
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
        !label.toLowerCase().contains('no')) return 'CREDIT';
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
      onRefresh: _loadLookups,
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
  var _account = 'Select cash or bank';
  var _accountId = '';
  List<({String id, String name})> _accounts = [];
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
      Customer? selected;
      if ((widget.customerId ?? '').isNotEmpty) {
        try {
          selected = await repo.customerById(widget.customerId!);
        } catch (_) {}
      }
      if (!mounted) return;
      var branchId = _branchId;
      var branchName = _branch;
      if ((widget.branchId ?? '').isNotEmpty) {
        final match = branches.cast<Branch?>().firstWhere(
              (branch) => branch?.id == widget.branchId,
              orElse: () => null,
            );
        if (match != null) {
          branchName = match.name;
          branchId = match.id;
        }
      }
      if (branchId.isEmpty && branches.isNotEmpty) {
        branchName = branches.first.name;
        branchId = branches.first.id;
      }
      final accounts = await repo.paymentMethods(branchId: branchId);
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _accounts = accounts;
        _branch = branchName;
        _branchId = branchId;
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

  Future<void> _reloadAccounts() async {
    try {
      final accounts = await context.read<ErpRepository>().paymentMethods(
            branchId: _branchId,
          );
      if (!mounted) return;
      setState(() => _accounts = accounts);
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
        accountId: _account.startsWith('Select') ? '' : _accountId,
        copies: 1,
        warranty: false,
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
      body: NexResponsiveBody(
        child: NexRefresh(
        onRefresh: _loadLookups,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: NexLayout.pagePadding(context, top: 2, bottom: 16),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final bookings = InkWell(
                  onTap: () =>
                      nexOpenFull(context, const ServiceBookingsPage()),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'View bookings',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
                final step = Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    '1 of 3 · Intake',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                );
                if (constraints.maxWidth < 360) {
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [step, bookings],
                  );
                }
                return Row(
                  children: [
                    step,
                    const Spacer(),
                    Flexible(child: bookings),
                  ],
                );
              },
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
                          _account = 'Select cash or bank';
                          _accountId = '';
                        });
                        unawaited(_reloadAccounts());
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
                      onPick: (value) {
                        final match = _accounts
                            .cast<({String id, String name})?>()
                            .firstWhere(
                              (item) => item?.name == value,
                              orElse: () => null,
                            );
                        setState(() {
                          _account = value;
                          _accountId = match?.id ?? '';
                        });
                      },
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
          ],
        ),
        ),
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
                  'Choose a payment method, or clear the amount.',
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

class _PlannedSpareLine {
  _PlannedSpareLine(this.product)
      : qtyController = TextEditingController(text: '1');

  final CatalogProduct product;
  int quantity = 1;
  final TextEditingController qtyController;
}

class AddDevicePage extends StatefulWidget {
  const AddDevicePage({
    super.key,
    this.advance = '',
    this.account = '',
    this.accountId = '',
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
    this.restore,
  });

  final String advance;
  final String account;
  final String accountId;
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
  final Map<String, dynamic>? restore;

  @override
  State<AddDevicePage> createState() => _AddDevicePageState();
}

class _AddDevicePageState extends State<AddDevicePage> {
  final _model = TextEditingController();
  final _problem = TextEditingController();
  final _problems = <String>[];
  final _complaint = TextEditingController();
  var _type = 'Device type';
  var _typeId = '';
  var _brand = '';
  var _brandId = '';
  var _modelId = '';
  List<ServiceType> _types = [];
  List<DeviceModel> _models = [];
  List<({String id, String name})> _brands = [];
  final _collectedItem = TextEditingController();
  final _collectedItems = <String>[];
  final _selectedCollected = <String>{};
  var _lock = 'None / open';
  final _lockSecret = TextEditingController();
  var _pattern = <int>[];
  var _patternDraft = <int>[];
  var _confirmingPattern = false;
  var _patternConfirmed = false;
  var _showFields = false;
  final _photos = <IntakePickedPhoto>[];
  var _photoBusy = false;
  var _pickingPhoto = false;
  late bool _warranty;
  final _serviceCharge = TextEditingController();
  final _partsCharge = TextEditingController();
  final _complaints = <String>[];
  List<({String id, String name})> _savedComplaints = [];
  final _plannedSpares = <_PlannedSpareLine>[];
  var _spareCatalog = <CatalogProduct>[];
  var _customFields = <CustomFieldDef>[];
  final _customControllers = <String, TextEditingController>{};
  final _customValues = <String, String>{};

  @override
  void initState() {
    super.initState();
    _warranty = widget.warranty;
    _restoreDraft();
    _loadLookups();
  }

  Future<void> _restoreDraft() async {
    final restore = widget.restore;
    if (restore == null) return;
    await _applyRestore(restore);
  }

  Future<void> _applyRestore(Map<String, dynamic> restore) async {
    final photos = await IntakePhotoSession.photosFromSession(restore);
    if (!mounted) return;
    setState(() {
      _type = '${restore['type'] ?? _type}';
      _typeId = '${restore['typeId'] ?? _typeId}';
      _brand = '${restore['brand'] ?? _brand}';
      _brandId = '${restore['brandId'] ?? _brandId}';
      _modelId = '${restore['modelId'] ?? _modelId}';
      _model.text = '${restore['model'] ?? _model.text}';
      _problem.text = '${restore['problem'] ?? ''}';
      _problems
        ..clear()
        ..addAll([
          for (final item in (restore['problems'] as List? ?? const []))
            '$item',
        ]);
      _complaints
        ..clear()
        ..addAll([
          for (final item in (restore['complaints'] as List? ?? const []))
            '$item',
        ]);
      _warranty = restore['deviceWarranty'] == true || widget.warranty;
      _serviceCharge.text = '${restore['serviceCharge'] ?? ''}';
      _partsCharge.text = '${restore['partsCharge'] ?? ''}';
      _lock = '${restore['lock'] ?? _lock}';
      _photos
        ..clear()
        ..addAll(photos.take(5));
    });
  }

  Map<String, dynamic> _captureSession() {
    return {
      'screen': 'add_device',
      'advance': widget.advance,
      'account': widget.account,
      'accountId': widget.accountId,
      'copies': widget.copies,
      'warranty': widget.warranty,
      'branchId': widget.branchId,
      'branchName': widget.branchName,
      'customerId': widget.customerId,
      'customerName': widget.customerName,
      'received': widget.received?.toIso8601String(),
      'expectedReady': widget.expectedReady?.toIso8601String(),
      'notes': widget.notes,
      'bookingId': widget.bookingId,
      'type': _type,
      'typeId': _typeId,
      'brand': _brand,
      'brandId': _brandId,
      'modelId': _modelId,
      'model': _model.text,
      'problem': _problem.text,
      'problems': _problems,
      'complaints': _complaints,
      'deviceWarranty': _warranty,
      'serviceCharge': _serviceCharge.text,
      'partsCharge': _partsCharge.text,
      'lock': _lock,
      'photos': [for (final photo in _photos) photo.toJson()],
    };
  }

  String get _spareBranchId {
    if (widget.branchId.trim().isNotEmpty) return widget.branchId.trim();
    return context.read<SessionViewModel>().branchId ?? '';
  }

  Future<void> _openSparePicker() async {
    FocusScope.of(context).unfocus();
    var products = [
      for (final product in _spareCatalog)
        if (!_plannedSpares.any((spare) => spare.product.id == product.id))
          product,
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
            if (!_plannedSpares.any((spare) => spare.product.id == product.id))
              product,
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
    if (_plannedSpares.any((spare) => spare.product.id == product.id)) return;
    setState(() {
      _plannedSpares.add(_PlannedSpareLine(product));
      _syncPlannedPartsCharge();
    });
  }

  void _syncPlannedPartsCharge() {
    final parts = _plannedSpares.fold<double>(
      0,
      (sum, spare) => sum + spare.quantity * spare.product.price,
    );
    if (parts > 0) {
      _partsCharge.text = parts.toStringAsFixed(
        parts.truncateToDouble() == parts ? 0 : 2,
      );
    } else {
      _partsCharge.text = '';
    }
  }

  void _setPlannedQty(_PlannedSpareLine spare, int quantity) {
    final next = quantity < 1 ? 1 : quantity;
    setState(() {
      spare.quantity = next;
      _syncPlannedPartsCharge();
    });
  }

  Future<void> _loadLookups() async {
    final repo = context.read<ErpRepository>();
    List<ServiceType> types = const [];
    List<DeviceModel> models = const [];
    List<({String id, String name})> brands = const [];
    try {
      types = await repo.serviceTypes();
    } catch (error) {
      if (mounted) nexToast(context, '$error');
    }
    try {
      models = await repo.models();
    } catch (error) {
      if (mounted) nexToast(context, '$error');
    }
    try {
      brands = await repo.brandRecords();
    } catch (error) {
      if (mounted) nexToast(context, '$error');
    }
    try {
      List<CatalogProduct> spares = const [];
      try {
        spares = await repo.searchProducts(
          '',
          _spareBranchId,
          ProductKind.spare,
        );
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
          _savedComplaints = [
            for (final name in types.first.complaintTemplates)
              (id: '', name: name),
          ];
          _collectedItems
            ..clear()
            ..addAll(types.first.accessoryTemplates);
        }
      });
      final restoredTypeId = '${widget.restore?['typeId'] ?? ''}'.trim();
      if (restoredTypeId.isNotEmpty) {
        final match = types.cast<ServiceType?>().firstWhere(
              (item) => item?.id == restoredTypeId,
              orElse: () => null,
            );
        if (match != null) {
          setState(() {
            _type = match.name;
            _typeId = match.id;
          });
        }
      }
      if (_typeId.isNotEmpty) {
        await _loadSavedComplaints(_typeId);
        await _loadCollectedItems(_typeId);
        await _loadCustomFields(_typeId);
        await _loadModels();
      }
      if (widget.restore != null) await _applyRestore(widget.restore!);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  void _selectModel(DeviceModel model) {
    setState(() {
      _model.text = model.name;
      _modelId = model.id;
      _brand = model.brand;
      _brandId = model.brandId;
    });
  }

  Future<void> _pickBrand() async {
    if (_brands.isEmpty) {
      try {
        final brands = await context.read<ErpRepository>().brandRecords();
        if (!mounted) return;
        setState(() => _brands = brands);
      } catch (error) {
        if (!mounted) return;
        nexToast(context, '$error');
        return;
      }
    }
    if (!mounted) return;
    await nexPick(
      context,
      title: 'Brand',
      options: _brands.isEmpty
          ? const ['No brands']
          : [for (final brand in _brands) brand.name],
      onPick: (value) {
        if (value == 'No brands') return;
        final match = _brands.cast<({String id, String name})?>().firstWhere(
              (item) => item?.name == value,
              orElse: () => null,
            );
        if (match == null) return;
        setState(() {
          _brand = match.name;
          _brandId = match.id;
          if (_modelId.isNotEmpty) {
            final selected = _models.cast<DeviceModel?>().firstWhere(
                  (item) => item?.id == _modelId,
                  orElse: () => null,
                );
            final stillMatches = selected != null &&
                (selected.brandId == match.id ||
                    selected.brand.toLowerCase() == match.name.toLowerCase());
            if (!stillMatches) {
              _model.clear();
              _modelId = '';
            }
          }
        });
        _loadModels();
      },
    );
  }

  Future<void> _openAddBrand() async {
    final created = await showDialog<({String id, String name})>(
      context: context,
      builder: (context) => const _AddBrandDialog(),
    );
    if (created == null || !mounted) return;
    setState(() {
      if (!_brands.any((brand) => brand.id == created.id)) {
        _brands = [..._brands, created];
      }
      _brand = created.name;
      _brandId = created.id;
      _model.clear();
      _modelId = '';
    });
    nexToast(context, 'Added brand "${created.name}".');
  }

  Future<void> _pickModel() async {
    await _loadModels();
    if (!mounted) return;
    final options = [for (final model in _modelsForType) model.name];
    await nexPick(
      context,
      title: 'Model',
      options: options.isEmpty ? const ['No models'] : options,
      onPick: (value) {
        if (value == 'No models') return;
        final match = _modelsForType.cast<DeviceModel?>().firstWhere(
              (item) => item?.name == value,
              orElse: () => null,
            );
        if (match != null) _selectModel(match);
      },
    );
  }

  Future<void> _openAddModel() async {
    if (_typeId.isEmpty) {
      nexToast(context, 'Choose a device type first.');
      return;
    }
    if (_brands.isEmpty) {
      try {
        final brands = await context.read<ErpRepository>().brandRecords();
        if (!mounted) return;
        setState(() => _brands = brands);
      } catch (error) {
        if (!mounted) return;
        nexToast(context, '$error');
      }
    }
    if (!mounted) return;
    final created = await showDialog<DeviceModel>(
      context: context,
      builder: (context) => _AddModelDialog(
        serviceTypeId: _typeId,
        brands: _brands,
        initialBrandId: _brandId,
      ),
    );
    if (created == null || !mounted) return;
    await _loadModels();
    if (!mounted) return;
    try {
      final brands = await context.read<ErpRepository>().brandRecords();
      if (!mounted) return;
      setState(() => _brands = brands);
    } catch (_) {}
    if (!mounted) return;
    _selectModel(created);
    nexToast(context, 'Added model "${created.name}".');
  }

  Future<void> _loadModels() async {
    try {
      final models = await context.read<ErpRepository>().models(
            serviceTypeId: _typeId,
            brandId: _brandId,
          );
      if (!mounted) return;
      setState(() => _models = models);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _loadSavedComplaints(String typeId) async {
    try {
      final complaints = await context.read<ErpRepository>().typeComplaints(
            typeId,
          );
      if (!mounted) return;
      if (complaints.isNotEmpty) {
        setState(() => _savedComplaints = complaints);
        return;
      }
      final type = _types.cast<ServiceType?>().firstWhere(
            (item) => item?.id == typeId,
            orElse: () => null,
          );
      setState(() {
        _savedComplaints = [
          for (final name in type?.complaintTemplates ?? const <String>[])
            (id: '', name: name),
        ];
      });
    } catch (error) {
      if (!mounted) return;
      final type = _types.cast<ServiceType?>().firstWhere(
            (item) => item?.id == typeId,
            orElse: () => null,
          );
      setState(() {
        _savedComplaints = [
          for (final name in type?.complaintTemplates ?? const <String>[])
            (id: '', name: name),
        ];
      });
      if (_savedComplaints.isEmpty) nexToast(context, '$error');
    }
  }

  Future<void> _loadCollectedItems(String typeId) async {
    try {
      final items = await context.read<ErpRepository>().typeCollectedItems(
            typeId,
          );
      if (!mounted || _typeId != typeId) return;
      if (items.isNotEmpty) {
        setState(() {
          _collectedItems
            ..clear()
            ..addAll(items);
          _selectedCollected.removeWhere(
            (name) => !_collectedItems.any(
              (item) => item.toLowerCase() == name.toLowerCase(),
            ),
          );
        });
        return;
      }
      final type = _types.cast<ServiceType?>().firstWhere(
            (item) => item?.id == typeId,
            orElse: () => null,
          );
      setState(() {
        _collectedItems
          ..clear()
          ..addAll(type?.accessoryTemplates ?? const <String>[]);
      });
    } catch (error) {
      if (!mounted || _typeId != typeId) return;
      final type = _types.cast<ServiceType?>().firstWhere(
            (item) => item?.id == typeId,
            orElse: () => null,
          );
      setState(() {
        _collectedItems
          ..clear()
          ..addAll(type?.accessoryTemplates ?? const <String>[]);
      });
      if (_collectedItems.isEmpty) nexToast(context, '$error');
    }
  }

  Future<void> _loadCustomFields(String typeId) async {
    try {
      final fields = await context.read<ErpRepository>().typeCustomFields(
            typeId,
          );
      if (!mounted || _typeId != typeId) return;
      setState(() => _applyCustomFields(fields));
    } catch (error) {
      if (!mounted || _typeId != typeId) return;
      final type = _types.cast<ServiceType?>().firstWhere(
            (item) => item?.id == typeId,
            orElse: () => null,
          );
      setState(() => _applyCustomFields(type?.customFields ?? const []));
      if (_customFields.isEmpty) nexToast(context, '$error');
    }
  }

  void _applyCustomFields(List<CustomFieldDef> fields) {
    final active = [
      for (final field in fields)
        if (field.isActive) field,
    ];
    final keep = {for (final field in active) field.key};
    for (final key in _customControllers.keys.toList()) {
      if (keep.contains(key)) continue;
      _customControllers.remove(key)?.dispose();
      _customValues.remove(key);
    }
    for (final field in active) {
      _customControllers.putIfAbsent(
        field.key,
        () => TextEditingController(text: _customValues[field.key] ?? ''),
      );
    }
    _customFields = active;
    _showFields = _customFields.isNotEmpty;
  }

  Widget _customFieldInput(CustomFieldDef field) {
    final controller = _customControllers[field.key]!;
    if (field.fieldType == 'BOOLEAN') {
      final on = (_customValues[field.key] ?? '') == 'true';
      return Align(
        alignment: Alignment.centerLeft,
        child: Switch(
          value: on,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          activeThumbColor: Colors.white,
          activeTrackColor: AppColors.primary,
          inactiveThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFFE5E7EB),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          onChanged: (value) => setState(() {
            _customValues[field.key] = value ? 'true' : 'false';
          }),
        ),
      );
    }
    if (field.fieldType == 'SELECT') {
      final value = (_customValues[field.key] ?? '').trim();
      return _AddDrop(
        value.isEmpty ? 'Select ${field.label}' : value,
        onTap: () => nexPick(
          context,
          title: field.label,
          options: field.options.isEmpty ? const ['No options'] : field.options,
          onPick: (picked) {
            if (picked == 'No options') return;
            setState(() => _customValues[field.key] = picked);
          },
        ),
      );
    }
    if (field.fieldType == 'DATE') {
      final value = (_customValues[field.key] ?? '').trim();
      return _AddDrop(
        value.isEmpty ? 'Select date' : value,
        icon: Icons.calendar_today_outlined,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse(value) ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (picked == null || !mounted) return;
          final text =
              '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
          setState(() {
            _customValues[field.key] = text;
            controller.text = text;
          });
        },
      );
    }
    return _AddField(
      controller: controller,
      hint: field.label,
      keyboardType: field.fieldType == 'NUMBER'
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      onChanged: (value) => _customValues[field.key] = value,
    );
  }

  Future<void> _addCollectedItem([String? raw]) async {
    final value = (raw ?? _collectedItem.text).trim();
    if (value.isEmpty) return;
    final existing = _collectedItems.cast<String?>().firstWhere(
          (item) => item?.toLowerCase() == value.toLowerCase(),
          orElse: () => null,
        );
    final name = existing ?? value;
    setState(() {
      if (existing == null) _collectedItems.add(name);
      _selectedCollected.add(name);
      _collectedItem.clear();
    });
    if (existing != null || _typeId.isEmpty) return;
    try {
      await context.read<ErpRepository>().addCollectedItem(_typeId, name);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  void _toggleCollected(String name) {
    setState(() {
      if (!_selectedCollected.add(name)) _selectedCollected.remove(name);
    });
  }

  void _addComplaint([String? raw]) {
    final value = (raw ?? _complaint.text).trim();
    if (value.isEmpty) {
      nexToast(context, 'Enter a complaint.');
      return;
    }
    final exists = _complaints.any(
      (item) => item.toLowerCase() == value.toLowerCase(),
    );
    setState(() {
      if (!exists) _complaints.add(value);
      _complaint.clear();
    });
  }

  Future<void> _onAddComplaint() async {
    if (_complaint.text.trim().isNotEmpty) {
      _addComplaint();
      return;
    }
    await _pickSavedComplaint();
  }

  Future<void> _pickSavedComplaint() async {
    if (_typeId.isEmpty) {
      nexToast(context, 'Choose a device type first.');
      return;
    }
    if (_savedComplaints.isEmpty) await _loadSavedComplaints(_typeId);
    if (!mounted) return;
    final options = [
      for (final item in _savedComplaints)
        if (!_complaints.any(
          (added) => added.toLowerCase() == item.name.toLowerCase(),
        ))
          item.name,
    ];
    if (options.isEmpty) {
      nexToast(context, 'No saved complaints. Type a new one.');
      return;
    }
    await nexPick(
      context,
      title: 'Complaint',
      options: options,
      onPick: (value) => _addComplaint(value),
    );
  }

  void _addProblem([String? raw]) {
    final value = (raw ?? _problem.text).trim();
    if (value.isEmpty) return;
    setState(() {
      if (!_problems.any((item) => item.toLowerCase() == value.toLowerCase())) {
        _problems.add(value);
      }
      _problem.clear();
    });
  }

  List<String> get _pendingProblems {
    final pending = _problem.text.trim();
    return [
      ..._problems,
      if (pending.isNotEmpty &&
          !_problems.any((item) => item.toLowerCase() == pending.toLowerCase()))
        pending,
    ];
  }

  List<String> get _pendingComplaints {
    final pending = _complaint.text.trim();
    return [
      ..._complaints,
      if (pending.isNotEmpty &&
          !_complaints.any(
            (item) => item.toLowerCase() == pending.toLowerCase(),
          ))
        pending,
    ];
  }

  List<DeviceModel> get _modelsForType {
    final typed = _typeId.isEmpty
        ? _models
        : _models.where((model) => model.serviceTypeId == _typeId).toList();
    final source = typed.isEmpty ? _models : typed;
    if (_brandId.isEmpty && _brand.isEmpty) return source;
    return source
        .where(
          (model) =>
              (_brandId.isNotEmpty && model.brandId == _brandId) ||
              (_brand.isNotEmpty &&
                  model.brand.toLowerCase() == _brand.toLowerCase()),
        )
        .toList();
  }

  Future<void> _bulkAddIdentical() async {
    final quantity = await showBulkIdenticalSheet(
      context,
      deviceName: '$_brand ${_model.text}',
      complaints: _complaints.length,
      estimate: '₹${(_serviceValue + _partsValue).toStringAsFixed(2)}',
      warranty: _warranty,
    );
    if (!mounted || quantity == null) return;
    nexToast(
      context,
      '$quantity identical devices will be saved with this piece.',
    );
  }

  Future<void> _openReview() async {
    if (_typeId.isEmpty) {
      nexToast(context, 'Choose a device type.');
      return;
    }
    final complaints = _pendingComplaints;
    if (complaints.isEmpty) {
      nexToast(context, 'Add at least one complaint.');
      return;
    }
    if (_collectedItem.text.trim().isNotEmpty) {
      await _addCollectedItem();
      if (!mounted) return;
    }
    final lockError = _lockError;
    if (lockError != null) {
      nexToast(context, lockError);
      return;
    }
    for (final field in _customFields) {
      if (!field.required) continue;
      if ((_customValues[field.key] ?? '').trim().isEmpty) {
        nexToast(context, 'Enter ${field.label}.');
        return;
      }
    }
    final description = [
      _model.text.trim(),
      ..._pendingProblems,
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
        accountId: widget.accountId,
        branchId: widget.branchId,
        branchName: widget.branchName,
        customerId: widget.customerId,
        customerName:
            widget.customerName.isEmpty ? 'Customer' : widget.customerName,
        received: widget.received,
        expectedReady: widget.expectedReady,
        notes: widget.notes,
        bookingId: widget.bookingId,
        serviceTypeId: _typeId,
        modelId: _modelId,
        modelName: _model.text.trim().isEmpty ? _type : _model.text.trim(),
        description: description,
        complaints: complaints,
        photos: List<IntakePickedPhoto>.from(_photos),
        collectedItems: [
          for (final item in _collectedItems)
            if (_selectedCollected.contains(item)) item,
        ],
        securityType: _securityType,
        securityValue: _securityValue,
        plannedSpares: [
          for (final spare in _plannedSpares)
            PlannedSpareDraft(
              productId: spare.product.id,
              productName: spare.product.name,
              quantity: spare.quantity < 1 ? 1 : spare.quantity,
              estimatedUnitPrice: spare.product.price,
            ),
        ],
        customFields: {
          for (final entry in _customValues.entries)
            if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
        },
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
    _problem.dispose();
    _complaint.dispose();
    _collectedItem.dispose();
    _lockSecret.dispose();
    for (final controller in _customControllers.values) {
      controller.dispose();
    }
    _serviceCharge.dispose();
    _partsCharge.dispose();
    for (final spare in _plannedSpares) {
      spare.qtyController.dispose();
    }
    if (!_pickingPhoto) {
      IntakePhotoSession.clear();
    }
    super.dispose();
  }

  Future<void> _holdPhotoPick() async {
    if (mounted) {
      setState(() => _pickingPhoto = true);
    } else {
      _pickingPhoto = true;
    }
  }

  Future<void> _releasePhotoPick() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) {
      _pickingPhoto = false;
      return;
    }
    setState(() => _pickingPhoto = false);
  }

  String? get _securityType {
    switch (_lock) {
      case 'Pattern':
        return 'PATTERN';
      case 'PIN':
        return 'PIN';
      case 'Password':
        return 'PASSWORD';
      default:
        return null;
    }
  }

  String get _securityValue {
    if (_lock == 'Pattern') {
      return _patternConfirmed ? _pattern.join('-') : '';
    }
    return _lockSecret.text.trim();
  }

  String? get _lockError {
    if (_lock == 'Pattern' && !_patternConfirmed) {
      return 'Draw and confirm the pattern lock.';
    }
    if (_lock == 'PIN' &&
        !RegExp(r'^[0-9]{4,6}$').hasMatch(_lockSecret.text.trim())) {
      return 'PIN must be 4 to 6 digits.';
    }
    if (_lock == 'Password' && _lockSecret.text.trim().isEmpty) {
      return 'Enter the device password.';
    }
    return null;
  }

  void _setLock(String value) {
    setState(() {
      _lock = value;
      _lockSecret.clear();
      _resetPatternState();
    });
  }

  void _resetPattern() => setState(_resetPatternState);

  void _resetPatternState() {
    _pattern = <int>[];
    _patternDraft = <int>[];
    _confirmingPattern = false;
    _patternConfirmed = false;
  }

  void _limitPin(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 6 ? digits.substring(0, 6) : digits;
    if (limited == value) return;
    _lockSecret.value = TextEditingValue(
      text: limited,
      selection: TextSelection.collapsed(offset: limited.length),
    );
  }

  void _onPatternDrawn(List<int> dots) {
    if (dots.length < 4) {
      nexToast(context, 'Connect at least 4 dots.');
      return;
    }
    if (!_confirmingPattern) {
      setState(() {
        _patternDraft = List<int>.from(dots);
        _confirmingPattern = true;
        _patternConfirmed = false;
        _pattern = <int>[];
      });
      return;
    }
    final matched = dots.length == _patternDraft.length &&
        List.generate(
          dots.length,
          (index) => dots[index] == _patternDraft[index],
        ).every((same) => same);
    if (matched) {
      setState(() {
        _pattern = List<int>.from(dots);
        _patternConfirmed = true;
        _confirmingPattern = false;
      });
      nexToast(context, 'Pattern lock enabled.');
      return;
    }
    setState(_resetPatternState);
    nexToast(context, 'Patterns do not match. Draw again.');
  }

  Future<void> _addPhoto({required bool camera}) async {
    if (_photoBusy) return;
    if (_photos.length >= 5) {
      nexToast(context, 'Five photos is the limit.');
      return;
    }
    final remaining = 5 - _photos.length;
    await _holdPhotoPick();
    await IntakePhotoSession.save(_captureSession());
    List<XFile> picked = const [];
    try {
      picked = await pickIntakeImages(camera: camera, remaining: remaining);
      if (picked.isEmpty) {
        picked = await IntakePhotoSession.takeLostFiles();
      }
    } catch (_) {
      if (!mounted) return;
      nexToast(
        context,
        camera
            ? 'Could not open the camera. Check camera permission.'
            : 'Could not open photos. Check photo permission.',
      );
      return;
    } finally {
      await _releasePhotoPick();
    }
    if (picked.isEmpty) {
      await IntakePhotoSession.save(_captureSession());
      return;
    }
    if (mounted) setState(() => _photoBusy = true);
    try {
      final added = <IntakePickedPhoto>[];
      for (final file in picked.take(remaining)) {
        final photo = await IntakePickedPhoto.fromXFile(file);
        if (photo != null) added.add(photo);
      }
      _photos.addAll(added);
      await IntakePhotoSession.save(_captureSession());
      if (!mounted) return;
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  void _removePhoto(int index) {
    if (index < 0 || index >= _photos.length) return;
    setState(() => _photos.removeAt(index));
    IntakePhotoSession.save(_captureSession());
  }

  Future<void> _previewLocalPhoto(IntakePickedPhoto photo) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          child: InteractiveViewer(
            child: Image.memory(
              photo.bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text('This image format cannot be previewed.'),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_pickingPhoto,
      child: NexScaffold(
        title: 'Add device',
        onRefresh: _loadLookups,
        footer: Row(
          children: [
            Expanded(
              child: NexButton(
                'Bulk add identical',
                outline: true,
                icon: Icons.layers_outlined,
                onPressed: _bulkAddIdentical,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: NexButton('Save device', onPressed: _openReview)),
          ],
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
                            final match =
                                _types.cast<ServiceType?>().firstWhere(
                                      (item) => item?.name == value,
                                      orElse: () => null,
                                    );
                            setState(() {
                              _type = value;
                              _typeId = match?.id ?? '';
                              _model.clear();
                              _modelId = '';
                              _savedComplaints = [
                                for (final name in match?.complaintTemplates ??
                                    const <String>[])
                                  (id: '', name: name),
                              ];
                              _collectedItems
                                ..clear()
                                ..addAll(
                                  match?.accessoryTemplates ?? const <String>[],
                                );
                              _selectedCollected.clear();
                              _collectedItem.clear();
                              for (final controller
                                  in _customControllers.values) {
                                controller.dispose();
                              }
                              _customControllers.clear();
                              _customValues.clear();
                              _customFields = [];
                            });
                            if (_typeId.isNotEmpty) {
                              _loadSavedComplaints(_typeId);
                              _loadCollectedItems(_typeId);
                              _loadCustomFields(_typeId);
                              _loadModels();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const _AddLabel('Brand *'),
            _CatalogField(
              value: _brand.isEmpty ? 'Search brand' : _brand,
              onTap: _pickBrand,
              onAdd: _openAddBrand,
            ),
            const SizedBox(height: 10),
            const _AddLabel('Model (the device) *'),
            _CatalogField(
              value: _model.text.trim().isEmpty
                  ? 'Search any model, or pick a brand first'
                  : _model.text,
              onTap: _pickModel,
              onAdd: _openAddModel,
            ),
            const SizedBox(height: 10),
            const _AddLabel('Complaints *'),
            Row(
              children: [
                Expanded(
                  child: _AddField(
                    controller: _complaint,
                    hint: 'Pick a saved complaint or type a new one + Enter',
                    onSubmitted: (value) => _addComplaint(value),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    onPressed: _onAddComplaint,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      backgroundColor: Colors.white,
                      side: const BorderSide(
                        color: AppColors.primary,
                        width: 1.2,
                      ),
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Add'),
                  ),
                ),
              ],
            ),
            if (_complaints.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in _complaints)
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
                            onTap: () =>
                                setState(() => _complaints.remove(item)),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            const _AddLabel('Problem description'),
            _AddField(
              controller: _problem,
              hint: 'Type a problem and press Enter',
              onSubmitted: _addProblem,
            ),
            if (_problems.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final item in _problems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => setState(() => _problems.remove(item)),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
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
                        Expanded(
                          child: Text(
                            spare.product.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Text(
                          'Qty',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 56,
                          height: 36,
                          child: TextField(
                            controller: spare.qtyController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE3E5EB),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE3E5EB),
                                ),
                              ),
                            ),
                            onChanged: (value) {
                              if (value.isEmpty) return;
                              _setPlannedQty(spare, int.tryParse(value) ?? 1);
                            },
                            onEditingComplete: () {
                              if (spare.qtyController.text.trim().isEmpty) {
                                spare.qtyController.text = '1';
                                _setPlannedQty(spare, 1);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          money(spare.quantity * spare.product.price),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => setState(() {
                            _plannedSpares.removeWhere(
                              (item) => item.product.id == spare.product.id,
                            );
                            spare.qtyController.dispose();
                            _syncPlannedPartsCharge();
                          }),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.muted,
                          ),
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
                    readOnly: _plannedSpares.isNotEmpty,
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
            if (_customFields.isNotEmpty) ...[
              const SizedBox(height: 10),
              NexCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                            _showFields
                                ? Icons.expand_less
                                : Icons.chevron_right,
                            color: const Color(0xFFC5CAD3),
                          ),
                        ],
                      ),
                    ),
                    if (_showFields) ...[
                      const SizedBox(height: 8),
                      for (final field in _customFields) ...[
                        _AddLabel(
                          field.required ? '${field.label} *' : field.label,
                        ),
                        _customFieldInput(field),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            NexCard(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Collected with the device',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  if (_collectedItems.isNotEmpty)
                    Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        for (final item in _collectedItems)
                          _AddCheck(
                            item,
                            _selectedCollected.contains(item),
                            () => _toggleCollected(item),
                          ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  _AddField(
                    controller: _collectedItem,
                    hint: 'Add item (e.g. Charger)',
                    onSubmitted: (value) => _addCollectedItem(value),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            NexCard(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => nexPick(
                      context,
                      title: 'Device lock',
                      options: const [
                        'None / open',
                        'PIN',
                        'Pattern',
                        'Password',
                      ],
                      onPick: _setLock,
                    ),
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
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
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
                  if (_lock == 'Pattern') ...[
                    const SizedBox(height: 12),
                    Text(
                      _patternConfirmed
                          ? 'Pattern lock enabled.'
                          : _confirmingPattern
                              ? 'Draw the pattern again to confirm.'
                              : 'Drag across the dots to draw the unlock pattern.',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: _PatternLock(
                        key: const Key('pattern-lock'),
                        value: _patternConfirmed ? _pattern : const <int>[],
                        enabled: !_patternConfirmed,
                        onCompleted: _onPatternDrawn,
                      ),
                    ),
                    if (_patternConfirmed || _confirmingPattern)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _resetPattern,
                          child: const Text('Redraw pattern'),
                        ),
                      ),
                  ],
                  if (_lock == 'PIN' || _lock == 'Password') ...[
                    const SizedBox(height: 12),
                    Text(
                      _lock,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _AddField(
                      controller: _lockSecret,
                      hint: _lock == 'PIN' ? 'Enter PIN' : 'Enter password',
                      obscure: true,
                      keyboardType: _lock == 'PIN'
                          ? TextInputType.number
                          : TextInputType.visiblePassword,
                      onChanged: _lock == 'PIN' ? _limitPin : null,
                    ),
                  ],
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
                        'Photos  ${_photos.length}/5',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _photos.length; i++)
                        Stack(
                          children: [
                            InkWell(
                              onTap: () => _previewLocalPhoto(_photos[i]),
                              borderRadius: BorderRadius.circular(8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  _photos[i].bytes,
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const ColoredBox(
                                    color: Color(0xFFE8EDF4),
                                    child: Icon(
                                      Icons.image_outlined,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: InkWell(
                                onTap: () => _removePhoto(i),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Color(0xCC111827),
                                    shape: BoxShape.circle,
                                  ),
                                  padding: const EdgeInsets.all(2),
                                  child: const Icon(
                                    Icons.close,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (_photos.length < 5) ...[
                        _DashAction(
                          Icons.photo_camera_outlined,
                          onTap: () => _addPhoto(camera: true),
                        ),
                        _DashAction(
                          Icons.upload_outlined,
                          onTap: () => _addPhoto(camera: false),
                        ),
                      ],
                    ],
                  ),
                  if (_photoBusy) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Adding photo…',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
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
    this.onSubmitted,
    this.obscure = false,
    this.keyboardType,
  });
  final TextEditingController controller;
  final IconData? icon;
  final bool clearable;
  final double height;
  final int maxLines;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool obscure;
  final TextInputType? keyboardType;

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
                    obscureText: obscure,
                    keyboardType: keyboardType,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction:
                        onSubmitted == null ? null : TextInputAction.done,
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
          mainAxisSize: MainAxisSize.min,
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

class _IntakePhotoThumb extends StatefulWidget {
  const _IntakePhotoThumb({
    required this.photoId,
    required this.load,
    required this.onTap,
  });

  final String photoId;
  final Future<Uint8List?> Function(String id) load;
  final VoidCallback onTap;

  @override
  State<_IntakePhotoThumb> createState() => _IntakePhotoThumbState();
}

class _IntakePhotoThumbState extends State<_IntakePhotoThumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _IntakePhotoThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoId != widget.photoId) {
      _bytes = null;
      _load();
    }
  }

  Future<void> _load() async {
    final bytes = await widget.load(widget.photoId);
    if (!mounted) return;
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 72,
          height: 72,
          child: _bytes == null
              ? const ColoredBox(
                  color: Color(0xFFF3F4F6),
                  child: Icon(Icons.image_outlined, color: Color(0xFF9AA1AE)),
                )
              : Image.memory(_bytes!, fit: BoxFit.cover),
        ),
      ),
    );
  }
}

class _IntakePhotoAction extends StatelessWidget {
  const _IntakePhotoAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: CustomPaint(
        painter: _DashPainter(),
        child: SizedBox(
          width: 72,
          height: 72,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: const Color(0xFF6B7280)),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B7280),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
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
          const Offset(1, 1) & Size(size.width - 2, size.height - 2),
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
  const _MoneyBox(
    this.label,
    this.controller, {
    required this.onChanged,
    this.readOnly = false,
  });
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool readOnly;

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
          readOnly: readOnly,
          enableInteractiveSelection: !readOnly,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: readOnly ? null : (_) => onChanged(),
          style: const TextStyle(fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            isDense: true,
            prefixText: '₹ ',
            filled: true,
            fillColor: readOnly ? const Color(0xFFF3F4F6) : Colors.white,
          ),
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
    this.accountId = '',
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
    this.collectedItems = const [],
    this.photos = const [],
    this.securityType,
    this.securityValue = '',
    this.plannedSpares = const [],
    this.customFields = const {},
  });

  final double serviceAmount;
  final double partsAmount;
  final bool warranty;
  final int copies;
  final String advance;
  final String account;
  final String accountId;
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
  final List<String> collectedItems;
  final List<IntakePickedPhoto> photos;
  final String? securityType;
  final String securityValue;
  final List<PlannedSpareDraft> plannedSpares;
  final Map<String, String> customFields;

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
        device.accessories.addAll(widget.collectedItems);
        device.plannedSpares.addAll(widget.plannedSpares);
        device.customFields.addAll(widget.customFields);
        if (i == 0 &&
            (widget.securityType ?? '').isNotEmpty &&
            widget.securityValue.trim().isNotEmpty) {
          device.securityType = widget.securityType;
          device.securityValue = widget.securityValue.trim();
        }
        draft.devices.add(device);
      }
      final repo = context.read<ErpRepository>();
      final created = await repo.createEntry(draft);
      if (widget.photos.isNotEmpty) {
        var itemId = created.deviceIds.isEmpty ? '' : created.deviceIds.first;
        if (itemId.isEmpty && created.id.isNotEmpty) {
          try {
            final detail = await repo.getEntry(created.id);
            if (detail.entry.deviceIds.isNotEmpty) {
              itemId = detail.entry.deviceIds.first;
            } else if (detail.devices.isNotEmpty) {
              itemId = detail.devices.first.device.id;
            }
          } catch (_) {}
        }
        if (itemId.isNotEmpty) {
          for (final photo in widget.photos) {
            try {
              await repo.addItemPhoto(
                itemId,
                bytes: photo.bytes,
                filename: photo.name,
                contentType: photo.mimeType,
              );
            } catch (error) {
              if (mounted) {
                nexToast(
                  context,
                  '${created.serviceNo} saved, but a photo was not uploaded: $error',
                );
              }
            }
          }
        } else if (mounted) {
          nexToast(
            context,
            '${created.serviceNo} saved, but photos could not be attached yet.',
          );
        }
      }
      await IntakePhotoSession.clear();
      if (widget.bookingId.isNotEmpty) {
        try {
          await repo.convertBookingToIntake(widget.bookingId);
        } catch (_) {}
      }
      final advanceAmount = double.tryParse(widget.advance.trim()) ?? 0;
      if (advanceAmount > 0) {
        try {
          var methodId = widget.accountId.trim();
          if (methodId.isEmpty) {
            final methods = await repo.paymentMethods(
              branchId: widget.branchId,
            );
            for (final method in methods) {
              if (method.name == widget.account) {
                methodId = method.id;
                break;
              }
            }
          }
          if (methodId.isEmpty) {
            if (mounted) {
              nexToast(
                context,
                '${created.serviceNo} saved, but the advance was not collected: Choose a payment method, or clear the amount.',
              );
            }
          } else {
            await repo.collectEntryAdvance(
              entryId: created.id,
              paymentMethodId: methodId,
              amount: advanceAmount,
            );
          }
        } catch (error) {
          if (mounted) {
            nexToast(
              context,
              '${created.serviceNo} saved, but the advance was not collected: $error',
            );
          }
        }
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
                        widget.customerName.isEmpty
                            ? 'Customer'
                            : widget.customerName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (widget.branchName.isNotEmpty) widget.branchName,
                          if (widget.received != null)
                            formatDate(widget.received!),
                          if (widget.expectedReady != null)
                            formatDate(widget.expectedReady!),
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
              for (final complaint in widget.complaints)
                (complaint, NexTone.blue),
              if (widget.copies > 1) const ('Same piece', NexTone.blue),
            ],
            note: widget.description,
            service: _dellService,
            parts: _dellParts,
            partsLocked: widget.plannedSpares.isNotEmpty,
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
    this.partsLocked = false,
    this.note = '',
  });

  final IconData icon;
  final String name;
  final List<(String, NexTone)> chips;
  final String note;
  final TextEditingController service;
  final TextEditingController parts;
  final bool warranty;
  final bool partsLocked;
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
              Expanded(child: _Money('Parts', parts, readOnly: partsLocked)),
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
  const _Money(this.label, this.controller, {this.readOnly = false});
  final String label;
  final TextEditingController controller;
  final bool readOnly;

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
            color: readOnly ? const Color(0xFFF3F4F6) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  readOnly: readOnly,
                  enableInteractiveSelection: !readOnly,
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
              if (!readOnly)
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
                      await context.read<ErpRepository>().cancelEntry(
                            widget.entryId,
                            _reason,
                          );
                      if (!context.mounted) return;
                      nexToast(
                        context,
                        '${widget.serviceNo.isEmpty ? 'Entry' : widget.serviceNo} cancelled.',
                      );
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
      final detail = await repo.resolveEntry(
        id: widget.entryId,
        serviceNo: widget.code,
      );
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
              : detail == null
                  ? const Text('Entry not found.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NexCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                detail.entry.serviceNo,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${detail.customer.name} · ${detail.customer.phone}',
                              ),
                              Text(
                                detail.branch.name,
                                style: const TextStyle(color: AppColors.muted),
                              ),
                              Text(
                                'Received ${formatDate(detail.entry.receivedAt)}',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                              if (widget.sticker && _sticker.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Sticker ${_sticker['size'] ?? ''} · ${_sticker['template'] ?? 'standard'}',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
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
                                Text(
                                  item.label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  item.serviceType.name,
                                  style:
                                      const TextStyle(color: AppColors.muted),
                                ),
                                if (item.device.complaints.isNotEmpty)
                                  Text(
                                    item.device.complaints
                                        .map((complaint) => complaint.title)
                                        .join(', '),
                                  ),
                                if (item.device.accessories.isNotEmpty)
                                  Text(
                                    'Accessories: ${item.device.accessories.join(', ')}',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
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

class _PatternLock extends StatefulWidget {
  const _PatternLock({
    super.key,
    required this.value,
    required this.onCompleted,
    this.enabled = true,
  });

  final List<int> value;
  final ValueChanged<List<int>> onCompleted;
  final bool enabled;

  @override
  State<_PatternLock> createState() => _PatternLockState();
}

class _PatternLockState extends State<_PatternLock> {
  static const _size = 220.0;
  final _dots = <int>[];
  Offset? _finger;

  @override
  void initState() {
    super.initState();
    _dots.addAll(widget.value);
  }

  @override
  void didUpdateWidget(covariant _PatternLock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.join('-') != oldWidget.value.join('-') &&
        widget.value.isNotEmpty) {
      _dots
        ..clear()
        ..addAll(widget.value);
    }
    if (widget.value.isEmpty && oldWidget.value.isNotEmpty) {
      _dots.clear();
    }
  }

  Offset _center(int index) {
    final cell = _size / 3;
    return Offset(cell * (index % 3 + 0.5), cell * (index ~/ 3 + 0.5));
  }

  int? _hit(Offset point) {
    for (var index = 0; index < 9; index++) {
      if ((point - _center(index)).distance <= 28) return index;
    }
    return null;
  }

  int? _middle(int from, int to) {
    final fromRow = from ~/ 3;
    final fromCol = from % 3;
    final toRow = to ~/ 3;
    final toCol = to % 3;
    final rowJump = (toRow - fromRow).abs() == 2;
    final colJump = (toCol - fromCol).abs() == 2;
    if (!rowJump && !colJump) return null;
    if ((fromRow + toRow).isOdd || (fromCol + toCol).isOdd) return null;
    return ((fromRow + toRow) ~/ 2) * 3 + ((fromCol + toCol) ~/ 2);
  }

  void _add(int index) {
    if (_dots.contains(index)) return;
    if (_dots.isNotEmpty) {
      final middle = _middle(_dots.last, index);
      if (middle != null && !_dots.contains(middle)) _dots.add(middle);
    }
    _dots.add(index);
  }

  void _start(Offset point) {
    if (!widget.enabled) return;
    setState(() {
      _dots.clear();
      _finger = point;
      final hit = _hit(point);
      if (hit != null) _add(hit);
    });
  }

  void _move(Offset point) {
    if (!widget.enabled || _finger == null) return;
    setState(() {
      _finger = point;
      final hit = _hit(point);
      if (hit != null) _add(hit);
    });
  }

  void _end() {
    if (!widget.enabled) return;
    final drawn = List<int>.from(_dots);
    setState(() => _finger = null);
    if (drawn.isEmpty) return;
    widget.onCompleted(drawn);
    if (widget.value.isEmpty) {
      setState(_dots.clear);
    }
  }

  void _cancel() {
    if (!widget.enabled) return;
    setState(() {
      _finger = null;
      _dots
        ..clear()
        ..addAll(widget.value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      size: const Size(_size, _size),
      painter: _PatternPainter(
        dots: _dots,
        finger: _finger,
        centerOf: _center,
      ),
    );
    if (!widget.enabled) return paint;
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        _PatternPanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<_PatternPanGestureRecognizer>(
          () => _PatternPanGestureRecognizer(),
          (_PatternPanGestureRecognizer instance) {
            instance.onDown = (details) => _start(details.localPosition);
            instance.onUpdate = (details) => _move(details.localPosition);
            instance.onEnd = (_) => _end();
            instance.onCancel = _cancel;
          },
        ),
      },
      child: paint,
    );
  }
}

class _PatternPanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  String get debugDescription => 'pattern pan';
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter({
    required this.dots,
    required this.finger,
    required this.centerOf,
  });

  final List<int> dots;
  final Offset? finger;
  final Offset Function(int index) centerOf;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    if (dots.isNotEmpty) {
      final path = Path()
        ..moveTo(centerOf(dots.first).dx, centerOf(dots.first).dy);
      for (final dot in dots.skip(1)) {
        path.lineTo(centerOf(dot).dx, centerOf(dot).dy);
      }
      if (finger != null) path.lineTo(finger!.dx, finger!.dy);
      canvas.drawPath(path, line);
    }
    for (var index = 0; index < 9; index++) {
      final center = centerOf(index);
      final selected = dots.contains(index);
      canvas.drawCircle(
        center,
        16,
        Paint()
          ..color = selected ? AppColors.soft : Colors.white
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        16,
        Paint()
          ..color = selected ? AppColors.primary : const Color(0xFFD0D5DD)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      if (selected) {
        canvas.drawCircle(center, 6, Paint()..color = AppColors.primary);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) => true;
}

class _CatalogField extends StatelessWidget {
  const _CatalogField({
    required this.value,
    required this.onTap,
    required this.onAdd,
  });

  final String value;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _AddDrop(value, icon: Icons.search, onTap: onTap),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 40,
          height: 40,
          child: OutlinedButton(
            onPressed: onAdd,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE3E5EB)),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Icon(Icons.add, size: 20),
          ),
        ),
      ],
    );
  }
}

class _AddModelDialog extends StatefulWidget {
  const _AddModelDialog({
    required this.serviceTypeId,
    required this.brands,
    this.initialBrandId = '',
  });

  final String serviceTypeId;
  final List<({String id, String name})> brands;
  final String initialBrandId;

  @override
  State<_AddModelDialog> createState() => _AddModelDialogState();
}

class _AddModelDialogState extends State<_AddModelDialog> {
  final _name = TextEditingController();
  late List<({String id, String name})> _brands;
  var _brandId = '';
  var _brand = '';
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _brands = [...widget.brands];
    final initial = _brands.cast<({String id, String name})?>().firstWhere(
          (item) => item?.id == widget.initialBrandId,
          orElse: () => null,
        );
    if (initial != null) {
      _brandId = initial.id;
      _brand = initial.name;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickBrand() async {
    await nexPick(
      context,
      title: 'Brand',
      options: _brands.isEmpty
          ? const ['No brands']
          : [for (final brand in _brands) brand.name],
      onPick: (value) {
        if (value == 'No brands') return;
        final match = _brands.cast<({String id, String name})?>().firstWhere(
              (item) => item?.name == value,
              orElse: () => null,
            );
        if (match == null) return;
        setState(() {
          _brandId = match.id;
          _brand = match.name;
        });
      },
    );
  }

  Future<void> _addBrand() async {
    final created = await showDialog<({String id, String name})>(
      context: context,
      builder: (context) => const _AddBrandDialog(),
    );
    if (created == null || !mounted) return;
    setState(() {
      if (!_brands.any((brand) => brand.id == created.id)) {
        _brands = [..._brands, created];
      }
      _brandId = created.id;
      _brand = created.name;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (_brandId.isEmpty) {
      nexToast(context, 'Choose a brand first.');
      return;
    }
    if (name.isEmpty) {
      nexToast(context, 'Enter a model name.');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await context.read<ErpRepository>().saveModel(
            name: name,
            serviceTypeId: widget.serviceTypeId,
            brand: _brand,
            brandId: _brandId,
          );
      if (!mounted) return;
      Navigator.pop(
        context,
        DeviceModel(
          id: saved.id,
          name:
              saved.name.isEmpty || saved.name == 'Device' ? name : saved.name,
          serviceTypeId: saved.serviceTypeId.isEmpty
              ? widget.serviceTypeId
              : saved.serviceTypeId,
          brand: saved.brand.isEmpty ? _brand : saved.brand,
          brandId: saved.brandId.isEmpty ? _brandId : saved.brandId,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave =
        !_saving && _brandId.isNotEmpty && _name.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('Add model'),
      content: SizedBox(
        width: NexLayout.dialogWidth(context),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Added to the catalog under the chosen brand and this device type. Pick the brand right here — or add a new one — then name the model.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              const _AddLabel('Brand *'),
              Row(
                children: [
                  Expanded(
                    child: _AddDrop(
                      _brand.isEmpty ? 'Search brand' : _brand,
                      onTap: _pickBrand,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: OutlinedButton(
                      onPressed: _addBrand,
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        side: const BorderSide(color: Color(0xFFE3E5EB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Icon(Icons.add, size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const _AddLabel('Model name *'),
              _AddField(
                controller: _name,
                hint: 'e.g. S23 Ultra',
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: canSave ? _save : null,
          child: const Text('Add model'),
        ),
      ],
    );
  }
}

class _AddBrandDialog extends StatefulWidget {
  const _AddBrandDialog();

  @override
  State<_AddBrandDialog> createState() => _AddBrandDialogState();
}

class _AddBrandDialogState extends State<_AddBrandDialog> {
  final _name = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      nexToast(context, 'Enter a brand name.');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await context.read<ErpRepository>().saveBrand(name);
      if (!mounted) return;
      var brand = saved;
      if (brand.id.isEmpty) {
        final brands = await context.read<ErpRepository>().brandRecords(
              search: name,
            );
        brand = brands.cast<({String id, String name})?>().firstWhere(
                  (item) => item?.name.toLowerCase() == name.toLowerCase(),
                  orElse: () => null,
                ) ??
            brand;
      }
      if (!mounted) return;
      if (brand.id.isEmpty) {
        setState(() => _saving = false);
        nexToast(context, 'Brand saved, but it could not be selected.');
        return;
      }
      Navigator.pop(context, brand);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add brand'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Shared with Products — usable everywhere.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          _AddField(
            controller: _name,
            hint: 'e.g. Samsung',
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _name.text.trim().isEmpty ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Add brand'),
        ),
      ],
    );
  }
}

class _SimpleReasonDialog extends StatefulWidget {
  const _SimpleReasonDialog({required this.title});

  final String title;

  @override
  State<_SimpleReasonDialog> createState() => _SimpleReasonDialogState();
}

class _SimpleReasonDialogState extends State<_SimpleReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Reason'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

class _RequiredReasonDialog extends StatefulWidget {
  const _RequiredReasonDialog({
    required this.title,
    required this.message,
    required this.hint,
  });

  final String title;
  final String message;
  final String hint;

  @override
  State<_RequiredReasonDialog> createState() => _RequiredReasonDialogState();
}

class _RequiredReasonDialogState extends State<_RequiredReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _controller.text.trim().isNotEmpty;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.title.trim().isNotEmpty) ...[
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (widget.message.trim().isNotEmpty) ...[
              Text(
                widget.message,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: widget.hint.trim().isEmpty ? null : widget.hint,
                counterText: '',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ink,
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: FilledButton(
                      onPressed: ready
                          ? () =>
                              Navigator.pop(context, _controller.text.trim())
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFE8ECF2),
                        disabledForegroundColor: const Color(0xFF94A3B8),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      child: const Text('Confirm'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HandoffNoteDialog extends StatefulWidget {
  const _HandoffNoteDialog();

  @override
  State<_HandoffNoteDialog> createState() => _HandoffNoteDialogState();
}

class _HandoffNoteDialogState extends State<_HandoffNoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('Hand to next technician'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Everything you've recorded (spares, charges, notes) stays on this device. Note what you completed — optional — then hand it on; it goes back to Assign for the next technician to pick up.",
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: 'What did you complete? (optional)',
              counterText: '',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Hand off'),
        ),
      ],
    );
  }
}

class _UnresolvedNotesDialog extends StatefulWidget {
  const _UnresolvedNotesDialog({
    required this.unresolved,
    required this.canHandoff,
  });

  final List<DeviceComplaint> unresolved;
  final bool canHandoff;

  @override
  State<_UnresolvedNotesDialog> createState() => _UnresolvedNotesDialogState();
}

class _UnresolvedNotesDialogState extends State<_UnresolvedNotesDialog> {
  late final Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final complaint in widget.unresolved)
        complaint.id: TextEditingController(text: complaint.unresolvedReason),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _ready => widget.unresolved.every(
        (complaint) =>
            (_controllers[complaint.id]?.text.trim() ?? '').isNotEmpty,
      );

  Map<String, String> get _notes => {
        for (final complaint in widget.unresolved)
          complaint.id: _controllers[complaint.id]?.text.trim() ?? '',
      };

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
      contentPadding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      title: const Text(
        'Send to Quality Check',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: NexLayout.dialogWidth(context),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.unresolved.length} complaint${widget.unresolved.length > 1 ? 's are' : ' is'} still not resolved. Add a note against each — why it wasn\'t resolved. Required, and kept on the device.',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              for (final complaint in widget.unresolved) ...[
                Text(
                  complaint.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _controllers[complaint.id],
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 300,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFF7F8FA),
                    hintText:
                        "Why wasn't this resolved? (e.g. needs a part on order, customer declined)…",
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
      actions: [
        SizedBox(
          width: NexLayout.dialogWidth(context, preferred: 340),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.canHandoff)
                OutlinedButton(
                  onPressed: _ready
                      ? () => Navigator.pop(context, (
                            handoff: true,
                            notes: _notes,
                          ))
                      : null,
                  child: const Text('Hand to next technician'),
                ),
              if (widget.canHandoff) const SizedBox(height: 6),
              FilledButton(
                onPressed: _ready
                    ? () => Navigator.pop(context, (
                          handoff: false,
                          notes: _notes,
                        ))
                    : null,
                child: const Text('Move to next step'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerAdvanceSheet extends StatefulWidget {
  const _CustomerAdvanceSheet({
    required this.entryId,
    required this.branchId,
    required this.editable,
    required this.allBilled,
  });

  final String entryId;
  final String branchId;
  final bool editable;
  final bool allBilled;

  @override
  State<_CustomerAdvanceSheet> createState() => _CustomerAdvanceSheetState();
}

class _CustomerAdvanceSheetState extends State<_CustomerAdvanceSheet> {
  final _amount = TextEditingController();
  var _loading = true;
  var _saving = false;
  String? _error;
  var _ledger = const EntryAdvanceLedger();
  var _methods = <({String id, String name})>[];
  String _methodId = '';
  String _methodName = '';

  bool get _canCollect => widget.editable && !widget.allBilled;

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final ledger = await repo.entryAdvanceLedger(widget.entryId);
      var methods = <({String id, String name})>[];
      if (_canCollect) {
        methods = await repo.paymentMethods(branchId: widget.branchId);
      }
      if (!mounted) return;
      setState(() {
        _ledger = ledger;
        _methods = methods;
        if (_methodId.isNotEmpty &&
            methods.every((method) => method.id != _methodId)) {
          _methodId = '';
          _methodName = '';
        }
        _loading = false;
        _error = null;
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
    await nexPick(
      context,
      title: 'Payment method',
      options: [for (final method in _methods) method.name],
      onPick: (value) {
        final match = _methods.cast<({String id, String name})?>().firstWhere(
              (item) => item?.name == value,
              orElse: () => null,
            );
        setState(() {
          _methodName = value;
          _methodId = match?.id ?? '';
        });
      },
    );
  }

  Future<void> _collect() async {
    if (_methodId.isEmpty) {
      nexToast(context, 'Choose a payment method');
      return;
    }
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) {
      nexToast(context, 'Enter an amount');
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
            amount: amount,
          );
      if (!mounted) return;
      _amount.clear();
      nexToast(context, 'Advance collected');
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.86),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Customer advance',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        if (_ledger.collected > 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.soft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    text: 'Collected ',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: _money(_ledger.collected),
                                        style: const TextStyle(
                                          color: AppColors.ink,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text.rich(
                                  TextSpan(
                                    text: 'Available to apply ',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: _money(_ledger.remaining),
                                        style: const TextStyle(
                                          color: AppColors.ink,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (widget.allBilled) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.soft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'All devices on this job card are billed — any advance collected has been applied. There is nothing more to collect.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                        if (_canCollect) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Payment method',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          NexSelect(
                            value: _methodName,
                            hint: 'Cash / bank…',
                            icon: Icons.account_balance_wallet_outlined,
                            onTap: _saving ? null : _pickMethod,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Amount',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _amount,
                            enabled: !_saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              prefixText: '₹ ',
                              hintText: 'Amount',
                            ),
                          ),
                          const SizedBox(height: 12),
                          NexButton(
                            _saving ? 'Collecting…' : 'Collect advance',
                            icon: Icons.payments_outlined,
                            onPressed: _saving ? null : _collect,
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (_ledger.advances.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 36,
                                  color: AppColors.muted,
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'No advances yet',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Collect an advance above; it is set against the bill automatically.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (final row in _ledger.advances) ...[
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.line),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          row.receiptNo.isEmpty
                                              ? 'Receipt'
                                              : row.receiptNo,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        row.status,
                                        style: TextStyle(
                                          color: row.status == 'APPLIED'
                                              ? AppColors.muted
                                              : AppColors.success,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Amount ${_money(row.amount)}  ·  Remaining ${_money(row.remaining)}',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
