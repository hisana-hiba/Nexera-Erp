import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'package:provider/provider.dart';

import '../core/model/collect_bill.dart';
import '../core/model/details.dart';
import '../core/model/drafts.dart';
import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'kit.dart';

class WarrantyPage extends StatefulWidget {
  const WarrantyPage({
    super.key,
    this.deviceId = '',
    this.entryId = '',
    this.serviceNo = '',
    this.title = '',
    this.complaint = '',
    this.sourceIds = const [],
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String title;
  final String complaint;
  final List<String> sourceIds;

  @override
  State<WarrantyPage> createState() => _WarrantyPageState();
}

class _WarrantyPageState extends State<WarrantyPage> {
  var _complaint = true;
  var _parts = true;
  var _complaintDays = '30 days';
  var _partsDays = '90 days';
  var _loading = false;
  String? _error;
  final _devices = <_WarrantyDevice>[];

  bool get _entryWarranty =>
      widget.deviceId.trim().isNotEmpty ||
      widget.entryId.trim().isNotEmpty ||
      widget.serviceNo.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_entryWarranty) _load();
  }

  bool _inCollectBill(DeviceContext item) {
    final stage = item.device.stage;
    return item.device.cantRepair ||
        stage == DeviceStage.collectBill ||
        stage == DeviceStage.completed;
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
      final devices = <_WarrantyDevice>[];
      for (final item in detail.devices) {
        try {
          applyCantRepairActivity(
            item.device,
            await repo.itemActivity(item.device.id),
          );
        } catch (_) {}
        var status = '';
        try {
          final workflow = await repo.itemWorkflow(item.device.id);
          status = workflow.status.toUpperCase();
          if (status.contains('CANT_REPAIR') ||
              status.contains('CANNOT_REPAIR')) {
            item.device.cantRepair = true;
          }
          if (status.contains('DELIVER')) {
            item.device.stage = DeviceStage.completed;
          } else if (workflow.currentStageType.toUpperCase() == 'DELIVERY') {
            item.device.stage = item.device.stage == DeviceStage.completed
                ? DeviceStage.completed
                : DeviceStage.collectBill;
          }
        } catch (_) {}
        if (!_inCollectBill(item)) continue;
        final work = await repo.itemBillingWork(item.device.id);
        devices.add(
          _WarrantyDevice.from(item, work, detail.entry.serviceNo, status),
        );
      }
      if (!mounted) return;
      setState(() {
        _devices
          ..clear()
          ..addAll(devices);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _saveDevice(_WarrantyDevice device) async {
    if (!device.editable) {
      nexToast(context, 'Warranty cannot be changed after handover.');
      return;
    }
    if (device.claims.values.any(
      (claim) =>
          claim.isWarrantyClaim &&
          ((claim.warrantyPeriodValue ?? 0) < 1 ||
              (claim.warrantyPeriodUnit ?? '').isEmpty),
    )) {
      nexToast(
        context,
        'Set the warranty period for each selected warranty item',
      );
      return;
    }
    setState(() => device.saving = true);
    try {
      await context.read<ErpRepository>().saveWarrantyClaims(
            device.id,
            device.claims.values.toList(),
          );
      if (!mounted) return;
      setState(() {
        device.dirty = false;
        device.saving = false;
      });
      nexToast(context, 'Warranty saved for ${device.label}');
    } catch (error) {
      if (!mounted) return;
      setState(() => device.saving = false);
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_entryWarranty) return _entryWarrantyPage();
    return NexScaffold(
      title: 'Manage warranty',
      footer: NexButton(
        'Save coverage',
        onPressed: () async {
          if (widget.deviceId.isEmpty) {
            nexToast(
              context,
              'Open warranty from a device on the service entry.',
            );
            return;
          }
          final sourceIds =
              widget.sourceIds.where((id) => id.isNotEmpty).toList();
          if (sourceIds.isEmpty) {
            nexToast(
              context,
              'This device has no warranty claim lines to save.',
            );
            return;
          }
          try {
            await context
                .read<ErpRepository>()
                .saveBillingWarranty(widget.deviceId, [
              for (final id in sourceIds)
                (sourceId: id, isWarrantyClaim: _complaint || _parts),
            ]);
            if (!context.mounted) return;
            nexToast(context, 'Warranty coverage saved.');
            Navigator.pop(context);
          } catch (error) {
            if (!context.mounted) return;
            nexToast(context, '$error');
          }
        },
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title.isEmpty ? 'Device' : widget.title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const Text(
            'Warranty & return coverage',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Complaint coverage',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                NexCheckRow(
                  label: widget.complaint.isEmpty
                      ? 'Complaint coverage'
                      : widget.complaint,
                  value: _complaint,
                  onChanged: (v) => setState(() => _complaint = v),
                ),
                const Text(
                  'Duration',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                NexSelect(
                  value: _complaintDays,
                  onTap: () => nexPick(
                    context,
                    title: 'Duration',
                    options: const ['30 days', '60 days', '90 days'],
                    onPick: (v) => setState(() => _complaintDays = v),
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
                const Text(
                  'Parts coverage',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                NexCheckRow(
                  label: 'Parts coverage',
                  value: _parts,
                  onChanged: (v) => setState(() => _parts = v),
                ),
                const Text(
                  'Duration',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                NexSelect(
                  value: _partsDays,
                  onTap: () => nexPick(
                    context,
                    title: 'Duration',
                    options: const ['90 days', '180 days', '1 year'],
                    onPick: (v) => setState(() => _partsDays = v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: NexSelect(
              value: formatDate(DateTime.now()),
              icon: NexIcons.calendarTodayOutlined,
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Covered until',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                NexSelect(
                  value: _complaintDays,
                  icon: NexIcons.calendarTodayOutlined,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Warranty notes',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 6),
                TextField(decoration: InputDecoration(hintText: 'Notes')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entryWarrantyPage() {
    return NexScaffold(
      title: 'Manage warranty',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    NexButton('Retry', outline: true, onPressed: _load),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Set warranty coverage separately for each device in Collect & Bill',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    if (_devices.isEmpty)
                      const NexCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No devices in Collect & Bill',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Warranty can be managed here once a device reaches Collect & Bill.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final device in _devices) ...[
                        _deviceCard(device),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
    );
  }

  Widget _deviceCard(_WarrantyDevice device) {
    final empty = device.spares.isEmpty && device.complaints.isEmpty;
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.code,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      device.label,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const NexPill('Collect & Bill', tone: NexTone.blue),
            ],
          ),
          const SizedBox(height: 10),
          if (empty)
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No warranty items',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'This device has no parts or resolved complaints available for warranty.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            )
          else ...[
            if (!device.editable) ...[
              const Text(
                'Warranty cannot be changed after handover.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 8),
            ],
            for (final spare in device.spares)
              _claimRow(
                device: device,
                kind: 'Product',
                title: spare.productName,
                sourceId: spare.id,
              ),
            for (final complaint in device.complaints)
              _claimRow(
                device: device,
                kind: 'Complaint',
                title: complaint.title,
                sourceId: complaint.id,
              ),
            if (device.editable)
              Align(
                alignment: Alignment.centerRight,
                child: NexButton(
                  device.dirty ? 'Save warranty' : 'Warranty saved',
                  expand: false,
                  onPressed: !device.dirty || device.saving
                      ? null
                      : () => _saveDevice(device),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _claimRow({
    required _WarrantyDevice device,
    required String kind,
    required String title,
    required String sourceId,
  }) {
    final claim = device.claims[sourceId];
    final on = claim?.isWarrantyClaim ?? false;
    final value = claim?.warrantyPeriodValue ?? 1;
    final unit = (claim?.warrantyPeriodUnit ?? 'MONTH').toUpperCase();
    final until = warrantyUntil(DateTime.now(), value, unit);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NexPill(
                kind,
                tone: kind == 'Product' ? NexTone.blue : NexTone.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              Checkbox(
                value: on,
                onChanged: !device.editable
                    ? null
                    : (checked) {
                        setState(() {
                          device.claims[sourceId] = WarrantyClaim(
                            sourceId: sourceId,
                            isWarrantyClaim: checked ?? false,
                            warrantyPeriodValue: value,
                            warrantyPeriodUnit: unit,
                          );
                          device.dirty = true;
                        });
                      },
              ),
              const Text('Covered'),
            ],
          ),
          Row(
            children: [
              SizedBox(
                width: 64,
                child: TextFormField(
                  enabled: on && device.editable,
                  initialValue: '$value',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (text) {
                    final next = int.tryParse(text) ?? 1;
                    setState(() {
                      device.claims[sourceId] = WarrantyClaim(
                        sourceId: sourceId,
                        isWarrantyClaim: true,
                        warrantyPeriodValue: next < 1 ? 1 : next,
                        warrantyPeriodUnit: unit,
                      );
                      device.dirty = true;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: ['DAY', 'WEEK', 'MONTH', 'YEAR'].contains(unit)
                    ? unit
                    : 'MONTH',
                onChanged: !on || !device.editable
                    ? null
                    : (next) {
                        if (next == null) return;
                        setState(() {
                          device.claims[sourceId] = WarrantyClaim(
                            sourceId: sourceId,
                            isWarrantyClaim: true,
                            warrantyPeriodValue: value,
                            warrantyPeriodUnit: next,
                          );
                          device.dirty = true;
                        });
                      },
                items: const [
                  DropdownMenuItem(value: 'DAY', child: Text('Day')),
                  DropdownMenuItem(value: 'WEEK', child: Text('Week')),
                  DropdownMenuItem(value: 'MONTH', child: Text('Month')),
                  DropdownMenuItem(value: 'YEAR', child: Text('Year')),
                ],
              ),
              const Spacer(),
              Text(
                formatDate(until),
                style: TextStyle(
                  color: on ? AppColors.ink : AppColors.muted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WarrantyDevice {
  _WarrantyDevice({
    required this.id,
    required this.code,
    required this.label,
    required this.spares,
    required this.complaints,
    required this.claims,
    this.editable = true,
  });

  final String id;
  final String code;
  final String label;
  final List<BillingSpare> spares;
  final List<DeviceComplaint> complaints;
  final Map<String, WarrantyClaim> claims;
  final bool editable;
  var dirty = false;
  var saving = false;

  factory _WarrantyDevice.from(
    DeviceContext item,
    BillingWork work,
    String entryNo,
    String status,
  ) {
    final device = item.device;
    final saved = {
      for (final claim in work.warrantyClaims) claim.sourceId: claim,
    };
    final period = device.warrantyPeriodValue ?? 1;
    final unit = device.warrantyPeriodUnit.trim().isEmpty
        ? 'MONTH'
        : device.warrantyPeriodUnit.trim().toUpperCase();
    final claims = <String, WarrantyClaim>{};
    for (final spare in work.spares) {
      final existing = saved[spare.id];
      claims[spare.id] = WarrantyClaim(
        sourceId: spare.id,
        isWarrantyClaim: existing?.isWarrantyClaim ?? device.inWarranty,
        warrantyPeriodValue: existing?.warrantyPeriodValue ?? period,
        warrantyPeriodUnit: existing?.warrantyPeriodUnit ?? unit,
      );
    }
    final complaints = [
      for (final complaint in device.complaints)
        if (complaint.resolved && complaint.id.isNotEmpty) complaint,
    ];
    for (final complaint in complaints) {
      final existing = saved[complaint.id];
      final fromIntake = device.inWarranty ||
          complaint.warrantyStatus == 'COVERED' ||
          complaint.warrantyStatus == 'MANUAL';
      claims[complaint.id] = WarrantyClaim(
        sourceId: complaint.id,
        isWarrantyClaim: existing?.isWarrantyClaim ?? fromIntake,
        warrantyPeriodValue: existing?.warrantyPeriodValue ?? period,
        warrantyPeriodUnit: existing?.warrantyPeriodUnit ?? unit,
      );
    }
    final label = item.label.trim().isEmpty ? 'Device' : item.label.trim();
    final locked = device.stage == DeviceStage.completed ||
        status.contains('DELIVER') ||
        status.contains('CLOSED') ||
        status.contains('CANCEL');
    return _WarrantyDevice(
      id: device.id,
      code: entryNo.trim().isEmpty ? label : entryNo.trim(),
      label: label,
      spares: work.spares,
      complaints: complaints,
      claims: claims,
      editable: !locked,
    );
  }
}

class ServiceReturnsPage extends StatefulWidget {
  const ServiceReturnsPage({super.key});

  @override
  State<ServiceReturnsPage> createState() => _ServiceReturnsPageState();
}

class _ServiceReturnsPageState extends State<ServiceReturnsPage> {
  var _tab = 0;
  var _loading = true;
  String? _error;
  var _query = '';
  var _branch = '';
  var _branchId = '';
  var _branches = <Branch>[];
  List<ServiceReturn> _returns = [];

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
      final branches = _branches.isEmpty ? await repo.branches() : _branches;
      final selected = branches.cast<Branch?>().firstWhere(
            (branch) => branch?.id == _branchId || branch?.name == _branch,
            orElse: () => branches.isEmpty ? null : branches.first,
          );
      final returns = await repo.listReturns(branchId: selected?.id);
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _branch = selected?.name ?? '';
        _branchId = selected?.id ?? '';
        _returns = returns;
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
      for (final item in _returns)
        if (query.isEmpty ||
            item.returnNo.toLowerCase().contains(query) ||
            item.originalServiceNo.toLowerCase().contains(query) ||
            item.newServiceNo.toLowerCase().contains(query) ||
            item.customerName.toLowerCase().contains(query) ||
            item.deviceLabel.toLowerCase().contains(query) ||
            item.reason.toLowerCase().contains(query))
          if (item.branchName.isEmpty ||
              _branch.isEmpty ||
              item.branchName == _branch)
            if (_tab != 2 || item.refund != null)
              if (_tab != 1 || item.refund == null) item,
    ];
    return NexScaffold(
      title: 'Service returns',
      onRefresh: _load,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: FilledButton.icon(
            onPressed: () async {
              final repo = context.read<ErpRepository>();
              final host = context;
              final selected = await showReturnEntryPicker(host);
              if (!host.mounted || selected == null) return;
              final resolved = await repo.resolveReturnEligibility(selected);
              if (!host.mounted) return;
              nexOpenFull(host, NewReturnPage(initial: resolved));
            },
            icon: const Icon(NexIcons.add, size: 16),
            label: const Text('Create'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 38)),
          ),
        ),
      ],
      body: Column(
        children: [
          NexSelect(
            value: _branch.isEmpty ? 'Branch' : _branch,
            icon: NexIcons.storefrontOutlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branches.isEmpty
                  ? const ['No branches']
                  : [for (final branch in _branches) branch.name],
              onPick: (value) {
                final match = _branches.cast<Branch?>().firstWhere(
                      (branch) => branch?.name == value,
                      orElse: () => null,
                    );
                if (match == null || match.id == _branchId) return;
                setState(() {
                  _branch = match.name;
                  _branchId = match.id;
                });
                _load();
              },
            ),
          ),
          const SizedBox(height: 8),
          NexSearch(
            hint: 'Return no., original service or customer',
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 6),
          NexTabs(
            tabs: const ['All', 'Open', 'Refunded'],
            index: _tab,
            onChanged: (v) => setState(() => _tab = v),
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
              'No returns match.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            )
          else
            for (final item in visible)
              _ReturnCard(
                item.returnNo.isNotEmpty ? item.returnNo : item.newServiceNo,
                item.refund == null ? 'Open' : 'Refunded',
                item.refund == null ? NexTone.blue : NexTone.green,
                [
                  if (item.customerName.isNotEmpty) item.customerName,
                  if (item.deviceLabel.isNotEmpty) item.deviceLabel,
                  if (item.complaints.isNotEmpty)
                    item.complaints.join(', ')
                  else if (item.reason.isNotEmpty)
                    item.reason,
                ].join(' · '),
                item.originalServiceNo.isEmpty
                    ? 'Original service'
                    : 'Original service ${item.originalServiceNo}',
                '${formatDate(item.createdAt)}${item.refund == null ? '' : ' · ${money(item.refund!)}'}',
                () => nexOpenFull(context, ReturnDetailPage(summary: item)),
              ),
        ],
      ),
    );
  }
}

class _ReturnCard extends StatelessWidget {
  const _ReturnCard(
    this.code,
    this.status,
    this.tone,
    this.title,
    this.sub,
    this.date,
    this.onTap,
  );
  final String code;
  final String status;
  final NexTone tone;
  final String title;
  final String sub;
  final String date;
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
                  Wrap(
                    spacing: 6,
                    children: [
                      Text(
                        code,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      NexPill(status, tone: tone),
                    ],
                  ),
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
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
            const Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class NewReturnPage extends StatefulWidget {
  const NewReturnPage({super.key, this.initial});

  final ReturnEligibility? initial;

  @override
  State<NewReturnPage> createState() => _NewReturnPageState();
}

String returnEntryLabel(ReturnEligibility item) {
  final name = item.customerName.trim();
  if (name.isEmpty) return item.serviceNo;
  return '${item.serviceNo} - $name';
}

Future<ReturnEligibility?> showReturnEntryPicker(
  BuildContext context, {
  List<ReturnEligibility>? entries,
  ReturnEligibility? selected,
}) {
  return showModalBottomSheet<ReturnEligibility>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) =>
        _ReturnEntryPicker(entries: entries, selected: selected),
  );
}

bool sameReturnEntry(ReturnEligibility item, ReturnEligibility other) {
  if (other.deviceId.isNotEmpty && item.deviceId == other.deviceId) return true;
  return item.entryId == other.entryId &&
      item.serviceNo == other.serviceNo &&
      item.deviceLabel == other.deviceLabel;
}

class _ReturnEntryPicker extends StatefulWidget {
  const _ReturnEntryPicker({this.entries, this.selected});

  final List<ReturnEligibility>? entries;
  final ReturnEligibility? selected;

  @override
  State<_ReturnEntryPicker> createState() => _ReturnEntryPickerState();
}

class _ReturnEntryPickerState extends State<_ReturnEntryPicker> {
  final _search = TextEditingController();
  var _query = '';
  var _loading = false;
  String? _error;
  List<ReturnEligibility> _entries = [];

  @override
  void initState() {
    super.initState();
    final provided = widget.entries;
    if (provided != null && provided.isNotEmpty) {
      _entries = provided;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (_entries.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await context.read<ErpRepository>().eligibleReturns();
      if (!mounted) return;
      setState(() {
        _entries = rows;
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
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final item in _entries)
        if (query.isEmpty ||
            item.serviceNo.toLowerCase().contains(query) ||
            item.customerName.toLowerCase().contains(query) ||
            item.deviceLabel.toLowerCase().contains(query))
          item,
    ];
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.78;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SizedBox(
            height: maxHeight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text(
                    'Select service entry',
                    style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontWeight: FontWeight.w600, fontSize: 20),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    'Delivered services, shown as number and customer name.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search name or number',
                      prefixIcon: const Icon(
                        NexIcons.search,
                        color: AppColors.muted,
                      ),
                      filled: true,
                      fillColor: AppColors.field,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(child: _body(visible)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(List<ReturnEligibility> visible) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _error!,
          style: const TextStyle(
            color: AppColors.danger,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }
    if (visible.isEmpty) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(NexIcons.inboxOutlined, size: 36, color: AppColors.muted),
          SizedBox(height: 8),
          Text(
            'No data',
            style: TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: visible.length,
      separatorBuilder: (context, index) =>
          const Divider(height: 1, color: AppColors.line),
      itemBuilder: (context, index) {
        final item = visible[index];
        final current = widget.selected;
        final selected = current != null && sameReturnEntry(item, current);
        return Material(
          color: selected ? AppColors.fill : Colors.white,
          child: InkWell(
            onTap: () => Navigator.pop(context, item),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          returnEntryLabel(item),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        if (item.deviceLabel.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.deviceLabel,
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
                  Icon(
                    selected ? NexIcons.checkRounded : NexIcons.chevronRight,
                    color: selected ? AppColors.primary : AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

const _returnWarrantyOptions = <(String, String)>[
  ('COVERED', 'Warranty covered'),
  ('NOT_COVERED', 'No warranty'),
  ('EXPIRED', 'Expired'),
  ('MANUAL', 'Manual approval'),
];

String _returnWarrantyLabel(String value) {
  for (final option in _returnWarrantyOptions) {
    if (option.$1 == value) return option.$2;
  }
  return 'No warranty';
}

class _NewReturnPageState extends State<NewReturnPage> {
  var _refund = true;
  var _loading = true;
  var _factsLoading = false;
  var _creating = false;
  List<ReturnEligibility> _eligible = [];
  ReturnEligibility? _selected;
  ReturnFormFacts? _facts;
  var _savedComplaints = <({String id, String name})>[];
  final Set<String> _pickedIssues = {};
  final Map<String, String> _issueWarranty = {};
  final _complaint = TextEditingController();
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final rows = await repo.eligibleReturns();
      if (!mounted) return;
      final initial = widget.initial;
      var match = initial == null
          ? (rows.isEmpty ? null : rows.first)
          : rows.cast<ReturnEligibility?>().firstWhere(
                (item) => item != null && sameReturnEntry(item, initial),
                orElse: () => initial,
              );
      if (match != null &&
          match.deviceId.isEmpty &&
          initial != null &&
          initial.deviceId.isNotEmpty) {
        match = initial;
      }
      setState(() {
        _eligible = rows;
        _selected = match;
        _loading = false;
      });
      if (match != null) await _apply(match);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _apply(ReturnEligibility match) async {
    final repo = context.read<ErpRepository>();
    setState(() {
      _selected = match;
      _facts = null;
      _factsLoading = true;
      _savedComplaints = [];
      _pickedIssues.clear();
      _issueWarranty.clear();
    });
    try {
      final facts = await repo.returnFormFacts(match);
      var complaints = <({String id, String name})>[];
      if (facts.serviceTypeId.isNotEmpty) {
        try {
          complaints = await repo.typeComplaints(facts.serviceTypeId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _facts = facts;
        _selected = facts.eligibility;
        _savedComplaints = complaints;
        _factsLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _factsLoading = false);
    }
  }

  Future<void> _pickComplaint() async {
    final options = [
      for (final item in _savedComplaints)
        if (item.name.trim().isNotEmpty) item.name,
    ];
    if (options.isEmpty) {
      nexToast(context, 'No saved complaints for this device type.');
      return;
    }
    await nexPick(
      context,
      title: 'Complaint',
      options: options,
      onPick: (value) => setState(() => _complaint.text = value),
    );
  }

  @override
  void dispose() {
    _complaint.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _createReturn() async {
    if (_creating) return;
    final selected = _selected;
    if (selected == null) {
      nexToast(context, 'No completed device is eligible for return.');
      return;
    }
    final issues = _facts?.complaints ?? const <ReturnIssue>[];
    final picked = [
      for (final issue in issues)
        if (_pickedIssues.contains(issue.id)) issue,
    ];
    final typed = _complaint.text.trim();
    if (picked.isEmpty && typed.isEmpty) {
      nexToast(context, 'Select an original complaint.');
      return;
    }
    final drafts = [
      for (final issue in picked)
        ReturnComplaintDraft(
          text: issue.text,
          warrantyStatus: _issueWarranty[issue.id] ?? issue.defaultWarranty,
          originalComplaintId: issue.id,
          complaintId: issue.complaintId,
        ),
      if (typed.isNotEmpty)
        ReturnComplaintDraft(text: typed, warrantyStatus: 'NOT_COVERED'),
    ];
    final draft = ReturnDraft()
      ..deviceId = selected.deviceId
      ..reason = _reason.text.trim().isNotEmpty
          ? _reason.text.trim()
          : drafts.map((item) => item.text).join(', ')
      ..underWarranty = drafts.any((item) => item.warrantyStatus == 'COVERED')
      ..refund =
          _refund && selected.paidAmount > 0 ? selected.paidAmount : null;
    draft.complaintDrafts.addAll(drafts);
    setState(() => _creating = true);
    try {
      final created = await context.read<ErpRepository>().createReturn(draft);
      if (!mounted) return;
      nexToast(
        context,
        '${created.returnNo.isEmpty ? 'Return' : created.returnNo} created.',
      );
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const ServiceReturnsPage()),
        (route) => route.isFirst,
      );
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'New service return',
      onRefresh: _load,
      footer: NexButton(
        _creating ? 'Creating…' : 'Create return service',
        onPressed: _creating ? null : _createReturn,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service entry',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          if (_loading && _eligible.isEmpty && _selected == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            NexCard(
              child: NexSelect(
                value: _selected == null ? '' : returnEntryLabel(_selected!),
                hint: 'Select service entry',
                onTap: () async {
                  final match = await showReturnEntryPicker(
                    context,
                    entries: _loading ? null : _eligible,
                    selected: _selected,
                  );
                  if (!mounted || match == null) return;
                  await _apply(match);
                },
              ),
            ),
          if (!_loading && _eligible.isEmpty && _selected == null)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'No completed devices are eligible for return.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          if (_selected == null && !_loading && _eligible.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Select a delivered service to create a return.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          if (_selected != null) ...[
            const SizedBox(height: 10),
            if (_factsLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _CustomerCard(facts: _facts, selected: _selected!),
              const SizedBox(height: 8),
              _OriginalServiceCard(facts: _facts, selected: _selected!),
              const SizedBox(height: 8),
              _SelectedDeviceCard(facts: _facts, selected: _selected!),
            ],
            if (!_factsLoading) ...[
              const SizedBox(height: 8),
              const NexLabel('Original complaints'),
              if ((_facts?.complaints ?? const <ReturnIssue>[]).isEmpty)
                const Text(
                  'No original complaints on this device.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                )
              else
                for (final issue in _facts!.complaints) ...[
                  Row(
                    children: [
                      Checkbox(
                        value: _pickedIssues.contains(issue.id),
                        activeColor: AppColors.primary,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _pickedIssues.add(issue.id);
                              _issueWarranty[issue.id] = issue.defaultWarranty;
                            } else {
                              _pickedIssues.remove(issue.id);
                              _issueWarranty.remove(issue.id);
                            }
                          });
                        },
                      ),
                      Expanded(
                        child: Text(
                          issue.resolved
                              ? '${issue.text} · resolved'
                              : issue.text,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  if (_pickedIssues.contains(issue.id)) ...[
                    NexSelect(
                      value: _returnWarrantyLabel(
                        _issueWarranty[issue.id] ?? issue.defaultWarranty,
                      ),
                      hint: 'Warranty',
                      onTap: () => nexPick(
                        context,
                        title: 'Warranty',
                        options: [
                          for (final option in _returnWarrantyOptions)
                            option.$2,
                        ],
                        onPick: (label) {
                          final match = _returnWarrantyOptions
                              .cast<(String, String)?>()
                              .firstWhere(
                                (option) => option?.$2 == label,
                                orElse: () => null,
                              );
                          if (match == null) return;
                          setState(() => _issueWarranty[issue.id] = match.$1);
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
            ],
            const SizedBox(height: 8),
            const NexLabel('New complaint'),
            TextField(
              controller: _complaint,
              decoration: InputDecoration(
                hintText: 'Select or type a new return complaint',
                suffixIcon: IconButton(
                  onPressed: _factsLoading ? null : _pickComplaint,
                  icon: const Icon(NexIcons.keyboardArrowDownRounded, size: 16, color: AppColors.muted),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const NexLabel('Return reason'),
            TextField(
              controller: _reason,
              decoration: const InputDecoration(
                hintText: 'Why is this device coming back?',
              ),
            ),
            const SizedBox(height: 8),
            NexCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Refund (optional)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          _selected!.paidAmount > 0
                              ? 'Service charge ${money(_selected!.paidAmount)}'
                              : 'No service charge on this bill',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _refund,
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.primary,
                    onChanged: (v) => setState(() => _refund = v),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.facts, required this.selected});

  final ReturnFormFacts? facts;
  final ReturnEligibility selected;

  @override
  Widget build(BuildContext context) {
    final name =
        (facts?.eligibility.customerName ?? selected.customerName).trim();
    final code = facts?.customerCode.trim() ?? '';
    final phone = facts?.customerPhone.trim() ?? '';
    final email = facts?.customerEmail.trim() ?? '';
    final address = facts?.customerAddress.trim() ?? '';
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Customer', style: TextStyle(fontWeight: FontWeight.w700)),
          Text(
            name.isEmpty ? 'Customer' : name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (code.isNotEmpty)
            Text(code, style: const TextStyle(color: AppColors.muted)),
          if (phone.isNotEmpty) Text(phone),
          if (email.isNotEmpty)
            Text(
              email,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          if (address.isNotEmpty)
            Text(
              address,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _OriginalServiceCard extends StatelessWidget {
  const _OriginalServiceCard({required this.facts, required this.selected});

  final ReturnFormFacts? facts;
  final ReturnEligibility selected;

  @override
  Widget build(BuildContext context) {
    final billNo = selected.billNo?.trim() ?? '';
    final branch = facts?.branchName.trim() ?? '';
    final status = facts?.billStatus.trim() ?? '';
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Original service',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            selected.serviceNo.isEmpty ? 'Service' : selected.serviceNo,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (branch.isNotEmpty)
            Text(branch, style: const TextStyle(color: AppColors.muted)),
          Text(billNo.isEmpty ? 'No bill number' : 'Bill $billNo'),
          if (facts != null && (facts!.billPaid > 0 || facts!.billTotal > 0))
            Text(
              'Paid ${money(facts!.billPaid)}'
              '${facts!.billDue > 0 ? ' · Due ${money(facts!.billDue)}' : ''}',
            ),
          if (status.isNotEmpty)
            Text(
              status,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          if (selected.completedAt != null)
            Text(
              formatDate(selected.completedAt!),
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _SelectedDeviceCard extends StatelessWidget {
  const _SelectedDeviceCard({required this.facts, required this.selected});

  final ReturnFormFacts? facts;
  final ReturnEligibility selected;

  @override
  Widget build(BuildContext context) {
    final itemNo = facts?.itemNo.trim() ?? '';
    final type = facts?.serviceTypeName.trim() ?? '';
    final technician = facts?.technicianName.trim() ?? '';
    final collected = facts?.collectedItems ?? const <String>[];
    final lines =
        facts?.billedLines ?? const <({String label, double amount})>[];
    return NexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Selected device',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            itemNo.isEmpty ? selected.serviceNo : itemNo,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(
            selected.deviceLabel.isEmpty ? 'Device' : selected.deviceLabel,
            style: const TextStyle(color: AppColors.muted),
          ),
          if (type.isNotEmpty)
            Text(
              type,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          if (technician.isNotEmpty)
            Text(
              'Technician $technician',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          if (collected.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Collected items',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            for (final item in collected) Text(item),
          ],
          if (lines.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Billed', style: TextStyle(fontWeight: FontWeight.w600)),
            for (final line in lines)
              Text('${line.label} · ${money(line.amount)}'),
          ],
        ],
      ),
    );
  }
}

class ReturnDetailPage extends StatefulWidget {
  const ReturnDetailPage({super.key, required this.summary});

  final ServiceReturn summary;

  @override
  State<ReturnDetailPage> createState() => _ReturnDetailPageState();
}

class _ReturnDetailPageState extends State<ReturnDetailPage> {
  late ServiceReturn _item = widget.summary;
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = await context.read<ErpRepository>().getReturn(
            widget.summary,
          );
      if (!mounted) return;
      setState(() {
        _item = detail;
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

  String _text(String detail, String fallback) =>
      detail.trim().isNotEmpty ? detail : fallback;

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final item = _item;
    final branch = _text(item.branchName, summary.branchName);
    final device = _text(item.deviceLabel, summary.deviceLabel);
    final creditNote = _text(
      _text(item.creditNoteNo, summary.creditNoteNo),
      _text(item.returnNo, summary.returnNo),
    );
    final total = item.creditNoteTotal ??
        summary.creditNoteTotal ??
        item.refund ??
        summary.refund;
    return NexScaffold(
      title: creditNote.isEmpty ? 'Service return' : creditNote,
      onRefresh: _load,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          _ReturnFact('Branch', branch),
          _ReturnFact('Device', device),
          _ReturnFact('Credit note number', creditNote),
          _ReturnFact('Return date', formatDate(item.createdAt)),
          _ReturnFact('Credit note total', total == null ? '' : money(total)),
          if (_text(item.customerName, summary.customerName).isNotEmpty)
            _ReturnFact(
              'Customer',
              _text(item.customerName, summary.customerName),
            ),
          if (_text(
            item.originalServiceNo,
            summary.originalServiceNo,
          ).isNotEmpty)
            _ReturnFact(
              'Original service',
              _text(item.originalServiceNo, summary.originalServiceNo),
            ),
        ],
      ),
    );
  }
}

class _ReturnFact extends StatelessWidget {
  const _ReturnFact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class ReviewReturnPage extends StatelessWidget {
  const ReviewReturnPage({
    super.key,
    this.deviceId = '',
    this.customer = '',
    this.device = '',
    this.serviceNo = '',
    this.billNo = '',
    this.complaint = '',
    this.reason = '',
    this.condition = '',
    this.warranty = false,
    this.complaintDrafts = const [],
    this.amount = 0,
  });

  final String deviceId;
  final String customer;
  final String device;
  final String serviceNo;
  final String billNo;
  final String complaint;
  final String reason;
  final String condition;
  final bool warranty;
  final List<ReturnComplaintDraft> complaintDrafts;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Review service return',
      footer: NexButton(
        'Confirm return & refund',
        onPressed: () async {
          if (deviceId.isEmpty) {
            nexToast(context, 'Choose a completed device before confirming.');
            return;
          }
          final draft = ReturnDraft()
            ..deviceId = deviceId
            ..reason = reason.isNotEmpty ? reason : complaint
            ..underWarranty = warranty
            ..refund = amount > 0 ? amount : null;
          if (complaintDrafts.isNotEmpty) {
            draft.complaintDrafts.addAll(complaintDrafts);
          } else if (complaint.isNotEmpty) {
            draft.complaints.add(complaint);
          }
          try {
            final created = await context.read<ErpRepository>().createReturn(
                  draft,
                );
            if (!context.mounted) return;
            nexToast(
              context,
              '${created.returnNo.isEmpty ? 'Return' : created.returnNo} confirmed.',
            );
            Navigator.of(context).popUntil((route) => route.isFirst);
          } catch (error) {
            if (!context.mounted) return;
            nexToast(context, '$error');
          }
        },
      ),
      body: Column(
        children: [
          NexCard(
            child: Row(
              children: [
                const Icon(NexIcons.personOutline),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.isEmpty ? 'Customer' : customer,
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
                Text(
                  device.isEmpty ? 'Device' : device,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(serviceNo),
                Text(
                  billNo.isEmpty ? 'No original bill' : 'Original bill $billNo',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (complaintDrafts.isEmpty)
                  Text(
                    complaint.isEmpty ? 'No complaint recorded' : complaint,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  )
                else
                  for (final item in complaintDrafts)
                    Text(
                      '${item.text} · ${_returnWarrantyLabel(item.warrantyStatus)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                if (reason.isNotEmpty)
                  Text(reason, style: const TextStyle(color: AppColors.muted)),
                if (complaintDrafts.isEmpty)
                  Text(
                    warranty ? 'In warranty' : 'Out of warranty',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (condition.isNotEmpty) ...[
            NexCard(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Returned spare',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  NexPill(condition, tone: NexTone.amber),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          NexCard(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Cash refund',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  money(amount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Refund from',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('Recorded on the return'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexInfo('This return stays linked to the original service.'),
          NexLink(
            'Edit details',
            icon: NexIcons.editOutlined,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
