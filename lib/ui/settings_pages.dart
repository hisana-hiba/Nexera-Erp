import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/details.dart';
import '../core/model/entities.dart';
import '../core/model/permissions.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import 'kit.dart';

class ServiceConfigPage extends StatefulWidget {
  const ServiceConfigPage({super.key});

  @override
  State<ServiceConfigPage> createState() => _ServiceConfigPageState();
}

class _ServiceConfigPageState extends State<ServiceConfigPage> {
  var _branch = '';
  var _branches = <String>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final branches = await context.read<ErpRepository>().branches();
      if (!mounted) return;
      setState(() {
        _branches = [for (final branch in branches) branch.name];
        if (_branch.isEmpty && _branches.isNotEmpty) _branch = _branches.first;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Service configuration',
      body: Column(
        children: [
          Row(
            children: [
              const Text('Location', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Expanded(
                child: NexSelect(
                  value: _branch.isEmpty ? 'Branch' : _branch,
                  onTap: () => nexPick(
                    context,
                    title: 'Branch',
                    options: _branches.isEmpty ? const ['No branches'] : _branches,
                    onPick: (value) => setState(() => _branch = value),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Cfg(Icons.laptop_mac_outlined, 'Device models', 'Brands and models', () => nexOpenFull(context, const DeviceModelsPage())),
          _Cfg(Icons.build_outlined, 'Devices & service types', 'Complaints, QC and technicians', () => nexOpenFull(context, const DeviceTypesPage())),
          _Cfg(Icons.payments_outlined, 'Service pricing', 'Rates by complaint', () => nexOpenFull(context, const ServicePricingPage())),
          _Cfg(Icons.view_column_outlined, 'Racks', 'Branch storage', () => nexOpenFull(context, const RacksPage())),
          _Cfg(Icons.qr_code_2, 'Numbering', 'Job and device IDs', () => nexOpenFull(context, const NumberingPage())),
          _Cfg(Icons.sell_outlined, 'Stickers', 'Labels and printing', () => nexOpenFull(context, const StickerPage())),
          _Cfg(Icons.receipt_long_outlined, 'Billing & posting', 'Ledgers, discounts and tax', () => nexOpenFull(context, const BillingPostingPage())),
          _Cfg(Icons.account_tree_outlined, 'Workflow', 'Stages, branches and outcomes', () => nexOpenFull(context, const DefaultWorkflowPage())),
        ],
      ),
    );
  }
}

class DefaultWorkflowPage extends StatefulWidget {
  const DefaultWorkflowPage({super.key});

  @override
  State<DefaultWorkflowPage> createState() => _DefaultWorkflowPageState();
}

class _DefaultWorkflowPageState extends State<DefaultWorkflowPage> {
  var _loading = true;
  String? _error;
  List<ServiceType> _types = [];
  String? _typeId;
  ServiceTypeFlow? _flow;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? typeId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final types = _types.isEmpty ? await repo.serviceTypes() : _types;
      final selected = typeId ?? _typeId ?? (types.isEmpty ? null : types.first.id);
      final flow = selected == null ? null : await repo.serviceTypeFlow(selected);
      if (!mounted) return;
      setState(() {
        _types = types;
        _typeId = selected;
        _flow = flow;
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

  String _stageName(String id) {
    for (final stage in _flow?.stages ?? const <WorkflowStage>[]) {
      if (stage.id == id) return stage.name;
    }
    return 'Step';
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = context.watch<SessionViewModel>().user?.can(Perm.workflowUpdate) ?? false;
    final flow = _flow;
    return NexScaffold(
      title: 'Workflow',
      actions: [
        IconButton(
          onPressed: _loading ? null : () => _load(typeId: _typeId),
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NexInfo(
            'Each step lists where a device goes next by outcome. Spare request, QC fail and rejection are branches of this flow.',
          ),
          const SizedBox(height: 10),
          if (_types.isNotEmpty)
            NexSelect(
              value: _types.firstWhere((type) => type.id == _typeId, orElse: () => _types.first).name,
              onTap: () => nexPick(
                context,
                title: 'Service type',
                options: [for (final type in _types) type.name],
                onPick: (value) {
                  final match = _types.where((type) => type.name == value);
                  if (match.isEmpty) return;
                  _load(typeId: match.first.id);
                },
              ),
            ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))
          else if (flow == null)
            const Text('No service type workflow is available.', style: TextStyle(color: AppColors.muted))
          else ...[
            if (flow.templateName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(flow.templateName, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
              ),
            for (final stage in flow.stages) ...[
              NexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(stage.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        ),
                        NexPill(stage.type, tone: NexTone.blue),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (stage.isStart) 'Start',
                        if (stage.gate) 'Gate',
                        if (stage.assignmentMode.isNotEmpty) 'Assign to ${stage.assignmentMode}',
                        if (stage.deviceCount > 0) '${stage.deviceCount} device${stage.deviceCount == 1 ? '' : 's'} here',
                      ].join(' · '),
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    for (final branch in flow.transitions.where((item) => item.fromStageId == stage.id))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${branch.label ?? branch.condition} → ${_stageName(branch.toStageId)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (flow.transitions.every((item) => item.fromStageId != stage.id))
                      const Text('End of the flow.', style: TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (!canEdit)
              const NexInfo('You can view this workflow. Saving changes needs workflow update permission.'),
          ],
        ],
      ),
    );
  }
}

class _Cfg extends StatelessWidget {
  const _Cfg(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12))])),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class DeviceModelsPage extends StatefulWidget {
  const DeviceModelsPage({super.key});

  @override
  State<DeviceModelsPage> createState() => _DeviceModelsPageState();
}

class _SavedModel {
  _SavedModel(this.icon, this.brand, this.model, this.type, this.active);
  final IconData icon;
  final String brand;
  final String model;
  final String type;
  bool active;
  String get title => '$brand · $model';
}

class _DeviceModelsPageState extends State<DeviceModelsPage> {
  var _brand = 'Brand';
  var _type = 'Device type';
  final _models = <String>[];
  final _search = TextEditingController();
  final _saved = <_SavedModel>[];
  var _brandOptions = <String>['Brand'];
  var _typeOptions = <String>['Device type'];
  var _serviceTypes = <ServiceType>[];

  @override
  void initState() {
    super.initState();
    _loadModels();
  }

  Future<void> _loadModels() async {
    try {
      final repo = context.read<ErpRepository>();
      final models = await repo.models();
      final types = await repo.serviceTypes();
      final brands = await repo.brands();
      if (!mounted) return;
      setState(() {
        _saved
          ..clear()
          ..addAll([
            for (final model in models)
              _SavedModel(
                Icons.devices_outlined,
                model.brand.isEmpty ? 'Brand' : model.brand,
                model.name,
                types.cast<ServiceType?>().firstWhere((type) => type?.id == model.serviceTypeId, orElse: () => null)?.name ?? 'Device',
                true,
              ),
          ]);
        if (brands.isNotEmpty) {
          _brandOptions = brands;
          _brand = brands.first;
        }
        _serviceTypes = types;
        if (types.isNotEmpty) {
          _typeOptions = [for (final type in types) type.name];
          _type = types.first.name;
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addAnother() async {
    final added = await showDialog<String>(
      context: context,
      builder: (context) => const _AddModelDialog(),
    );
    if (added == null || added.isEmpty || !mounted) return;
    setState(() => _models.add(added));
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final visible = _saved.where((model) => query.isEmpty || model.title.toLowerCase().contains(query) || model.type.toLowerCase().contains(query)).toList();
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
          'Device models',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: AppColors.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _RackCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add models', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                const SizedBox(height: 12),
                const _ModelLabel('Brand *'),
                _RackField(
                  text: _brand,
                  onTap: () => nexPick(
                    context,
                    title: 'Brand',
                    options: _brandOptions,
                    onPick: (value) => setState(() => _brand = value),
                  ),
                ),
                const SizedBox(height: 12),
                const _ModelLabel('Device type *'),
                _RackField(
                  text: _type,
                  onTap: () => nexPick(
                    context,
                    title: 'Device type',
                    options: _typeOptions,
                    onPick: (value) => setState(() => _type = value),
                  ),
                ),
                const SizedBox(height: 12),
                const _ModelLabel('Model names *'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final model in _models)
                      _ModelChip(
                        model,
                        onRemove: () => setState(() => _models.remove(model)),
                      ),
                    TextButton.icon(
                      onPressed: _addAnother,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add another'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    if (_models.isEmpty) {
                      nexToast(context, 'Add at least one model name.');
                      return;
                    }
                    final type = _serviceTypes.cast<ServiceType?>().firstWhere((item) => item?.name == _type, orElse: () => null);
                    if (type == null) {
                      nexToast(context, 'Choose a device type first.');
                      return;
                    }
                    try {
                      for (final model in _models) {
                        await context.read<ErpRepository>().saveModel(
                          name: model,
                          serviceTypeId: type.id,
                          brand: _brand,
                        );
                      }
                      if (!mounted) return;
                      final icon = Icons.devices_outlined;
                      setState(() {
                        for (final model in _models) {
                          _saved.insert(0, _SavedModel(icon, _brand, model, _type, true));
                        }
                      });
                      nexToast(context, '${_models.join(', ')} saved under $_brand.');
                    } catch (error) {
                      if (!mounted) return;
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
                  child: const Text('Add models'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _RackCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Saved models', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                    decoration: const InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Search models',
                      hintStyle: TextStyle(color: Color(0xFF9AA1AE), fontWeight: FontWeight.w500),
                      prefixIcon: Icon(Icons.search, size: 20, color: Color(0xFF9AA1AE)),
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: Color(0xFFE3E5EB))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: Color(0xFFE3E5EB))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: AppColors.primary, width: 1.2)),
                    ),
                  ),
                ),
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: Color(0xFFE7E9EF)),
                  _ModelRow(
                    model: visible[i],
                    onChanged: (value) => setState(() => visible[i].active = value),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddModelDialog extends StatefulWidget {
  const _AddModelDialog();

  @override
  State<_AddModelDialog> createState() => _AddModelDialogState();
}

class _AddModelDialogState extends State<_AddModelDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _name.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add model'),
      content: TextField(
        controller: _name,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Model name'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}

class _ModelLabel extends StatelessWidget {
  const _ModelLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
    );
  }
}

class _ModelChip extends StatelessWidget {
  const _ModelChip(this.label, {required this.onRemove});
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE8EF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF3A4150))),
          const SizedBox(width: 2),
          InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(99),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.close, size: 14, color: Color(0xFF6B7280)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({required this.model, required this.onChanged});
  final _SavedModel model;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(model.icon, size: 22, color: const Color(0xFF3A4150)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(model.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                Text(model.type, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
          const NexPill('Active', tone: NexTone.green),
          Transform.scale(
            scale: 0.82,
            child: Switch(
              value: model.active,
              activeTrackColor: AppColors.primary,
              onChanged: onChanged,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: () => nexToast(context, 'Edit ${model.title}'),
            icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF4B5160)),
          ),
        ],
      ),
    );
  }
}

class DeviceTypesPage extends StatefulWidget {
  const DeviceTypesPage({super.key});

  @override
  State<DeviceTypesPage> createState() => _DeviceTypesPageState();
}

class _DeviceTypesPageState extends State<DeviceTypesPage> {
  var _type = '';
  var _typeId = '';
  var _tech = 'Assign manually';
  var _open = 'complaints';
  var _typeNames = <String>[];
  final _complaints = <(String, bool)>[];
  final _items = <String>[];
  final _techs = <String>[];
  final _checks = <String>[];
  final _fields = <String>[];
  var _loaded = <ServiceType>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _apply(ServiceType type) {
    _type = type.name;
    _typeId = type.id;
    _complaints
      ..clear()
      ..addAll([for (final name in type.complaintTemplates) (name, true)]);
    _items
      ..clear()
      ..addAll(type.accessoryTemplates);
    _checks
      ..clear()
      ..addAll(type.qcTemplates);
    _fields
      ..clear()
      ..addAll([for (final field in type.customFields) field.label]);
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final types = await repo.serviceTypes();
      final people = await repo.technicians();
      if (!mounted) return;
      setState(() {
        _loaded = types;
        _typeNames = [for (final type in types) type.name];
        _techs
          ..clear()
          ..addAll([for (final person in people) person.name]);
        if (types.isNotEmpty) _apply(types.first);
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<String?> _ask(String title, String hint) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Add')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Devices & service types',
      footer: NexButton('Save device setup', onPressed: () async {
        if (_type.trim().isEmpty) {
          nexToast(context, 'Choose a device type.');
          return;
        }
        try {
          await context.read<ErpRepository>().saveServiceType(
            id: _typeId.isEmpty ? null : _typeId,
            name: _type,
            complaints: [for (final item in _complaints) if (item.$2) item.$1],
            accessories: _items,
            qc: _checks,
            fields: [for (final label in _fields) CustomFieldDef(id: '', label: label, required: false)],
          );
          if (!mounted) return;
          nexToast(context, '$_type setup saved.');
          Navigator.pop(context);
        } catch (error) {
          if (!mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        children: [
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Device type', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _PriceDrop(
                        _type,
                        icon: Icons.smartphone_outlined,
                        onTap: () => nexPick(
                          context,
                          title: 'Device type',
                          options: _typeNames.isEmpty ? const ['No types'] : _typeNames,
                          onPick: (value) => setState(() {
                            final match = _loaded.cast<ServiceType?>().firstWhere((type) => type?.name == value, orElse: () => null);
                            if (match == null) {
                              _type = value;
                            } else {
                              _apply(match);
                            }
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(width: 1, height: 22, color: const Color(0xFFE6E8EE)),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => nexToast(context, 'New device type added.'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.primary, width: 1.2),
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      child: const Text('+ Add type'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Default technician', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _PriceDrop(
                  _tech,
                  icon: Icons.person_outline,
                  onTap: () => nexPick(
                    context,
                    title: 'Technician',
                    options: ['Assign manually', ..._techs],
                    onPick: (value) => setState(() => _tech = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _Fold(
            'Complaints',
            Icons.assignment_outlined,
            open: _open == 'complaints',
            onTap: () => setState(() => _open = _open == 'complaints' ? '' : 'complaints'),
            child: Column(
              children: [
                for (var i = 0; i < _complaints.length; i++) ...[
                  _SwitchLine(
                    _complaints[i].$1,
                    _complaints[i].$2,
                    (v) => setState(() => _complaints[i] = (_complaints[i].$1, v)),
                    onEdit: () => nexToast(context, 'Edit ${_complaints[i].$1}'),
                  ),
                  if (i != _complaints.length - 1) const Divider(height: 1, color: Color(0xFFE6E8EE)),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () async {
                      final name = await _ask('Add complaint', 'Charging issue');
                      if (name == null || name.isEmpty) return;
                      setState(() => _complaints.add((name, true)));
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.primary, width: 1.2),
                      minimumSize: const Size.fromHeight(40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    child: const Text('+ Add complaint'),
                  ),
                ),
              ],
            ),
          ),
          _Fold(
            'Collected items',
            Icons.view_in_ar_outlined,
            subtitle: _items.isEmpty ? 'None' : _items.first,
            open: _open == 'items',
            onTap: () => setState(() => _open = _open == 'items' ? '' : 'items'),
            child: _NameList(_items, 'Add collected item', 'SIM tray', (name) => setState(() => _items.add(name))),
          ),
          _Fold(
            'Technicians',
            Icons.groups_outlined,
            subtitle: '${_techs.length} eligible',
            open: _open == 'techs',
            onTap: () => setState(() => _open = _open == 'techs' ? '' : 'techs'),
            child: _NameList(_techs, 'Add technician', 'Technician name', (name) => setState(() => _techs.add(name))),
          ),
          _Fold(
            'QC criteria',
            Icons.verified_user_outlined,
            subtitle: '${_checks.length} checks',
            open: _open == 'qc',
            onTap: () => setState(() => _open = _open == 'qc' ? '' : 'qc'),
            child: _NameList(_checks, 'Add QC check', 'Power on', (name) => setState(() => _checks.add(name))),
          ),
          _Fold(
            'Custom fields',
            Icons.tune,
            subtitle: _fields.isEmpty ? 'None' : _fields.first,
            open: _open == 'fields',
            onTap: () => setState(() => _open = _open == 'fields' ? '' : 'fields'),
            child: _NameList(_fields, 'Add custom field', 'IMEI', (name) => setState(() => _fields.add(name))),
          ),
        ],
      ),
    );
  }
}

class _NameList extends StatelessWidget {
  const _NameList(this.items, this.action, this.hint, this.onAdd);
  final List<String> items;
  final String action;
  final String hint;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(item, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600)),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () async {
              final controller = TextEditingController();
              final name = await showDialog<String>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: Text(action),
                  content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(hintText: hint)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
                    TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Add')),
                  ],
                ),
              );
              if (name != null && name.isNotEmpty) onAdd(name);
            },
            child: Text(action),
          ),
        ),
      ],
    );
  }
}

class _Fold extends StatelessWidget {
  const _Fold(this.title, this.icon, {required this.open, required this.onTap, required this.child, this.subtitle});
  final String title;
  final IconData icon;
  final bool open;
  final VoidCallback onTap;
  final Widget child;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onTap,
              child: Row(
                children: [
                  Icon(icon, size: 18, color: const Color(0xFF3A4150)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.2)),
                        if (subtitle != null)
                          Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500, height: 1.3)),
                      ],
                    ),
                  ),
                  Icon(open ? Icons.expand_less : Icons.expand_more, color: const Color(0xFF6B7280)),
                ],
              ),
            ),
            if (open) ...[
              const SizedBox(height: 8),
              DefaultTextStyle(
                style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500),
                child: child,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchLine extends StatelessWidget {
  const _SwitchLine(this.label, this.on, this.changed, {required this.onEdit});
  final String label;
  final bool on;
  final ValueChanged<bool> changed;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink))),
          InkWell(onTap: onEdit, child: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF9AA1AE))),
          const SizedBox(width: 10),
          Container(width: 1, height: 18, color: const Color(0xFFE6E8EE)),
          const SizedBox(width: 10),
          _OnSwitch(on: on, onChanged: changed),
        ],
      ),
    );
  }
}

class _OnSwitch extends StatelessWidget {
  const _OnSwitch({required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!on),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 52,
        height: 26,
        decoration: BoxDecoration(
          color: on ? const Color(0xFF22C55E) : const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Stack(
          children: [
            if (on)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 7),
                  child: Text('ON', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, height: 1)),
                ),
              ),
            AnimatedAlign(
              duration: const Duration(milliseconds: 160),
              alignment: on ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 20,
                height: 20,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ServicePricingPage extends StatefulWidget {
  const ServicePricingPage({super.key});

  @override
  State<ServicePricingPage> createState() => _ServicePricingPageState();
}

class _ServicePricingPageState extends State<ServicePricingPage> {
  var _branchScope = true;
  var _branch = '';
  var _model = '';
  var _modelId = '';
  var _priceId = '';
  var _labour = 0.0;
  var _saving = false;
  List<Branch> _branches = [];
  List<DeviceModel> _models = [];
  List<ServicePrice> _prices = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final models = await repo.models();
      final prices = await repo.prices();
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _models = models;
        _prices = prices;
        if (branches.isNotEmpty) _branch = branches.first.name;
        if (models.isNotEmpty) _selectModel(models.first);
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  void _selectModel(DeviceModel model) {
    _model = model.brand.isEmpty ? model.name : '${model.brand} ${model.name}';
    _modelId = model.id;
    ServicePrice? price;
    for (final item in _prices) {
      if (item.modelId == model.id) price = item;
    }
    _priceId = price?.id ?? '';
    _labour = price?.labour ?? 0;
  }

  Future<void> _save() async {
    if (_modelId.isEmpty) {
      nexToast(context, 'Choose a device model first.');
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<ErpRepository>().savePrice(
        id: _priceId.isEmpty ? null : _priceId,
        modelId: _modelId,
        labour: _labour,
      );
      if (!mounted) return;
      nexToast(context, 'Pricing saved for $_model.');
      Navigator.pop(context);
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
      title: 'Service pricing',
      footer: NexButton(_saving ? 'Saving…' : 'Save pricing', onPressed: _saving ? null : _save),
      body: Column(
        children: [
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Pricing scope', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _Scope('Company default', Icons.apartment_outlined, !_branchScope, () => setState(() => _branchScope = false))),
                    const SizedBox(width: 8),
                    Expanded(child: _Scope('Branch', Icons.storefront_outlined, _branchScope, () => setState(() => _branchScope = true))),
                  ],
                ),
              ],
            ),
          ),
          if (_branchScope) ...[
            const SizedBox(height: 10),
            NexCard(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Branch', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  _PriceDrop(
                    _branch.isEmpty ? 'Branch' : _branch,
                    onTap: () => nexPick(
                      context,
                      title: 'Branch',
                      options: _branches.isEmpty ? const ['No branches'] : [for (final branch in _branches) branch.name],
                      onPick: (value) => setState(() => _branch = value),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Find brand or model', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _PriceDrop(
                  _model.isEmpty ? 'Model' : _model,
                  icon: Icons.smartphone_outlined,
                  onTap: () => nexPick(
                    context,
                    title: 'Model',
                    options: _models.isEmpty
                        ? const ['No models']
                        : [
                            for (final model in _models)
                              model.brand.isEmpty ? model.name : '${model.brand} ${model.name}',
                          ],
                    onPick: (value) {
                      final match = _models.cast<DeviceModel?>().firstWhere(
                        (item) =>
                            item != null &&
                            (item.brand.isEmpty ? item.name : '${item.brand} ${item.name}') == value,
                        orElse: () => null,
                      );
                      if (match == null) return;
                      setState(() => _selectModel(match));
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Complaint rates', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                _Rate(Icons.build_outlined, 'Labour', '₹${_labour.toStringAsFixed(2)}', onEdit: () => nexToast(context, 'Labour for $_model is ₹${_labour.toStringAsFixed(2)}.')),
                const Divider(height: 1, color: Color(0xFFE6E8EE)),
                InkWell(
                  onTap: () => nexToast(context, 'Add a complaint rate.'),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.add, size: 16, color: AppColors.primary),
                        SizedBox(width: 4),
                        Text('Add rate', style: TextStyle(color: AppColors.primary, fontSize: 14, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFEAF2FF), borderRadius: BorderRadius.circular(10)),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Color(0xFF3B6FD8)),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Parts are billed separately.', style: TextStyle(color: Color(0xFF3B6FD8), fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Scope extends StatelessWidget {
  const _Scope(this.label, this.icon, this.on, this.tap);
  final String label;
  final IconData icon;
  final bool on;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) {
    final color = on ? AppColors.primary : const Color(0xFF3A4150);
    return Material(
      color: on ? AppColors.soft : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? AppColors.primary : const Color(0xFFE3E5EB)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceDrop extends StatelessWidget {
  const _PriceDrop(this.value, {this.icon, required this.onTap});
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
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: const Color(0xFF3A4150)),
                const SizedBox(width: 8),
              ],
              Expanded(child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Color(0xFF6B7280)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rate extends StatelessWidget {
  const _Rate(this.icon, this.name, this.price, {required this.onEdit});
  final IconData icon;
  final String name;
  final String price;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: const Color(0xFF3A4150)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: 2),
                Text('Service charge $price', style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.2)),
              ],
            ),
          ),
          InkWell(
            onTap: onEdit,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_outlined, size: 14, color: AppColors.primary),
                SizedBox(width: 4),
                Text('edit', style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RacksPage extends StatefulWidget {
  const RacksPage({super.key});

  @override
  State<RacksPage> createState() => _RacksPageState();
}

class _RacksPageState extends State<RacksPage> {
  final _name = TextEditingController(text: 'Rack C');
  final _capacity = TextEditingController(text: '10');
  var _branch = 'Main Branch';
  final _racks = <_Rack>[];
  var _branchOptions = <String>[];
  var _branchRows = <Branch>[];

  @override
  void initState() {
    super.initState();
    _loadRacks();
  }

  Future<void> _loadRacks() async {
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final racks = await repo.racks();
      if (!mounted) return;
      setState(() {
        _branchRows = branches;
        _branchOptions = [for (final branch in branches) branch.name];
        if (_branchOptions.isNotEmpty) _branch = _branchOptions.first;
        _racks
          ..clear()
          ..addAll([
            for (final rack in racks) _Rack(rack.name, 0, rack.shelves.length, true),
          ]);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _name.dispose();
    _capacity.dispose();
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
          'Racks',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: AppColors.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _RackField(
            icon: Icons.storefront_outlined,
            text: _branch,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branchOptions.isEmpty ? const ['No branches'] : _branchOptions,
              onPick: (value) => setState(() => _branch = value),
            ),
          ),
          const SizedBox(height: 12),
          _RackCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add rack', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                const SizedBox(height: 12),
                const Text('Rack name:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                _RackInput(controller: _name),
                const SizedBox(height: 12),
                const Text('Capacity:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                _RackInput(controller: _capacity, number: true),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () async {
                    final capacity = int.tryParse(_capacity.text) ?? 0;
                    if (_name.text.trim().isEmpty || capacity <= 0) {
                      nexToast(context, 'Enter a rack name and capacity.');
                      return;
                    }
                    final branch = _branchRows.cast<Branch?>().firstWhere((item) => item?.name == _branch, orElse: () => null);
                    if (branch == null) {
                      nexToast(context, 'Choose a branch first.');
                      return;
                    }
                    try {
                      await context.read<ErpRepository>().saveRack(
                        branchId: branch.id,
                        name: _name.text.trim(),
                        shelves: [for (var index = 1; index <= capacity; index++) 'S$index'],
                      );
                      if (!mounted) return;
                      setState(() => _racks.add(_Rack(_name.text.trim(), 0, capacity, true)));
                      nexToast(context, '${_name.text.trim()} added with capacity $capacity.');
                    } catch (error) {
                      if (!mounted) return;
                      nexToast(context, '$error');
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add rack'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _RackCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Storage racks', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                for (final rack in _racks)
                  _RackLine(
                    rack: rack,
                    onChanged: (value) => setState(() => rack.active = value),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Rack {
  _Rack(this.name, this.used, this.free, this.active);
  final String name;
  final int used;
  final int free;
  bool active;
  int get capacity => used + free;
}

class _RackCard extends StatelessWidget {
  const _RackCard({required this.child});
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

class _RackInput extends StatelessWidget {
  const _RackInput({required this.controller, this.number = false});
  final TextEditingController controller;
  final bool number;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.ink),
        decoration: const InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: Color(0xFFE3E5EB))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: Color(0xFFE3E5EB))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: AppColors.primary, width: 1.2)),
        ),
      ),
    );
  }
}

class _RackField extends StatelessWidget {
  const _RackField({required this.text, this.icon, this.onTap});
  final String text;
  final IconData? icon;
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
              Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: Color(0xFF6B7280)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RackLine extends StatelessWidget {
  const _RackLine({required this.rack, required this.onChanged});
  final _Rack rack;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final fraction = rack.capacity == 0 ? 0.0 : rack.used / rack.capacity;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.view_column_outlined, size: 28, color: Color(0xFF3A4150)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(rack.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                    const NexPill('Active', tone: NexTone.green),
                    Transform.scale(
                      scale: 0.85,
                      child: Switch(
                        value: rack.active,
                        activeTrackColor: AppColors.primary,
                        onChanged: onChanged,
                      ),
                    ),
                  ],
                ),
                Text('${rack.used} used · ${rack.free} free', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: fraction,
                          minHeight: 6,
                          color: AppColors.primary,
                          backgroundColor: const Color(0xFFE5E7EB),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('Capacity ${rack.capacity}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: () => nexToast(context, 'Edit ${rack.name}'),
                      icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF4B5160)),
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

class _NumberChoice extends StatelessWidget {
  const _NumberChoice(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 22,
              color: selected ? AppColors.primary : const Color(0xFFC5CAD3),
            ),
            const SizedBox(width: 10),
            Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class NumberingPage extends StatefulWidget {
  const NumberingPage({super.key});

  @override
  State<NumberingPage> createState() => _NumberingPageState();
}

class _NumberingPageState extends State<NumberingPage> {
  final _prefix = TextEditingController();
  final _start = TextEditingController();
  final _pad = TextEditingController(text: '4');
  var _suffix = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await context.read<ErpRepository>().numbering();
      if (!mounted) return;
      setState(() {
        _prefix.text = config.prefix;
        _start.text = '${config.nextNumber}';
        _suffix = config.includeBranchPrefix;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _prefix.dispose();
    _start.dispose();
    _pad.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = (int.tryParse(_pad.text) ?? 4).clamp(0, 8);
    final sample = '${_prefix.text}${_start.text.padLeft(width, '0')}';
    final device1 = _suffix ? '$sample-1' : 'DEV-0001';
    final device2 = _suffix ? '$sample-2' : 'DEV-0002';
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
          'Service numbering',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: AppColors.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          _NumberCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _NumberLabel('Prefix'),
                _NumberInput(controller: _prefix, onChanged: (_) => setState(() {})),
                const SizedBox(height: 14),
                const _NumberLabel('Start number'),
                _NumberInput(controller: _start, number: true, onChanged: (_) => setState(() {})),
                const SizedBox(height: 14),
                const _NumberLabel('Zero-pad width'),
                _NumberInput(controller: _pad, number: true, onChanged: (_) => setState(() {})),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _NumberCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Device number style', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                _NumberChoice('Suffix of the job card', _suffix, () => setState(() => _suffix = true)),
                _NumberChoice('Own running series', !_suffix, () => setState(() => _suffix = false)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _NumberCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Live preview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE6E8EE)),
                  ),
                  child: Column(
                    children: [
                      _Preview('Job card', sample),
                      const Divider(height: 1, color: Color(0xFFE6E8EE)),
                      _Preview('Device 1', device1),
                      const Divider(height: 1, color: Color(0xFFE6E8EE)),
                      _Preview('Device 2', device2),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: Color(0xFF9AA1AE)),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Only new entries will use these settings.',
                  style: TextStyle(color: Color(0xFF8B919C), fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () async {
              try {
                await context.read<ErpRepository>().saveNumbering(
                  NumberConfig(
                    prefix: _prefix.text.trim(),
                    nextNumber: int.tryParse(_start.text) ?? 1,
                    includeBranchPrefix: _suffix,
                  ),
                );
                if (!mounted) return;
                nexToast(context, 'New entries will start at $sample.');
                Navigator.pop(context);
              } catch (error) {
                if (!mounted) return;
                nexToast(context, '$error');
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            child: const Text('Save numbering'),
          ),
        ),
      ),
    );
  }
}

class _NumberCard extends StatelessWidget {
  const _NumberCard({required this.child});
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

class _NumberLabel extends StatelessWidget {
  const _NumberLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.2)),
    );
  }
}

class _NumberInput extends StatelessWidget {
  const _NumberInput({required this.controller, this.onChanged, this.number = false});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool number;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
        decoration: const InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.sell_outlined, size: 18, color: Color(0xFF4B5160)),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFFE7F8EE), borderRadius: BorderRadius.circular(999)),
            child: Text(value, style: const TextStyle(color: Color(0xFF15803D), fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class StickerPage extends StatefulWidget {
  const StickerPage({super.key});

  @override
  State<StickerPage> createState() => _StickerPageState();
}

class _StickerPageState extends State<StickerPage> {
  var _tab = 0;
  var _saving = false;
  var _footer = '';
  final _fields = {
    'Device name': true,
    'Service number': true,
    'Customer': true,
    'Branch': true,
    'Date': true,
    'Barcode': true,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await context.read<ErpRepository>().sticker();
      if (!mounted) return;
      setState(() {
        _fields['Device name'] = config.showDevice;
        _fields['Service number'] = config.showServiceNo;
        _fields['Customer'] = config.showCustomer;
        _fields['Branch'] = config.showBranch;
        _fields['Date'] = config.showDate;
        _fields['Barcode'] = config.showBarcode;
        _footer = config.footer;
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<ErpRepository>().saveSticker(
        StickerConfig(
          showDevice: _fields['Device name'] ?? true,
          showServiceNo: _fields['Service number'] ?? true,
          showCustomer: _fields['Customer'] ?? true,
          showBranch: _fields['Branch'] ?? true,
          showDate: _fields['Date'] ?? true,
          showBarcode: _fields['Barcode'] ?? true,
          footer: _footer,
        ),
      );
      if (!mounted) return;
      nexToast(context, 'Sticker template saved.');
      Navigator.pop(context);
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
      title: 'Sticker settings',
      footer: Row(
        children: [
          Expanded(child: NexButton('Test print', outline: true, onPressed: () => nexToast(context, 'Test sticker sent to the printer.'))),
          const SizedBox(width: 8),
          Expanded(child: NexButton(_saving ? 'Saving…' : 'Save sticker', onPressed: _saving ? null : _save)),
        ],
      ),
      body: Column(
        children: [
          const NexSelect(value: 'Standard · 70 × 40 mm'),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.ink, width: 1.4)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      for (final entry in _fields.entries)
                        if (entry.value) entry.key,
                    ].join('\n'),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                const Icon(Icons.qr_code_2, size: 48),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexTabs(tabs: const ['Fields', 'Print settings'], index: _tab, onChanged: (v) => setState(() => _tab = v)),
          const SizedBox(height: 8),
          if (_tab == 0)
            NexCard(
              child: Column(
                children: [
                  for (final entry in _fields.entries)
                    NexCheckRow(label: entry.key, value: entry.value, onChanged: (v) => setState(() => _fields[entry.key] = v)),
                  NexMenuTile(
                    icon: Icons.more_horiz,
                    title: 'More fields',
                    onTap: () => nexToast(context, 'Serial, branch and technician can be added from numbering.'),
                  ),
                ],
              ),
            )
          else
            const NexCard(child: Text('Printer: Counter desk\nCopies: 1\nDensity: Medium')),
          const SizedBox(height: 8),
          NexCard(
            child: NexMenuTile(
              icon: Icons.layers_outlined,
              title: 'Layout & alignment',
              subtitle: '70 × 40 mm',
              showDivider: false,
              onTap: () => nexPick(
                context,
                title: 'Sticker size',
                options: const ['70 × 40 mm', '50 × 30 mm', '100 × 50 mm'],
                onPick: (value) => nexToast(context, 'Sticker size set to $value.'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: NexMenuTile(
              icon: Icons.settings_outlined,
              title: 'Advanced options',
              showDivider: false,
              onTap: () => nexToast(context, 'Copies, density and printer stay on the counter desk.'),
            ),
          ),
        ],
      ),
    );
  }
}

class BillingPostingPage extends StatefulWidget {
  const BillingPostingPage({super.key});

  @override
  State<BillingPostingPage> createState() => _BillingPostingPageState();
}

class _BillingPostingPageState extends State<BillingPostingPage> {
  var _branch = '';
  var _branches = <String>[];
  var _discountOn = 'Parts and service charges';
  var _scope = 'All branches';
  var _tax = '';
  var _taxRate = 0.0;
  var _saving = false;
  LedgerConfig? _loaded;
  final _ledgers = <String, String>{
    'Service income': 'SERVICE_INC',
    'Spare parts sales': 'SPARE_SALES',
    'Discount allowed': 'SVC_DISC_ALL',
    'Customer advances': 'CUST_ADV',
    'Return spare expense': 'RET_SP_EXP',
    'Damaged spare loss': 'DAM_SP_LOSS',
    'Warranty receivable': 'WRNTY_CLAIM',
    'Service stock': 'SVC_STOCK',
  };

  static const _icons = <String, IconData>{
    'Service income': Icons.build_outlined,
    'Spare parts sales': Icons.inventory_2_outlined,
    'Discount allowed': Icons.sell_outlined,
    'Customer advances': Icons.currency_rupee,
    'Return spare expense': Icons.undo,
    'Damaged spare loss': Icons.inventory_outlined,
    'Warranty receivable': Icons.shield_outlined,
    'Service stock': Icons.layers_outlined,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final ledger = await repo.ledgers();
      if (!mounted) return;
      setState(() {
        _loaded = ledger;
        _branches = [for (final branch in branches) branch.name];
        if (_branches.isNotEmpty) {
          _branch = _branches.first;
          _scope = _branches.first;
        }
        _ledgers['Service income'] = ledger.serviceIncomeCode.isEmpty ? ledger.serviceIncomeName : ledger.serviceIncomeCode;
        _ledgers['Spare parts sales'] = ledger.spareIncomeCode.isEmpty ? ledger.spareIncomeName : ledger.spareIncomeCode;
        _tax = ledger.taxRate > 0 ? '${ledger.taxName} ${ledger.taxRate.toStringAsFixed(0)}%' : ledger.taxName;
        _taxRate = ledger.taxRate;
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _save() async {
    final current = _loaded;
    if (current == null) {
      nexToast(context, 'Billing settings are still loading.');
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<ErpRepository>().saveLedgers(
        LedgerConfig(
          serviceIncomeName: current.serviceIncomeName,
          serviceIncomeCode: _ledgers['Service income'] ?? current.serviceIncomeCode,
          spareIncomeName: current.spareIncomeName,
          spareIncomeCode: _ledgers['Spare parts sales'] ?? current.spareIncomeCode,
          cashName: current.cashName,
          cashCode: current.cashCode,
          taxName: current.taxName,
          taxRate: _taxRate,
          autoGenerateOnCollect: current.autoGenerateOnCollect,
        ),
      );
      if (!mounted) return;
      nexToast(context, 'Billing settings saved.');
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _ledgerOptions = [
    'SERVICE_INC',
    'SPARE_SALES',
    'SVC_DISC_ALL',
    'CUST_ADV',
    'RET_SP_EXP',
    'DAM_SP_LOSS',
    'WRNTY_CLAIM',
    'SVC_STOCK',
  ];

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
          'Billing & posting',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: AppColors.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          Row(
            children: [
              const Expanded(
                flex: 4,
                child: _PostField(icon: Icons.storefront_outlined, value: 'Branch'),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: _PostField(
                  value: _branch,
                  onTap: () => nexPick(
                    context,
                    title: 'Branch',
                    options: _branches.isEmpty ? const ['No branches'] : _branches,
                    onPick: (value) => setState(() => _branch = value),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PostCard(
            title: 'Posting ledgers',
            child: Column(
              children: [
                for (final entry in _ledgers.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _PostRow(
                      icon: _icons[entry.key]!,
                      label: entry.key,
                      value: entry.value,
                      onTap: () => nexPick(
                        context,
                        title: entry.key,
                        options: _ledgerOptions,
                        onPick: (value) => setState(() => _ledgers[entry.key] = value),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _PostCard(
            title: 'Bill discount',
            child: Column(
              children: [
                _PostRow(
                  icon: Icons.sell_outlined,
                  label: 'Discount on',
                  value: _discountOn,
                  onTap: () => nexPick(
                    context,
                    title: 'Discount on',
                    options: const ['Parts and service charges', 'Service charges only', 'Parts only'],
                    onPick: (value) => setState(() => _discountOn = value),
                  ),
                ),
                const SizedBox(height: 10),
                _PostRow(
                  icon: Icons.storefront_outlined,
                  label: 'Scope',
                  value: _scope,
                  onTap: () => nexPick(
                    context,
                    title: 'Scope',
                    options: _branches.isEmpty ? const ['All branches'] : ['All branches', ..._branches],
                    onPick: (value) => setState(() => _scope = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _PostCard(
            title: 'Service tax group',
            child: _PostRow(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Service tax group',
              value: _tax,
              onTap: () => nexPick(
                context,
                title: 'Service tax group',
                options: const ['GST 18%', 'GST 12%', 'GST 5%'],
                onPick: (value) => setState(() => _tax = value),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            child: Text(_saving ? 'Saving…' : 'Save settings'),
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.title, required this.child});

  final String title;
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class _PostRow extends StatelessWidget {
  const _PostRow({required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF3A4150)),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(flex: 6, child: _PostField(value: value, onTap: onTap)),
      ],
    );
  }
}

class _PostField extends StatelessWidget {
  const _PostField({required this.value, this.icon, this.onTap});

  final String value;
  final IconData? icon;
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
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: const Color(0xFF4B5160)),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                ),
              ),
              if (onTap != null) const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Color(0xFF6B7280)),
            ],
          ),
        ),
      ),
    );
  }
}
