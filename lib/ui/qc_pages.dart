import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'cash_pages.dart';
import 'kit.dart';

class QualityCheckPage extends StatefulWidget {
  const QualityCheckPage({super.key});

  @override
  State<QualityCheckPage> createState() => _QualityCheckPageState();
}

class _QualityCheckPageState extends State<QualityCheckPage> {
  var _tab = 0;
  var _branch = '';
  var _branches = <String>[];
  var _query = '';
  var _loading = true;
  String? _error;
  List<WorkItem> _items = [];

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
      final items = await repo.stageItems(
        DeviceStage.qualityCheck,
        branchId: branchId,
      );
      if (!mounted) return;
      setState(() {
        _branches = [for (final branch in branches) branch.name];
        if (_branch.isEmpty && _branches.isNotEmpty) _branch = _branches.first;
        _items = items;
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

  bool _hit(WorkItem item) {
    if (_branch.isNotEmpty && item.branchName.isNotEmpty && item.branchName != _branch) return false;
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return item.serviceNo.toLowerCase().contains(query) ||
        item.deviceLabel.toLowerCase().contains(query) ||
        item.customerName.toLowerCase().contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      if (!_loading && _error == null)
        for (final item in _items)
          if (_hit(item) && (_tab != 1 || item.cantRepair))
            _QcCard(
              title: '${item.serviceNo} · ${item.deviceLabel}',
              status: item.cantRepair ? 'Failed' : 'Awaiting QC',
              tone: item.cantRepair ? NexTone.red : NexTone.blue,
              customer: item.customerName,
              issue: item.complaintSummary.isEmpty ? stageLabel(item.stage) : item.complaintSummary,
              tech: item.technicianName == null || item.technicianName!.isEmpty
                  ? 'Technician not recorded'
                  : 'Repaired by ${item.technicianName}',
              action: !item.cantRepair,
              icon: Icons.devices_outlined,
              deviceId: item.deviceId,
            ),
    ];
    return NexScaffold(
      title: 'Quality check',
      body: Column(
        children: [
          Row(
            children: [
              _QcBranch(
                _branch.isEmpty ? 'Branch' : _branch,
                onTap: () => nexPick(
                  context,
                  title: 'Branch',
                  options: _branches.isEmpty ? const ['No branches'] : _branches,
                  onPick: (value) => setState(() => _branch = value),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _QcSearch(onChanged: (value) => setState(() => _query = value))),
            ],
          ),
          const SizedBox(height: 12),
          _QcQueueTabs(index: _tab, onChanged: (value) => setState(() => _tab = value)),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 28),
              child: Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
            )
          else if (cards.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Text('No devices match.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
            )
          else
            ...cards,
        ],
      ),
    );
  }
}

class _QcBranch extends StatelessWidget {
  const _QcBranch(this.value, {required this.onTap});
  final String value;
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
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storefront_outlined, size: 18, color: AppColors.ink),
              const SizedBox(width: 6),
              Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _QcSearch extends StatelessWidget {
  const _QcSearch({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 18, color: Color(0xFF9AA1AE)),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.ink),
              cursorColor: AppColors.primary,
              decoration: const InputDecoration(
                isCollapsed: true,
                isDense: true,
                filled: false,
                hintText: 'Service or device',
                hintStyle: TextStyle(color: Color(0xFF9AA1AE), fontSize: 14, fontWeight: FontWeight.w500),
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
          InkWell(
            onTap: () => nexToast(context, 'Scanner opened.'),
            child: const Icon(Icons.qr_code_scanner, size: 18, color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

class _QcQueueTabs extends StatelessWidget {
  const _QcQueueTabs({required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Pending', 'Failed', 'Passed'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(i),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: i == index ? AppColors.primary : AppColors.muted,
                        ),
                      ),
                      if (i == 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(99)),
                          child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 3,
                    width: 56,
                    decoration: BoxDecoration(
                      color: i == index ? AppColors.primary : Colors.transparent,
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

class _QcCard extends StatelessWidget {
  const _QcCard({
    required this.title,
    required this.status,
    required this.tone,
    required this.customer,
    required this.issue,
    required this.tech,
    required this.icon,
    this.action = false,
    this.deviceId = '',
  });
  final String title;
  final String status;
  final NexTone tone;
  final String customer;
  final String issue;
  final String tech;
  final IconData icon;
  final bool action;
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NexCard(
        onTap: () => nexOpenFull(context, QcChecklistPage(deviceId: deviceId, title: title, subtitle: '$issue · $tech')),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: AppColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 8),
                          NexPill(status, tone: tone),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _QcMeta(Icons.person_outline, customer),
                      _QcMeta(Icons.build_outlined, issue),
                      _QcMeta(Icons.handyman_outlined, tech),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Color(0xFFC5CAD3)),
              ],
            ),
            if (action) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => nexOpenFull(context, QcChecklistPage(deviceId: deviceId, title: title, subtitle: '$issue · $tech')),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                child: const Text('Start check'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QcMeta extends StatelessWidget {
  const _QcMeta(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 15, color: const Color(0xFF9AA1AE)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF4B5160))),
          ),
        ],
      ),
    );
  }
}

class QcChecklistPage extends StatefulWidget {
  const QcChecklistPage({super.key, this.deviceId = '', this.title = '', this.subtitle = ''});

  final String deviceId;
  final String title;
  final String subtitle;

  @override
  State<QcChecklistPage> createState() => _QcChecklistPageState();
}

class _QcChecklistPageState extends State<QcChecklistPage> {
  final _observation = TextEditingController();
  final _remarks = <TextEditingController>[];
  var _checks = <QcCheck>[];
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.deviceId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final checks = await context.read<ErpRepository>().qcChecklist(widget.deviceId);
      if (!mounted) return;
      setState(() {
        _checks = checks;
        _remarks
          ..clear()
          ..addAll([for (final check in checks) TextEditingController(text: check.remark)]);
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
    for (final remark in _remarks) {
      remark.dispose();
    }
    _observation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final passed = _checks.isNotEmpty && _checks.every((check) => check.passed == true);
    final checked = _checks.where((check) => check.passed != null).length;
    return NexScaffold(
      title: 'QC checklist',
      actions: const [Padding(padding: EdgeInsets.only(right: 12), child: NexLogo(size: 16))],
      footer: NexButton('Submit QC result', onPressed: _checks.isEmpty
          ? null
          : () async {
        for (var index = 0; index < _checks.length && index < _remarks.length; index++) {
          _checks[index].remark = _remarks[index].text.trim();
          _checks[index].passed ??= false;
        }
        try {
          await context.read<ErpRepository>().submitQc(widget.deviceId, _checks, _observation.text);
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
          return;
        }
        if (!context.mounted) return;
        final failed = _checks.any((check) => check.passed != true);
        if (failed) {
          nexToast(context, 'Failed. Returned to Repair.');
          Navigator.of(context, rootNavigator: true).pop();
          return;
        }
        final returned = await showReturnUnusedSheet(context);
        if (!context.mounted || returned == null) return;
        nexToast(context, returned ? 'Unused spares returned. Ready for rack allocation.' : 'Passed. Ready for rack allocation.');
        nexOpenFull(context, const ReadyRackPage());
      }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.devices_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title.isEmpty ? 'Device' : widget.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(widget.subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            onTap: () => nexOpenFull(context, QcHistoryPage(deviceId: widget.deviceId, title: widget.title)),
            child: const Row(children: [Icon(Icons.history, color: AppColors.primary), SizedBox(width: 8), Expanded(child: Text('Previous results (1)', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800))), Icon(Icons.chevron_right)]),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_loading
                    ? 'Loading checks'
                    : _error != null
                        ? _error!
                        : _checks.isEmpty
                            ? 'No QC checks for this device.'
                            : '$checked of ${_checks.length} checked', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _checks.isEmpty ? 0 : _checks.where((check) => check.passed == true).length / _checks.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(99),
                  color: const Color(0xFF16A34A),
                ),
                const SizedBox(height: 8),
                for (var index = 0; index < _checks.length; index++)
                  _qcLine(_checks[index].label, Icons.fact_check_outlined, index),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Final observation (optional)', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                TextField(
                  controller: _observation,
                  maxLines: 2,
                  decoration: const InputDecoration(hintText: 'Overall note on the repair.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexInfo(
            passed ? 'Passed · Next: Ready / Rack' : 'Failed checks return the device to repair.',
            tone: passed ? NexTone.green : NexTone.red,
            icon: passed ? Icons.check_circle : Icons.cancel_outlined,
          ),
        ],
      ),
    );
  }

  Widget _qcLine(String label, IconData icon, int index) {
    final on = _checks[index].passed == true;
    final failed = _checks[index].passed == false;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
              _ChipBtn('Pass', on, () => setState(() => _checks[index].passed = true)),
              const SizedBox(width: 6),
              _ChipBtn('Fail', failed, () => setState(() => _checks[index].passed = false), fail: true),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: index < _remarks.length ? _remarks[index] : null,
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Remarks',
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool?> showReturnUnusedSheet(BuildContext context) {
  final selected = <String>{};
  final qty = <String, int>{'Unused spare': 1};
  final added = <String>[];
  var consumable = 'Search consumable';
  const consumables = ['Thermal paste', 'Isopropyl alcohol', 'B-7000 adhesive', 'Screen glue'];
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          final chosen = selected.isNotEmpty;
          return SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
                return SizedBox(
                  width: width,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                  const Text('Return unused spares', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text(
                    'Select any spare that was issued but not used. It will be removed from this repair and returned to its original stock batch.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
                  ),
                  const SizedBox(height: 10),
                  NexCard(
                    onTap: () => setSheet(() {
                      if (!selected.add('Unused spare')) selected.remove('Unused spare');
                    }),
                    child: Row(
                      children: [
                        Icon(selected.contains('Unused spare') ? Icons.check_box : Icons.check_box_outline_blank, color: AppColors.primary),
                        const SizedBox(width: 8),
                        const Expanded(child: Text('Unused spare', style: TextStyle(fontWeight: FontWeight.w800))),
                        if (selected.contains('Unused spare')) ...[
                          _ReturnQty(
                            qty['Unused spare'] ?? 1,
                            onChanged: (value) => setSheet(() => qty['Unused spare'] = value),
                          ),
                        ] else
                          const Text('× 1', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                        const SizedBox(width: 8),
                        const Text('₹2,000.00', style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Consumables used', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Add any consumables used during this repair. They are recorded but not billed.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  for (final item in added)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(item, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            onTap: () => nexPick(
                              sheetContext,
                              title: 'Search consumable',
                              options: consumables,
                              onPick: (value) => setSheet(() => consumable = value),
                            ),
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
                                  Expanded(child: Text(consumable, style: const TextStyle(fontWeight: FontWeight.w600))),
                                  const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(72, 42),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: consumable == 'Search consumable'
                            ? null
                            : () => setSheet(() {
                                  added.add(consumable);
                                  consumable = 'Search consumable';
                                }),
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                    NexButton('Continue', outline: true, onPressed: () => Navigator.pop(sheetContext, false)),
                    const SizedBox(height: 8),
                    NexButton(
                      'Return selected and continue',
                      onPressed: chosen ? () => Navigator.pop(sheetContext, true) : null,
                    ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      );
    },
  );
}

class _ReturnQty extends StatelessWidget {
  const _ReturnQty(this.qty, {required this.onChanged});
  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(onTap: () => onChanged(qty > 1 ? qty - 1 : 1), child: const Icon(Icons.remove, size: 16)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text('$qty', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        InkWell(onTap: () => onChanged(qty + 1), child: const Icon(Icons.add, size: 16, color: AppColors.primary)),
      ],
    );
  }
}

class _ChipBtn extends StatelessWidget {
  const _ChipBtn(this.label, this.on, this.tap, {this.fail = false});
  final String label;
  final bool on;
  final VoidCallback tap;
  final bool fail;
  @override
  Widget build(BuildContext context) {
    final color = fail ? AppColors.primary : const Color(0xFF16A34A);
    return InkWell(
      onTap: tap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: on ? color : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(on && !fail ? '✓ $label' : label, style: TextStyle(color: on ? Colors.white : AppColors.muted, fontWeight: FontWeight.w800, fontSize: 12)),
      ),
    );
  }
}

class QcHistoryPage extends StatefulWidget {
  const QcHistoryPage({super.key, this.deviceId = '', this.title = ''});

  final String deviceId;
  final String title;

  @override
  State<QcHistoryPage> createState() => _QcHistoryPageState();
}

class _QcHistoryPageState extends State<QcHistoryPage> {
  var _loading = true;
  List<QcCheck> _checks = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.deviceId.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Open history from a device.';
      });
      return;
    }
    try {
      final checks = await context.read<ErpRepository>().qcChecklist(widget.deviceId);
      if (!mounted) return;
      setState(() {
        _checks = checks;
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
      title: 'QC history',
      footer: OutlinedButton(
        onPressed: () => Navigator.pop(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFE3E5EB)),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.format_list_bulleted, size: 18),
            SizedBox(width: 8),
            Text('View activity'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))
          : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _QcDeviceMark(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.title.isEmpty ? 'Device' : widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_checks.isEmpty)
            const Text('No QC checks are recorded for this device.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))
          else
            for (final check in _checks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: NexCard(
                  child: Row(
                    children: [
                      Expanded(child: Text(check.label, style: const TextStyle(fontWeight: FontWeight.w800))),
                      NexPill(check.passed == true ? 'Passed' : check.passed == false ? 'Failed' : 'Pending', tone: check.passed == true ? NexTone.green : check.passed == false ? NexTone.red : NexTone.amber),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _QcDeviceMark extends StatelessWidget {
  const _QcDeviceMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0xFFFFF1F4), borderRadius: BorderRadius.circular(10)),
      child: const Icon(Icons.smartphone_outlined, size: 18, color: AppColors.primary),
    );
  }
}

class _QcWhen extends StatelessWidget {
  const _QcWhen(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.muted),
        const SizedBox(width: 6),
        Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500))),
      ],
    );
  }
}

class _QcRule extends StatelessWidget {
  const _QcRule();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
    );
  }
}

class _QcPass extends StatelessWidget {
  const _QcPass(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle, size: 20, color: Color(0xFF16A34A)),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _QcBanner extends StatelessWidget {
  const _QcBanner({required this.color, required this.foreground, required this.icon, required this.label});
  final Color color;
  final Color foreground;
  final Widget icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: TextStyle(color: foreground, fontSize: 14, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class ReadyRackPage extends StatefulWidget {
  const ReadyRackPage({super.key});

  @override
  State<ReadyRackPage> createState() => _ReadyRackPageState();
}

class _ReadyRackPageState extends State<ReadyRackPage> {
  var _tab = 0;
  var _branch = '';
  var _branches = <Branch>[];
  var _query = '';
  var _loading = true;
  String? _error;
  List<WorkItem> _ready = [];
  List<StorageRack> _racks = [];
  final _search = TextEditingController();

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
      final ready = await repo.stageItems(DeviceStage.readyRack, branchId: branchId);
      final racks = await repo.racks();
      if (!mounted) return;
      setState(() {
        _branches = branches;
        if (_branch.isEmpty && branches.isNotEmpty) _branch = branches.first.name;
        _ready = ready;
        _racks = racks;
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

  bool _hit(WorkItem item) {
    if (_branch.isNotEmpty && item.branchName.isNotEmpty && item.branchName != _branch) return false;
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return item.serviceNo.toLowerCase().contains(query) ||
        item.deviceLabel.toLowerCase().contains(query) ||
        item.customerName.toLowerCase().contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final branchId = _branches.cast<Branch?>().firstWhere((branch) => branch?.name == _branch, orElse: () => null)?.id;
    final stored = [
      for (final rack in _racks)
        if (branchId == null || rack.branchId.isEmpty || rack.branchId == branchId) rack,
    ];
    final unallocated = [
      for (final item in _ready)
        if (_hit(item))
          _RackCard(
            item.deviceLabel,
            item.serviceNo,
            item.customerName,
            dueLabel(item.expectedReady),
            Icons.devices_outlined,
            () => nexOpenFull(
              context,
              AllocateRackPage(
                deviceId: item.deviceId,
                entryId: item.entryId,
                branchId: item.branchId,
                label: item.deviceLabel,
                customer: item.customerName,
                serviceNo: item.serviceNo,
              ),
            ),
          ),
    ];
    return NexScaffold(
      title: 'Ready / Rack',
      body: Column(
        children: [
          NexSelect(
            value: _branch.isEmpty ? 'Branch' : _branch,
            icon: Icons.location_on_outlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branches.isEmpty ? const ['No branches'] : [for (final branch in _branches) branch.name],
              onPick: (value) => setState(() => _branch = value),
            ),
          ),
          const SizedBox(height: 8),
          NexSearch(
            hint: 'Service no. or scan barcode',
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
            trailing: IconButton(
              onPressed: () async {
                final controller = TextEditingController(text: _query);
                final value = await showDialog<String>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Scan barcode'),
                    content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(hintText: 'Service number',)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
                      TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Find')),
                    ],
                  ),
                );
                if (value != null) {
                  _search.text = value;
                  setState(() => _query = value);
                }
              },
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ),
          const SizedBox(height: 8),
          NexTabs(tabs: ['Unallocated (${unallocated.length})', 'Stored (${stored.length})'], index: _tab, onChanged: (v) => setState(() => _tab = v)),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(padding: EdgeInsets.only(top: 12), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))
          else if (_tab == 0) ...[
            if (unallocated.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('No devices waiting for a rack.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
              )
            else
              ...unallocated,
          ] else if (stored.isEmpty)
            const NexCard(
              child: Text(
                'No racks are set up for this branch.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          else
            for (final rack in stored)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: NexCard(
                  child: Text(
                    '${rack.name}${rack.shelves.isEmpty ? '' : ' · ${rack.shelves.join(', ')}'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          const SizedBox(height: 8),
          NexCard(
            onTap: () {
              final item = _ready.cast<WorkItem?>().firstWhere((row) => _hit(row!), orElse: () => null);
              nexOpenFull(
                context,
                CollectBillHandoverPage(
                  deviceId: item?.deviceId ?? '',
                  entryId: item?.entryId ?? '',
                  serviceNo: item?.serviceNo ?? '',
                  title: item == null ? '' : '${item.serviceNo} · ${item.deviceLabel}',
                  customer: item?.customerName ?? '',
                  branch: item?.branchName ?? '',
                ),
              );
            },
            child: Row(
              children: [
                const Icon(Icons.inventory_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text('Ready for collection\n${stored.length} racks', style: const TextStyle(fontWeight: FontWeight.w800))),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RackCard extends StatelessWidget {
  const _RackCard(this.name, this.code, this.customer, this.due, this.icon, this.onAllocate);
  final String name;
  final String code;
  final String customer;
  final String due;
  final IconData icon;
  final VoidCallback onAllocate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        child: Row(
          children: [
            Icon(icon, size: 36),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(code, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  Text(customer, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  const NexPill('QC passed', tone: NexTone.green, icon: Icons.check),
                ],
              ),
            ),
            Column(
              children: [
                Text(due, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 6),
                FilledButton(onPressed: onAllocate, style: FilledButton.styleFrom(minimumSize: const Size(0, 36)), child: const Text('Allocate rack')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AllocateRackPage extends StatefulWidget {
  const AllocateRackPage({
    super.key,
    this.deviceId = '',
    this.entryId = '',
    this.branchId = '',
    this.label = '',
    this.customer = '',
    this.serviceNo = '',
  });

  final String deviceId;
  final String entryId;
  final String branchId;
  final String label;
  final String customer;
  final String serviceNo;

  @override
  State<AllocateRackPage> createState() => _AllocateRackPageState();
}

class _AllocateRackPageState extends State<AllocateRackPage> {
  var _rack = '';
  var _shelf = '';
  var _move = true;
  var _racks = <StorageRack>[];
  String? _rackId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final racks = await context.read<ErpRepository>().racks();
      if (!mounted) return;
      final visible = [
        for (final rack in racks)
          if (widget.branchId.isEmpty || rack.branchId.isEmpty || rack.branchId == widget.branchId) rack,
      ];
      setState(() {
        _racks = visible;
        if (visible.isNotEmpty) {
          _rackId = visible.first.id;
          _rack = visible.first.name;
          _shelf = visible.first.shelves.isEmpty ? '' : visible.first.shelves.first;
        }
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  List<String> get _shelves {
    for (final rack in _racks) {
      if (rack.id == _rackId) return rack.shelves;
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final rackName = _rack.split('·').first.trim();
    return NexScaffold(
      title: 'Allocate rack',
      footer: NexButton('Save location', onPressed: () async {
        if (widget.deviceId.isEmpty || (_rackId ?? '').isEmpty) {
          nexToast(context, 'Choose a rack for this device.');
          return;
        }
        try {
          await context.read<ErpRepository>().setRack(widget.deviceId, _rackId!, _shelf);
          if (!context.mounted) return;
          nexToast(context, 'Stored at $rackName${_shelf.isEmpty ? '' : ' / Shelf $_shelf'}.');
          if (_move) {
            nexOpenFull(
              context,
              CollectBillHandoverPage(
                deviceId: widget.deviceId,
                entryId: widget.entryId,
                serviceNo: widget.serviceNo,
                title: widget.label.isEmpty ? widget.serviceNo : '${widget.serviceNo} · ${widget.label}',
                customer: widget.customer,
              ),
            );
          }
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
                const _S23Art(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.label.isEmpty ? 'Device' : widget.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.2)),
                      const SizedBox(height: 2),
                      Text('${widget.serviceNo}${widget.customer.isEmpty ? '' : ' · ${widget.customer}'}', style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 6),
                      const NexPill('QC passed', tone: NexTone.green),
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
                const Text('Storage location', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const _LocTile(Icons.storefront_outlined),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Branch', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 1),
                        Text(widget.branchId.isEmpty ? 'Branch' : widget.branchId, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const _LocTile.glyph(_RackGlyph()),
                    const SizedBox(width: 10),
                    const Text('Rack', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          onTap: () => nexPick(
                            context,
                            title: 'Rack',
                            options: _racks.isEmpty ? const ['No racks'] : [for (final rack in _racks) rack.name],
                            onPick: (value) => setState(() {
                              _rack = value;
                              for (final rack in _racks) {
                                if (rack.name == value) {
                                  _rackId = rack.id;
                                  _shelf = rack.shelves.isEmpty ? '' : rack.shelves.first;
                                }
                              }
                            }),
                          ),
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
                                    _rack,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.muted),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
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
                const Text('Select shelf', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.55,
                  children: [
                    for (final shelf in _shelves)
                      _ShelfCell(
                        shelf,
                        taken: false,
                        selected: shelf == _shelf,
                        onTap: () => setState(() => _shelf = shelf),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Row(
                  children: [
                    _ShelfLegend(Color(0xFFE6E7EC), 'Occupied'),
                    SizedBox(width: 16),
                    _ShelfLegend(Colors.white, 'Available', bordered: true),
                    SizedBox(width: 16),
                    _ShelfLegend(AppColors.primary, 'Selected'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFD0DE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on, color: AppColors.primary, size: 20),
                Container(
                  width: 1,
                  height: 18,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: const Color(0xFFE7B7C6),
                ),
                Expanded(
                  child: Text('$rackName / Shelf $_shelf', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: InkWell(
              onTap: () => setState(() => _move = !_move),
              child: Row(
                children: [
                  _PinkBox(on: _move),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('Move to Collect & Bill', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _S23Art extends StatelessWidget {
  const _S23Art();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 54, height: 70, child: CustomPaint(painter: _S23Painter()));
  }
}

class _S23Painter extends CustomPainter {
  const _S23Painter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    canvas.drawRRect(body, Paint()..color = const Color(0xFFD5D8E0));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width * 0.28, size.height), const Radius.circular(10)),
      Paint()..color = const Color(0xFFC4C8D2),
    );
    final screenRect = Rect.fromLTWH(size.width * 0.2, 3.5, size.width * 0.74, size.height - 7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(screenRect, const Radius.circular(7)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE4D4FF), Color(0xFFB794F6), Color(0xFF7C3AED)],
        ).createShader(screenRect),
    );
    final cam = RRect.fromRectAndRadius(Rect.fromLTWH(2.5, 8, 10, 30), const Radius.circular(4));
    canvas.drawRRect(cam, Paint()..color = const Color(0xFF2C313A));
    final cx = 7.5;
    canvas.drawCircle(Offset(cx, 15), 1.7, Paint()..color = const Color(0xFF9AA3B5));
    canvas.drawCircle(Offset(cx, 22), 1.7, Paint()..color = const Color(0xFF9AA3B5));
    canvas.drawCircle(Offset(cx, 29), 1.7, Paint()..color = const Color(0xFF6B7280));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LocTile extends StatelessWidget {
  const _LocTile(this.icon) : child = null;
  const _LocTile.glyph(this.child) : icon = null;
  final IconData? icon;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0xFFF4F2F4), borderRadius: BorderRadius.circular(10)),
      child: child ?? Icon(icon, size: 18, color: const Color(0xFF3A4150)),
    );
  }
}

class _RackGlyph extends StatelessWidget {
  const _RackGlyph({this.color = const Color(0xFF3A4150)});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: const Size(16, 16), painter: _RackPainter(color));
  }
}

class _RackPainter extends CustomPainter {
  const _RackPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final frame = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2));
    canvas.drawRRect(frame, paint);
    canvas.drawLine(Offset(1.5, size.height * 0.38), Offset(size.width - 1.5, size.height * 0.38), paint);
    canvas.drawLine(Offset(1.5, size.height * 0.66), Offset(size.width - 1.5, size.height * 0.66), paint);
  }

  @override
  bool shouldRepaint(covariant _RackPainter oldDelegate) => oldDelegate.color != color;
}

class _ShelfCell extends StatelessWidget {
  const _ShelfCell(this.label, {required this.taken, required this.selected, required this.onTap});
  final String label;
  final bool taken;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppColors.primary : taken ? const Color(0xFFE6E7EC) : Colors.white;
    final fg = selected ? Colors.white : taken ? const Color(0xFF9AA0AB) : AppColors.ink;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: taken ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.primary : taken ? const Color(0xFFE6E7EC) : const Color(0xFFE3E6ED)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
              if (selected)
                const Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Icon(Icons.check, size: 16, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShelfLegend extends StatelessWidget {
  const _ShelfLegend(this.color, this.label, {this.bordered = false});
  final Color color;
  final String label;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: bordered ? Border.all(color: const Color(0xFFD0D5DD)) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF3A4150))),
      ],
    );
  }
}

class _PinkBox extends StatelessWidget {
  const _PinkBox({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: on ? AppColors.primary : Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: on ? AppColors.primary : const Color(0xFFD0D5DD), width: 1.4),
      ),
      child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
    );
  }
}
