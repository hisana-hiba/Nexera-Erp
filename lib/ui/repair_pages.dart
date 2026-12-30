import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'job_pages.dart';
import 'kit.dart';
import 'qc_pages.dart';
import 'request_pages.dart';

class RepairPage extends StatefulWidget {
  const RepairPage(
      {super.key, this.deviceId = '', this.title = '', this.technician = ''});

  final String deviceId;
  final String title;
  final String technician;

  @override
  State<RepairPage> createState() => _RepairPageState();
}

class _RepairPageState extends State<RepairPage> {
  var _loading = false;
  String _heading = '';
  String _tech = '';
  String _notes = '';
  var _spares = 0;
  var _consumables = 0;
  var _charges = 0.0;
  List<DeviceComplaint> _complaints = [];
  List<SpareRequest> _spareRequests = [];

  @override
  void initState() {
    super.initState();
    _heading = widget.title;
    _tech = widget.technician;
    _load();
  }

  Future<void> _load() async {
    if (widget.deviceId.isEmpty) return;
    setState(() => _loading = true);
    try {
      final detail =
          await context.read<ErpRepository>().getDevice(widget.deviceId);
      if (!mounted) return;
      final charges = detail.device.charges.where((charge) =>
          charge.kind != ChargeKind.part &&
          charge.kind != ChargeKind.consumable);
      setState(() {
        _heading = '${detail.entry.serviceNo} · ${detail.model.name}';
        _tech = detail.technician?.name ?? widget.technician;
        _notes = detail.device.diagnosis.isNotEmpty
            ? detail.device.diagnosis
            : (detail.device.notes.isEmpty
                ? ''
                : detail.device.notes.last.text);
        _complaints = detail.device.complaints;
        _spareRequests = [
          for (final request in detail.spareRequests)
            if (request.status != SpareRequestStatus.cancelled) request,
        ];
        _spares = _spareRequests.length;
        _consumables =
            detail.parts.where((part) => part.productName.isNotEmpty).length;
        _charges = charges.fold(0, (sum, charge) => sum + charge.amount);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleComplaint(DeviceComplaint complaint) async {
    final next = !complaint.resolved;
    setState(() => complaint.resolved = next);
    if (widget.deviceId.isEmpty || complaint.id.isEmpty) return;
    try {
      await context
          .read<ErpRepository>()
          .setComplaintResolution(widget.deviceId, complaint.id, next, '');
    } catch (error) {
      if (!mounted) return;
      setState(() => complaint.resolved = !next);
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Repair',
      onRefresh: _load,
      footer: _spareRequests
              .any((request) => request.status == SpareRequestStatus.pending)
          ? const NexInfo(
              'Next stage locked until spare approval. Resolve pending spare requests before moving to Quality Check.',
              tone: NexTone.amber,
            )
          : NexButton('Choose repair outcome',
              onPressed: () => nexOpenFull(
                  context,
                  RepairOutcomePage(
                      deviceId: widget.deviceId, title: _heading))),
      body: Column(
        children: [
          NexCard(
            child: Row(
              children: [
                const _SoftIcon(Icons.laptop_mac_outlined, soft: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_heading.isEmpty ? 'Device' : _heading,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(_tech.isEmpty ? 'Technician' : _tech,
                          style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                NexLink('Change',
                    onTap: () => nexOpen(context, const MyJobsPage())),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('3 of 6 · Repair',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(
              value: 0.5,
              minHeight: 8,
              color: AppColors.primary,
              backgroundColor: Color(0xFFE6E8EE),
            ),
          ),
          const SizedBox(height: 12),
          NexCard(
            onTap: () => nexOpenFull(context, const JobDetailsPage()),
            child: const Row(
              children: [
                Icon(Icons.description_outlined, size: 20, color: Color(0xFF3A4150)),
                SizedBox(width: 10),
                Expanded(child: Text('Job details & history', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                Icon(Icons.chevron_right, color: Color(0xFFC5CAD3)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                        child: Text('Repair checklist',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16))),
                    Text(
                      _complaints.isEmpty
                          ? 'No complaints'
                          : '${_complaints.where((item) => item.resolved).length} of ${_complaints.length} complete',
                      style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_loading)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()))
                else if (_complaints.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No complaints recorded.',
                        style: TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600)),
                  )
                else
                  for (final complaint in _complaints) ...[
                    InkWell(
                      onTap: () => _toggleComplaint(complaint),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Icon(
                              complaint.resolved
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              size: 22,
                              color: complaint.resolved
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFC5CAD3),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(complaint.title,
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700))),
                            if (!complaint.resolved)
                              _PinkAction(
                                  'Add reason',
                                  () => nexOpenFull(
                                      context,
                                      RepairNotesPage(
                                          deviceId: widget.deviceId,
                                          title: _heading)))
                            else
                              const NexPill('Resolved', tone: NexTone.green),
                          ],
                        ),
                      ),
                    ),
                    const Divider(
                        height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                  ],
                const Divider(
                    height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _PinkAction(
                      '+ Request complaint',
                      () => nexOpenFull(
                          context,
                          RequestComplaintPage(
                              deviceId: widget.deviceId, title: _heading))),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                        child: Text('Technician notes',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16))),
                    InkWell(
                      onTap: () => nexOpenFull(
                          context,
                          RepairNotesPage(
                              deviceId: widget.deviceId, title: _heading)),
                      child: const Icon(Icons.edit_outlined,
                          size: 18, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(_notes.isEmpty ? 'No notes yet.' : _notes,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w500)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(
                      height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                _PinkAction(
                    '+ Add note',
                    () => nexOpenFull(
                        context,
                        RepairNotesPage(
                            deviceId: widget.deviceId, title: _heading))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                _RepairLink(
                    const Icon(Icons.inventory_2_outlined,
                        size: 20, color: Color(0xFF3A4150)),
                    'Spares',
                    NexPill('$_spares', tone: NexTone.blue),
                    () => nexOpenFull(
                        context,
                        PartsChargesPage(
                            deviceId: widget.deviceId, title: _heading))),
                if (_spareRequests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('No spare requests.',
                          style:
                              TextStyle(color: AppColors.muted, fontSize: 13)),
                    ),
                  )
                else
                  for (final request in _spareRequests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              [
                                request.productName,
                                if (request.unitPrice > 0)
                                  money(request.unitPrice),
                                '× ${request.qty <= 0 ? 1 : request.qty}',
                              ].join(' · '),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          NexPill(
                            spareStatusLabel(request.status),
                            tone: request.status == SpareRequestStatus.fulfilled
                                ? NexTone.green
                                : request.status == SpareRequestStatus.rejected
                                    ? NexTone.red
                                    : NexTone.amber,
                          ),
                          if (request.status == SpareRequestStatus.pending &&
                              request.id.isNotEmpty)
                            TextButton(
                              onPressed: () async {
                                try {
                                  await context
                                      .read<ErpRepository>()
                                      .cancelSpare(request.id);
                                  if (!mounted) return;
                                  nexToast(context, 'Spare request cancelled.');
                                  await _load();
                                } catch (error) {
                                  if (!mounted) return;
                                  nexToast(context, '$error');
                                }
                              },
                              child: const Text('Cancel'),
                            ),
                        ],
                      ),
                    ),
                const Divider(
                    height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                _RepairLink(
                    const Icon(Icons.medication_outlined,
                        size: 20, color: Color(0xFF3A4150)),
                    'Consumables',
                    NexPill('$_consumables', tone: NexTone.green),
                    () => nexOpenFull(
                        context,
                        PartsChargesPage(
                            deviceId: widget.deviceId, title: _heading))),
                const Divider(
                    height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                _RepairLink(
                    const _CoinsIcon(),
                    'Service charges',
                    NexPill(money(_charges), tone: NexTone.amber),
                    () => nexOpenFull(
                        context,
                        PartsChargesPage(
                            deviceId: widget.deviceId, title: _heading))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RepairNotesPage extends StatefulWidget {
  const RepairNotesPage({super.key, this.deviceId = '', this.title = ''});

  final String deviceId;
  final String title;

  @override
  State<RepairNotesPage> createState() => _RepairNotesPageState();
}

class _RepairNotesPageState extends State<RepairNotesPage> {
  final _diagnosis = TextEditingController();
  final _work = TextEditingController();
  final _reason = TextEditingController();
  var _resolved = false;
  var _complaint = '';

  @override
  void dispose() {
    _diagnosis.dispose();
    _work.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Repair notes',
      footer: NexButton('Save notes', onPressed: () async {
        final text = [_diagnosis.text, _work.text, _reason.text]
            .where((line) => line.trim().isNotEmpty)
            .join('\n');
        if (widget.deviceId.isEmpty || text.trim().isEmpty) {
          nexToast(context, 'Add a note for this device.');
          return;
        }
        try {
          await context
              .read<ErpRepository>()
              .addNote(widget.deviceId, text.trim());
          if (!context.mounted) return;
          nexToast(context, 'Notes saved.');
          Navigator.pop(context);
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexCard(
            child: Row(
              children: [
                const _SoftIcon(Icons.laptop_mac_outlined),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(widget.title.isEmpty ? 'Device' : widget.title,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Complaint',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _DropBox(
                  _complaint,
                  onTap: () => nexPick(
                    context,
                    title: 'Complaint',
                    options: _complaint.isEmpty
                        ? const ['No complaint recorded']
                        : [_complaint],
                    onPick: (value) => setState(() => _complaint = value),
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
                const Text('Diagnosis',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _BoxField(controller: _diagnosis),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Work performed',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _BoxField(controller: _work),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _Toggle('Resolved', _resolved,
                      () => setState(() => _resolved = true))),
              const SizedBox(width: 8),
              Expanded(
                  child: _Toggle('Unresolved', !_resolved,
                      () => setState(() => _resolved = false))),
            ],
          ),
          if (!_resolved) ...[
            const SizedBox(height: 14),
            const Text('Reason unresolved *',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            _BoxField(controller: _reason),
            const SizedBox(height: 6),
            const Text('This reason stays with the complaint.',
                style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500)),
          ],
          const SizedBox(height: 12),
          NexCard(
            onTap: () =>
                nexToast(context, '2 earlier notes on this complaint.'),
            child: const Row(
              children: [
                Icon(Icons.description_outlined,
                    size: 18, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                    child: Text('Previous notes (2)',
                        style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800))),
                Icon(Icons.chevron_right, color: Color(0xFFC5CAD3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.label, this.on, this.tap);
  final String label;
  final bool on;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: tap,
      style: OutlinedButton.styleFrom(
        foregroundColor: on ? AppColors.primary : AppColors.ink,
        backgroundColor: on ? const Color(0xFFFFF1F4) : Colors.white,
        side:
            BorderSide(color: on ? AppColors.primary : const Color(0xFFE3E5EB)),
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

class PartsChargesPage extends StatefulWidget {
  const PartsChargesPage({
    super.key,
    this.deviceId = '',
    this.title = '',
    this.branchId = '',
  });

  final String deviceId;
  final String title;
  final String branchId;

  @override
  State<PartsChargesPage> createState() => _PartsChargesPageState();
}

class _BranchProduct {
  const _BranchProduct(
      this.id, this.name, this.price, this.stock, this.warehouse);
  final String id;
  final String name;
  final double price;
  final int stock;
  final String warehouse;

  String get money => '₹${price.toStringAsFixed(2)}';
  String get stockLabel => stock > 0 ? '$stock in stock' : 'Out of stock';
}

class _MaterialLine {
  const _MaterialLine(this.name, this.qty, this.amount,
      {this.detail = '', this.used = false});
  final String name;
  final int qty;
  final String amount;
  final String detail;
  final bool used;
}

class _PartsChargesPageState extends State<PartsChargesPage> {
  var _qty = 1;
  var _charge = '';
  var _batch = 'Select batch';
  var _batchId = '';
  var _branchId = '';
  var _saving = false;
  _BranchProduct? _spare;
  _BranchProduct? _consumable;
  final _spares = <_MaterialLine>[];
  var _spareRequests = <SpareRequest>[];
  var _batches = <({String id, String label, int qty, double price})>[];
  final _consumables = <_MaterialLine>[];
  var _catalog = <_BranchProduct>[];
  var _supplies = <_BranchProduct>[];

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<String> _resolveBranchId() async {
    if (widget.branchId.trim().isNotEmpty) return widget.branchId.trim();
    final sessionBranch = context.read<SessionViewModel>().branchId ?? '';
    if (sessionBranch.trim().isNotEmpty) return sessionBranch.trim();
    try {
      final branches = await context.read<ErpRepository>().branches();
      if (branches.isNotEmpty) return branches.first.id;
    } catch (_) {}
    return '';
  }

  Future<void> _loadCatalog() async {
    final repo = context.read<ErpRepository>();
    final branchId = await _resolveBranchId();
    if (!mounted) return;
    var requests = const <SpareRequest>[];
    if (widget.deviceId.isNotEmpty) {
      try {
        requests = await repo.itemSpareRequests(widget.deviceId);
      } catch (_) {}
    }
    var spares = const <CatalogProduct>[];
    var supplies = const <CatalogProduct>[];
    var existing = const <PartIssue>[];
    try {
      spares = await repo.searchProducts('', branchId, ProductKind.spare);
      supplies =
          await repo.searchProducts('', branchId, ProductKind.consumable);
      if (widget.deviceId.isNotEmpty) {
        existing = await repo.itemConsumables(widget.deviceId);
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _branchId = branchId;
      _spareRequests = [
        for (final request in requests)
          if (request.status != SpareRequestStatus.cancelled) request,
      ];
      _catalog = [
        for (final item in spares)
          _BranchProduct(
              item.id, item.name, item.price, item.stockAt(branchId), item.sku),
      ];
      _supplies = [
        for (final item in supplies)
          _BranchProduct(
              item.id, item.name, item.price, item.stockAt(branchId), item.sku),
      ];
      _consumables
        ..clear()
        ..addAll([
          for (final item in existing)
            if (item.productName.trim().isNotEmpty)
              _MaterialLine(
                item.productName,
                item.qtyIssued <= 0 ? 1 : item.qtyIssued,
                '₹${item.unitPrice.toStringAsFixed(2)}',
                detail: 'Internal use',
              ),
        ]);
    });
  }

  Future<void> _loadBatches(String productId) async {
    try {
      final batches = await context.read<ErpRepository>().availableSpareBatches(
            productId,
            _branchId,
          );
      if (!mounted) return;
      setState(() {
        _batches = [
          for (final batch in batches)
            if (batch.qty > 0) batch,
        ];
        if (_batches.isEmpty) {
          _batch = 'No open batches for this product';
          _batchId = '';
        } else if (_batches.length == 1) {
          _batch = _batches.first.label;
          _batchId = _batches.first.id;
        } else {
          _batch = 'Select batch';
          _batchId = '';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _batches = [];
        _batch = 'Select batch';
        _batchId = '';
      });
    }
  }

  Future<void> _submitSpareRequest() async {
    final spare = _spare;
    if (widget.deviceId.isEmpty) {
      nexToast(context, 'Open this screen from a device to request a spare.');
      return;
    }
    if (spare == null || spare.id.isEmpty) {
      nexToast(context, 'Choose a product for this device.');
      return;
    }
    if (_batches.isNotEmpty && _batchId.isEmpty) {
      nexToast(context, 'Select a batch.');
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<ErpRepository>().requestSpare(
            widget.deviceId,
            spare.id,
            _qty,
            _charge,
            preferredBatchId: _batchId,
          );
      if (!mounted) return;
      nexToast(context, 'Spare requested.');
      setState(() {
        _spare = null;
        _qty = 1;
        _batch = 'Select batch';
        _batchId = '';
        _batches = [];
      });
      await _loadCatalog();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<_BranchProduct?> _pickProduct({
    required String title,
    required String empty,
    required List<_BranchProduct> options,
  }) {
    return showModalBottomSheet<_BranchProduct>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) {
        var query = '';
        return StatefulBuilder(
          builder: (context, setSheet) {
            final shown = options
                .where((item) => item.name
                    .toLowerCase()
                    .contains(query.trim().toLowerCase()))
                .toList();
            return Padding(
              padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  TextField(
                    autofocus: true,
                    onChanged: (value) => setSheet(() => query = value),
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search), hintText: 'Search'),
                  ),
                  const SizedBox(height: 8),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(empty,
                          style: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600)),
                    )
                  else
                    for (final item in shown)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                            '${item.stockLabel}${item.warehouse.isEmpty ? '' : ' · ${item.warehouse}'} · ${item.money}'),
                        trailing: NexPill(
                            item.stock > 0 ? 'In stock' : 'Out of stock',
                            tone: item.stock > 0 ? NexTone.green : NexTone.red),
                        onTap: () => Navigator.pop(sheetContext, item),
                      ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Parts & charges',
      onRefresh: _loadCatalog,
      footer: NexButton('Save items',
          onPressed: _saving
              ? null
              : () async {
                  if (widget.deviceId.isEmpty) {
                    nexToast(context,
                        'Open this screen from a device to save items.');
                    return;
                  }
                  try {
                    final repo = context.read<ErpRepository>();
                    if (_spare != null && _spare!.id.isNotEmpty) {
                      if (_batches.isNotEmpty && _batchId.isEmpty) {
                        nexToast(context, 'Select a batch.');
                        return;
                      }
                      await repo.requestSpare(
                        widget.deviceId,
                        _spare!.id,
                        _qty,
                        _charge,
                        preferredBatchId: _batchId,
                      );
                    }
                    if (_consumable != null && _consumable!.id.isNotEmpty) {
                      await repo.addConsumable(
                          widget.deviceId, _consumable!.id, 1);
                    }
                    if (!context.mounted) return;
                    nexToast(context, 'Items saved on this device.');
                    Navigator.pop(context);
                  } catch (error) {
                    if (!context.mounted) return;
                    nexToast(context, '$error');
                  }
                }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.laptop_mac_outlined,
                  size: 20, color: Color(0xFF3A4150)),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(widget.title.isEmpty ? 'Device' : widget.title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 12),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined,
                        size: 20, color: Color(0xFF3A4150)),
                    const SizedBox(width: 8),
                    const Expanded(
                        child: Text('Spare parts',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16))),
                    _PinkAction('+ Request spare', () async {
                      final picked = await _pickProduct(
                          title: 'Search branch product',
                          empty: 'No service products',
                          options: _catalog);
                      if (!mounted || picked == null) return;
                      setState(() {
                        _spare = picked;
                        _qty = 1;
                        _batch = 'Select batch';
                        _batchId = '';
                      });
                      await _loadBatches(picked.id);
                    }),
                  ],
                ),
                const SizedBox(height: 8),
                if (_spareRequests.isEmpty && _spares.isEmpty)
                  const Text('No spares recorded.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13))
                else ...[
                  for (final request in _spareRequests) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              request.productName,
                              if (request.unitPrice > 0)
                                '₹${request.unitPrice.toStringAsFixed(2)}',
                              '× ${request.qty <= 0 ? 1 : request.qty}',
                            ].join(' · '),
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                        NexPill(
                          spareStatusLabel(request.status),
                          tone: request.status == SpareRequestStatus.fulfilled
                              ? NexTone.green
                              : request.status == SpareRequestStatus.rejected
                                  ? NexTone.red
                                  : NexTone.amber,
                        ),
                        if (request.status == SpareRequestStatus.pending &&
                            request.id.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              try {
                                await context
                                    .read<ErpRepository>()
                                    .cancelSpare(request.id);
                                if (!mounted) return;
                                nexToast(context, 'Spare request cancelled.');
                                await _loadCatalog();
                              } catch (error) {
                                if (!mounted) return;
                                nexToast(context, '$error');
                              }
                            },
                            child: const Text('Cancel'),
                          ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(
                          height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                    ),
                  ],
                  for (final line in _spares) ...[
                    Row(
                      children: [
                        Expanded(
                            child: Text('${line.name} × ${line.qty}',
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700))),
                        Text(line.amount,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    if (line.detail.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      NexPill(line.detail,
                          tone: line.used ? NexTone.green : NexTone.amber),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(
                          height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                    ),
                  ],
                ],
                const Text('Product',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                _DropBox(
                  _spare == null ? 'Search branch product…' : _spare!.name,
                  onTap: () async {
                    final picked = await _pickProduct(
                        title: 'Search branch product',
                        empty: 'No service products',
                        options: _catalog);
                    if (!mounted || picked == null) return;
                    setState(() {
                      _spare = picked;
                      _qty = 1;
                      _batch = 'Select batch';
                      _batchId = '';
                    });
                    await _loadBatches(picked.id);
                  },
                ),
                if (_spare != null) ...[
                  const SizedBox(height: 8),
                  Text('${_spare!.money} each · ${_spare!.stockLabel}',
                      style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                  if (_spare!.warehouse.isNotEmpty)
                    Text(_spare!.warehouse,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                          child: Text('Quantity',
                              style: TextStyle(fontWeight: FontWeight.w800))),
                      _QtyBtn(Icons.remove,
                          onTap: () =>
                              setState(() => _qty = (_qty - 1).clamp(1, 99))),
                      const SizedBox(width: 6),
                      Text('$_qty',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(width: 6),
                      _QtyBtn(Icons.add,
                          pink: true,
                          onTap: () =>
                              setState(() => _qty = (_qty + 1).clamp(1, 99))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('Batch',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  _DropBox(
                    _batch,
                    onTap: () {
                      if (_batches.isEmpty) {
                        nexToast(context, 'No open batches for this product.');
                        return;
                      }
                      nexPick(
                        context,
                        title: 'Select batch',
                        options: [for (final batch in _batches) batch.label],
                        onPick: (value) {
                          final match =
                              _batches.where((batch) => batch.label == value);
                          setState(() {
                            _batch = value;
                            _batchId = match.isEmpty ? '' : match.first.id;
                          });
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  NexInfo(
                    _spare!.stock > 0
                        ? 'Available in this branch. ${_spare!.stock} in stock.'
                        : 'Out of stock in this branch. The request can still be submitted for approval or purchase.',
                    tone: _spare!.stock > 0 ? NexTone.green : NexTone.amber,
                  ),
                  const SizedBox(height: 8),
                  NexButton(
                    _saving ? 'Requesting…' : 'Submit request',
                    onPressed: _saving ? null : _submitSpareRequest,
                  ),
                ],
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => nexOpenFull(context, const ReturnUnusedPage()),
                  child: const Text(
                    'Return unused part',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.primary,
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
                Row(
                  children: [
                    const Icon(Icons.water_drop_outlined,
                        size: 20, color: Color(0xFF3A4150)),
                    const SizedBox(width: 8),
                    const Expanded(
                        child: Text('Consumables',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16))),
                    _PinkAction('Add consumable', () async {
                      final picked = await _pickProduct(
                          title: 'Search consumable',
                          empty: 'No consumable products',
                          options: _supplies);
                      if (!mounted || picked == null) return;
                      setState(() => _consumable = picked);
                    }),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('Select a consumable used during this repair.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 8),
                if (_consumables.isEmpty)
                  const Text('No consumables recorded.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13))
                else
                  for (final line in _consumables)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                              child: Text('${line.name} × ${line.qty}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))),
                          const NexPill('Internal use', tone: NexTone.blue),
                        ],
                      ),
                    ),
                const SizedBox(height: 10),
                const Text('Consumable',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                _DropBox(
                  _consumable == null
                      ? 'Search consumable…'
                      : _consumable!.name,
                  onTap: () async {
                    final picked = await _pickProduct(
                        title: 'Search consumable',
                        empty: 'No consumable products',
                        options: _supplies);
                    if (!mounted || picked == null) return;
                    setState(() => _consumable = picked);
                  },
                ),
                if (_consumable != null) ...[
                  const SizedBox(height: 8),
                  Text('${_consumable!.stockLabel} · ${_consumable!.warehouse}',
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  NexButton(
                    'Add consumable',
                    onPressed: () async {
                      final product = _consumable;
                      if (product == null || product.id.isEmpty) return;
                      try {
                        if (widget.deviceId.isNotEmpty) {
                          await context.read<ErpRepository>().addConsumable(
                                widget.deviceId,
                                product.id,
                                1,
                              );
                        }
                        if (!context.mounted) return;
                        setState(() {
                          _consumables.add(
                            _MaterialLine(
                              product.name,
                              1,
                              product.money,
                              detail: 'Internal use',
                            ),
                          );
                          _consumable = null;
                        });
                        nexToast(context,
                            '${product.name} added to the consumable list.');
                      } catch (error) {
                        if (!context.mounted) return;
                        nexToast(context, '$error');
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.build_outlined,
                        size: 20, color: Color(0xFF3A4150)),
                    SizedBox(width: 8),
                    Text('Service charge',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 10),
                _DropBox(
                  _charge.isEmpty ? 'Select service charge' : _charge,
                  onTap: () => nexPick(
                    context,
                    title: 'Service charge',
                    options: const ['Battery replacement', 'Diagnostic only'],
                    onPick: (value) => setState(() => _charge = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexCard(
            child: Row(
              children: [
                Expanded(
                    child: Text('Billable subtotal',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800))),
                Text('₹2,500.00',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RepairOutcomePage extends StatefulWidget {
  const RepairOutcomePage({super.key, this.deviceId = '', this.title = ''});

  final String deviceId;
  final String title;

  @override
  State<RepairOutcomePage> createState() => _RepairOutcomePageState();
}

class _RepairOutcomePageState extends State<RepairOutcomePage> {
  final _note = TextEditingController();
  var _choice = 0;
  var _pendingSpares = false;
  static const _labels = [
    'Send to Quality Check',
    'Send for unrepaired return',
    'Transfer device',
    'Send handoff',
  ];

  @override
  void initState() {
    super.initState();
    _loadPendingSpares();
  }

  Future<void> _loadPendingSpares() async {
    if (widget.deviceId.isEmpty) return;
    try {
      final requests = await context
          .read<ErpRepository>()
          .itemSpareRequests(widget.deviceId);
      if (!mounted) return;
      setState(() {
        _pendingSpares = requests.any(
          (request) => request.status == SpareRequestStatus.pending,
        );
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Repair outcome',
      footer: _pendingSpares && (_choice == 0 || _choice == 1)
          ? const NexInfo(
              'Next stage locked until spare approval. Resolve pending spare requests before moving to Quality Check.',
              tone: NexTone.amber,
            )
          : NexButton(_labels[_choice], onPressed: () async {
              if (_choice == 0) {
                if (widget.deviceId.isNotEmpty) {
                  final proceed = await confirmConsumablesBeforeQc(context,
                      deviceId: widget.deviceId);
                  if (!proceed || !context.mounted) return;
                  try {
                    await context
                        .read<ErpRepository>()
                        .submitRepaired(widget.deviceId);
                  } catch (error) {
                    if (!context.mounted) return;
                    nexToast(context, '$error');
                    return;
                  }
                }
                if (!context.mounted) return;
                nexOpenFull(
                    context,
                    QcChecklistPage(
                        deviceId: widget.deviceId, title: widget.title));
              }
              if (_choice == 1) {
                final done =
                    await Navigator.of(context, rootNavigator: true).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => CannotRepairPage(
                      deviceId: widget.deviceId,
                      title: widget.title,
                    ),
                  ),
                );
                if (!context.mounted) return;
                if (done == true) Navigator.of(context).pop();
              }
              if (_choice == 2 || _choice == 3) {
                nexOpenFull(
                    context,
                    TransferDevicePage(
                        deviceId: widget.deviceId, title: widget.title));
              }
            }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.laptop_mac_outlined,
                    size: 22, color: Color(0xFF3A4150)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title.isEmpty ? 'Device' : widget.title,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      const NexPill('Ready for the next step',
                          tone: NexTone.green, icon: Icons.check_circle),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('What happened with this device?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          _Outcome(0, Icons.build_outlined, 'Repaired', 'Send to Quality Check',
              _choice, (v) => setState(() => _choice = v)),
          _Outcome(
              1,
              Icons.block_outlined,
              'Cannot repair',
              'Return unrepaired via Collect & Bill',
              _choice,
              (v) => setState(() => _choice = v)),
          _Outcome(
              2,
              Icons.person_outline,
              'Another technician needed',
              'Transfer unfinished work',
              _choice,
              (v) => setState(() => _choice = v)),
          _Outcome(
              3,
              Icons.flag_outlined,
              'My portion is complete',
              'Hand off to the next technician',
              _choice,
              (v) => setState(() => _choice = v)),
          const SizedBox(height: 6),
          const Text('Completion note',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _BoxField(controller: _note),
        ],
      ),
    );
  }
}

class _Outcome extends StatelessWidget {
  const _Outcome(this.index, this.icon, this.title, this.subtitle,
      this.selected, this.onPick);
  final int index;
  final IconData icon;
  final String title;
  final String subtitle;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final on = selected == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: () => onPick(index),
        borderColor: on ? AppColors.primary : const Color(0xFFE3E5EB),
        borderWidth: on ? 1.4 : 1,
        child: Row(
          children: [
            Icon(icon, size: 22, color: const Color(0xFF3A4150)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            Icon(on ? Icons.radio_button_checked : Icons.radio_button_off,
                color: on ? AppColors.primary : const Color(0xFFD0D5DD)),
          ],
        ),
      ),
    );
  }
}

class CannotRepairPage extends StatefulWidget {
  const CannotRepairPage(
      {super.key, this.deviceId = '', this.title = '', this.complaint = ''});

  final String deviceId;
  final String title;
  final String complaint;

  @override
  State<CannotRepairPage> createState() => _CannotRepairPageState();
}

class _CannotRepairPageState extends State<CannotRepairPage> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Cannot repair',
      footer: NexButton('Confirm', onPressed: () async {
        final reason = _reason.text.trim();
        if (reason.isEmpty) {
          nexToast(
            context,
            'Record the reason — this note is required and is kept on the device.',
          );
          return;
        }
        if (widget.deviceId.isEmpty) {
          nexToast(context, 'Open this screen from the device.');
          return;
        }
        try {
          await context.read<ErpRepository>().submitCannotRepair(
                widget.deviceId,
                reason,
              );
          if (!context.mounted) return;
          nexToast(context, 'Could not repair. Continue in Collect & Bill.');
          Navigator.of(context).pop(true);
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        children: [
          NexCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SoftIcon(Icons.laptop_mac_outlined, soft: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title.isEmpty ? 'Device' : widget.title,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      const NexPill('Unresolved complaint', tone: NexTone.red),
                      const SizedBox(height: 4),
                      Text(
                        widget.complaint.isEmpty
                            ? 'No complaint recorded.'
                            : widget.complaint,
                        style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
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
                const Text('Reason *',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _BoxField(controller: _reason, height: 64, maxLines: 2),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SoftIcon(Icons.inventory_2_outlined,
                    soft: true, iconColor: AppColors.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Collect & Bill',
                          style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800)),
                      SizedBox(height: 2),
                      Text(
                          'Return this device unrepaired. Other devices stay open.',
                          style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              height: 1.3,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexCard(
            child: Row(
              children: [
                _CoinsIcon(),
                SizedBox(width: 10),
                SizedBox(
                    height: 32,
                    child: VerticalDivider(
                        width: 1, thickness: 1, color: Color(0xFFE7E9EF))),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Diagnostic charge',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      SizedBox(height: 2),
                      Text('For billing review',
                          style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              fontWeight: FontWeight.w500)),
                    ],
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
                const Text('Return items',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _ReturnItem(widget.title.isEmpty ? 'Device' : widget.title),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftIcon extends StatelessWidget {
  const _SoftIcon(this.icon, {this.soft = false, this.iconColor});
  final IconData icon;
  final bool soft;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: soft ? const Color(0xFFFFF1F4) : const Color(0xFFF4F2F4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: iconColor ?? const Color(0xFF3A4150)),
    );
  }
}

class _PinkAction extends StatelessWidget {
  const _PinkAction(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Text(label,
          style: const TextStyle(
              color: AppColors.primary,
              fontSize: 14,
              fontWeight: FontWeight.w700)),
    );
  }
}

class _RepairLink extends StatelessWidget {
  const _RepairLink(this.icon, this.title, this.trailing, this.onTap);
  final Widget icon;
  final String title;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 10),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700))),
            trailing,
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: Color(0xFFC5CAD3)),
          ],
        ),
      ),
    );
  }
}

class _BoxField extends StatelessWidget {
  const _BoxField({this.controller, this.height = 42, this.maxLines = 1});
  final TextEditingController? controller;
  final double height;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final multiline = maxLines > 1;
    return Container(
      height: height,
      alignment: multiline ? Alignment.topLeft : Alignment.centerLeft,
      padding:
          EdgeInsets.symmetric(horizontal: 12, vertical: multiline ? 10 : 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(
            fontSize: 14,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: AppColors.ink),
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
    );
  }
}

class _DropBox extends StatelessWidget {
  const _DropBox(this.value, {required this.onTap});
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
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              Expanded(
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600))),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  const _QtyBtn(this.icon, {required this.onTap, this.pink = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool pink;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: pink ? AppColors.primary : const Color(0xFFE3E5EB)),
          ),
          child: Icon(icon,
              size: 16,
              color: pink ? AppColors.primary : const Color(0xFF3A4150)),
        ),
      ),
    );
  }
}

class _CoinsIcon extends StatelessWidget {
  const _CoinsIcon();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: const Size(20, 20), painter: _CoinsPainter());
  }
}

class _CoinsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = const Color(0xFF3A4150)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final w = size.width;
    final h = size.height;
    final back = Rect.fromCenter(
        center: Offset(w / 2, h * 0.32), width: w * 0.72, height: h * 0.36);
    final front = Rect.fromCenter(
        center: Offset(w / 2, h * 0.66), width: w * 0.72, height: h * 0.36);
    canvas.drawOval(back, stroke);
    canvas.drawOval(front, Paint()..color = Colors.white);
    canvas.drawOval(front, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Future<bool> confirmConsumablesBeforeQc(
  BuildContext context, {
  required String deviceId,
}) async {
  if (deviceId.isEmpty) return true;
  try {
    final existing =
        await context.read<ErpRepository>().itemConsumables(deviceId);
    if (existing.isNotEmpty) return true;
  } catch (error) {
    if (context.mounted) nexToast(context, '$error');
    return false;
  }
  if (!context.mounted) return false;
  final proceed = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => _ConsumableCheckDialog(deviceId: deviceId),
  );
  return proceed == true;
}

class _ConsumableCheckDialog extends StatefulWidget {
  const _ConsumableCheckDialog({required this.deviceId});
  final String deviceId;

  @override
  State<_ConsumableCheckDialog> createState() => _ConsumableCheckDialogState();
}

class _ConsumableCheckDialogState extends State<_ConsumableCheckDialog> {
  var _loading = true;
  var _saving = false;
  String? _error;
  CatalogProduct? _selected;
  var _products = <CatalogProduct>[];
  final _added = <String>[];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts([String query = '']) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final branchId = context.read<SessionViewModel>().branchId ?? '';
      final products = await context.read<ErpRepository>().searchProducts(
            query,
            branchId,
            ProductKind.consumable,
          );
      if (!mounted) return;
      setState(() {
        _products = products;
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

  Future<void> _pickProduct() async {
    if (_products.isEmpty && !_loading) await _loadProducts();
    if (!mounted) return;
    final picked = await showModalBottomSheet<CatalogProduct>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) {
        var shown = _products;
        var searching = false;
        return StatefulBuilder(
          builder: (context, setSheet) {
            Future<void> search(String value) async {
              setSheet(() {
                searching = true;
              });
              try {
                final branchId =
                    context.read<SessionViewModel>().branchId ?? '';
                final products =
                    await context.read<ErpRepository>().searchProducts(
                          value,
                          branchId,
                          ProductKind.consumable,
                        );
                if (!sheetContext.mounted) return;
                setSheet(() {
                  shown = products;
                  searching = false;
                });
              } catch (_) {
                setSheet(() {
                  shown = _products
                      .where((item) => item.name
                          .toLowerCase()
                          .contains(value.trim().toLowerCase()))
                      .toList();
                  searching = false;
                });
              }
            }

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
                  const Text('Search consumable',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  TextField(
                    autofocus: true,
                    onChanged: search,
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search consumable...'),
                  ),
                  const SizedBox(height: 8),
                  if (searching)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (shown.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No consumable products',
                          style: TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600)),
                    )
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final item in shown)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              subtitle:
                                  item.sku.isEmpty ? null : Text(item.sku),
                              onTap: () => Navigator.pop(sheetContext, item),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() => _selected = picked);
  }

  Future<void> _addSelected() async {
    final product = _selected;
    if (product == null || product.id.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await context
          .read<ErpRepository>()
          .addConsumable(widget.deviceId, product.id, 1);
      if (!mounted) return;
      setState(() {
        _added.add(product.name);
        _selected = null;
        _saving = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height -
        media.padding.vertical -
        media.viewInsets.bottom -
        48;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420, maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Did you use any consumable items?',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(right: 8, bottom: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Record any consumables you used on this device (e.g. thermal paste, cleaning fluid) so the job keeps a complete record. They aren\'t billed. If none were used, press "Skip".',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _saving ? null : _pickProduct,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                height: 44,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF7F8FA),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: const Color(0xFFE3E5EB)),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _selected?.name ??
                                            'Search consumable...',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: _selected == null
                                              ? AppColors.muted
                                              : AppColors.ink,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.muted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _selected == null || _saving
                                ? null
                                : _addSelected,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(72, 44),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(_saving ? 'Adding' : 'Add'),
                          ),
                        ],
                      ),
                      if (_loading) ...[
                        const SizedBox(height: 10),
                        const LinearProgressIndicator(minHeight: 2),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (_added.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        for (final name in _added)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle,
                                  size: 16,
                                  color: Color(0xFF16A34A),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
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
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.pop(context, true),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Skip'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _added.isEmpty || _saving
                          ? null
                          : () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        disabledBackgroundColor: const Color(0xFFE8EAED),
                        disabledForegroundColor: const Color(0xFF6B7280),
                      ),
                      child: const Text('Continue'),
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
}

class _ReturnItem extends StatelessWidget {
  const _ReturnItem(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle, size: 18, color: Color(0xFF16A34A)),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
