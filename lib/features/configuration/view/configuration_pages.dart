import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/entities.dart';
import '../../../core/model/permissions.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/service_sticker.dart';
import '../viewmodel/configuration_view_model.dart';

class ModelsConfigPage extends StatelessWidget {
  const ModelsConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    final user = context.watch<SessionViewModel>().user;
    final canCreate = user?.can(Perm.deviceModelCreate) ?? false;
    final canUpdate = user?.can(Perm.deviceModelUpdate) ?? false;
    final canDelete = user?.can(Perm.deviceModelDelete) ?? false;
    return _Page(
      title: 'Device models',
      error: model.error,
      onClear: model.clearError,
      onAdd: canCreate ? () => _editModel(context, model) : null,
      child: _records(
        empty: 'No device models yet.',
        children: [
          for (final item in model.models)
            _Record(
              icon: Icons.devices_outlined,
              title: item.name,
              subtitle: '${item.brand} · ${model.typeName(item.serviceTypeId)}',
              onTap: canUpdate ? () => _editModel(context, model, existing: item) : null,
              onDelete: canDelete
                  ? () => model.save(() => model.repo.deleteModel(item.id))
                  : null,
            ),
        ],
      ),
    );
  }
}

class TypesConfigPage extends StatelessWidget {
  const TypesConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    final canCreate =
        context.watch<SessionViewModel>().user?.can(Perm.serviceTypeCreate) ??
        false;
    return _Page(
      title: 'Service types',
      error: model.error,
      onClear: model.clearError,
      onAdd: canCreate ? () => _editType(context, model) : null,
      child: _records(
        empty: 'No service types yet.',
        children: [
          for (final type in model.types)
            _Record(
              icon: Icons.category_outlined,
              title: type.name,
              subtitle: '${type.complaintTemplates.length} complaints · ${type.qcTemplates.length} QC checks',
              onTap: (context.watch<SessionViewModel>().user?.can(
                        Perm.workflowUpdate,
                      ) ??
                      false)
                  ? () => _editType(context, model, existing: type)
                  : null,
            ),
        ],
      ),
    );
  }
}

class PricingConfigPage extends StatelessWidget {
  const PricingConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    final user = context.watch<SessionViewModel>().user;
    final canUpdate = user?.can(Perm.pricingUpdate) ?? false;
    final canDelete = user?.can(Perm.pricingDelete) ?? false;
    return _Page(
      title: 'Service pricing',
      error: model.error,
      onClear: model.clearError,
      onAdd: canUpdate ? () => _editPrice(context, model) : null,
      child: _records(
        empty: 'No labour prices yet.',
        children: [
          for (final price in model.prices)
            _Record(
              icon: Icons.sell_outlined,
              title: price.complaintName.isEmpty
                  ? model.modelName(price.modelId)
                  : '${model.modelName(price.modelId)} · ${price.complaintName}',
              subtitle: money(price.labour),
              onTap: canUpdate
                  ? () => _editPrice(context, model, existing: price)
                  : null,
              onDelete: canDelete
                  ? () => model.save(() => model.repo.deletePrice(price.id))
                  : null,
            ),
        ],
      ),
    );
  }
}

class RacksConfigPage extends StatelessWidget {
  const RacksConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    final user = context.watch<SessionViewModel>().user;
    final canCreate = user?.can(Perm.rackCreate) ?? false;
    final canUpdate = user?.can(Perm.rackConfigUpdate) ?? false;
    final canDelete = user?.can(Perm.rackDelete) ?? false;
    return _Page(
      title: 'Racks',
      error: model.error,
      onClear: model.clearError,
      onAdd: canCreate ? () => _editRack(context, model) : null,
      child: _records(
        empty: 'No racks yet.',
        children: [
          for (final rack in model.racks)
            _Record(
              icon: Icons.inventory_2_outlined,
              title: rack.name,
              subtitle:
                  '${model.branchName(rack.branchId)} · ${rack.used}/${rack.capacity} used · ${rack.free} free',
              onTap: canUpdate
                  ? () => _editRack(context, model, existing: rack)
                  : null,
              onDelete: canDelete
                  ? () => model.save(() => model.repo.deleteRack(rack.id))
                  : null,
            ),
        ],
      ),
    );
  }
}

class NumberingConfigPage extends StatefulWidget {
  const NumberingConfigPage({super.key});

  @override
  State<NumberingConfigPage> createState() => _NumberingConfigPageState();
}

class _NumberingConfigPageState extends State<NumberingConfigPage> {
  final _prefix = TextEditingController();
  final _next = TextEditingController();
  bool _branch = true;
  bool _ready = false;

  @override
  void dispose() {
    _prefix.dispose();
    _next.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    final config = model.numbering;
    if (config != null && !_ready) {
      _prefix.text = config.prefix;
      _next.text = '${config.nextNumber}';
      _branch = config.includeBranchPrefix;
      _ready = true;
    }
    return _Page(
      title: 'Numbering',
      error: model.error,
      onClear: model.clearError,
      child: _FormCard(
        children: [
          TextField(controller: _prefix, decoration: const InputDecoration(labelText: 'Prefix')),
          const SizedBox(height: 12),
          TextField(controller: _next, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Next number')),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include branch prefix', style: TextStyle(fontWeight: FontWeight.w700)),
            value: _branch,
            activeThumbColor: AppColors.primary,
            onChanged: (value) => setState(() => _branch = value),
          ),
          if (model.branches.isNotEmpty) ...[
            const SizedBox(height: 4),
            _Preview(
              label: NumberConfig(
                prefix: _prefix.text,
                nextNumber: int.tryParse(_next.text) ?? 1,
                includeBranchPrefix: _branch,
              ).preview(model.branches.first),
            ),
          ],
          if (context.watch<SessionViewModel>().user?.can(Perm.numberingUpdate) ??
              false) ...[
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Save numbering',
            onPressed: () => model.save(() => model.repo.saveNumbering(NumberConfig(
              prefix: _prefix.text,
              nextNumber: int.tryParse(_next.text) ?? 1,
              includeBranchPrefix: _branch,
              padding: model.numbering?.padding ?? 4,
              deviceMode: _branch ? 'SUFFIX' : 'SERIES',
              deviceSequenceStart: model.numbering?.deviceSequenceStart ?? 1,
            ))),
          ),
          ],
        ],
      ),
    );
  }
}

class StickerConfigPage extends StatefulWidget {
  const StickerConfigPage({super.key});

  @override
  State<StickerConfigPage> createState() => _StickerConfigPageState();
}

class _StickerConfigPageState extends State<StickerConfigPage> {
  StickerConfig? _draft;

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    _draft ??= model.sticker == null
        ? null
        : StickerConfig(
            showServiceNo: model.sticker!.showServiceNo,
            showCustomer: model.sticker!.showCustomer,
            showDevice: model.sticker!.showDevice,
            showBranch: model.sticker!.showBranch,
            showDate: model.sticker!.showDate,
            showBarcode: model.sticker!.showBarcode,
            footer: model.sticker!.footer,
          );
    final draft = _draft;
    if (draft == null) return const Scaffold(backgroundColor: AppColors.bg, body: LoadingBlock());
    return _Page(
      title: 'Stickers',
      error: model.error,
      onClear: model.clearError,
      child: Column(
        children: [
          _FormCard(
            children: [
              const Text('Preview', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              ServiceSticker(
                config: draft,
                serviceNo: model.numbering?.prefix.isNotEmpty == true ? model.numbering!.prefix : 'Service number',
                customer: 'Customer',
                device: 'Device',
                branch: model.branches.isEmpty ? 'Branch' : model.branches.first.name,
                date: formatDate(DateTime.now()),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _FormCard(
            children: [
              _toggle('Service number', draft.showServiceNo, (value) => setState(() => draft.showServiceNo = value)),
              _toggle('Customer', draft.showCustomer, (value) => setState(() => draft.showCustomer = value)),
              _toggle('Device', draft.showDevice, (value) => setState(() => draft.showDevice = value)),
              _toggle('Branch', draft.showBranch, (value) => setState(() => draft.showBranch = value)),
              _toggle('Date', draft.showDate, (value) => setState(() => draft.showDate = value)),
              _toggle('Barcode', draft.showBarcode, (value) => setState(() => draft.showBarcode = value)),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(labelText: 'Footer'),
                controller: TextEditingController(text: draft.footer),
                onChanged: (value) => draft.footer = value,
              ),
              const SizedBox(height: 16),
              if (context.watch<SessionViewModel>().user?.can(Perm.stickerUpdate) ??
                  false)
                PrimaryButton(label: 'Save sticker', onPressed: () => model.save(() => model.repo.saveSticker(draft))),
            ],
          ),
        ],
      ),
    );
  }
}

class LedgerConfigPage extends StatefulWidget {
  const LedgerConfigPage({super.key});

  @override
  State<LedgerConfigPage> createState() => _LedgerConfigPageState();
}

class _LedgerConfigPageState extends State<LedgerConfigPage> {
  LedgerConfig? _draft;

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ConfigurationViewModel>();
    final source = model.ledgers;
    _draft ??= source == null
        ? null
        : LedgerConfig(
            serviceIncomeName: source.serviceIncomeName,
            serviceIncomeCode: source.serviceIncomeCode,
            spareIncomeName: source.spareIncomeName,
            spareIncomeCode: source.spareIncomeCode,
            cashName: source.cashName,
            cashCode: source.cashCode,
            taxName: source.taxName,
            taxRate: source.taxRate,
            autoGenerateOnCollect: source.autoGenerateOnCollect,
            branchId: source.branchId,
            serviceIncomeAccountId: source.serviceIncomeAccountId,
            spareIncomeAccountId: source.spareIncomeAccountId,
            discountAccountId: source.discountAccountId,
            discountName: source.discountName,
            discountCode: source.discountCode,
            advanceAccountId: source.advanceAccountId,
            taxGroupId: source.taxGroupId,
            serviceIncomeOptions: source.serviceIncomeOptions,
            spareIncomeOptions: source.spareIncomeOptions,
            discountOptions: source.discountOptions,
            advanceOptions: source.advanceOptions,
            taxGroups: source.taxGroups,
          );
    final draft = _draft;
    if (draft == null) return const Scaffold(backgroundColor: AppColors.bg, body: LoadingBlock());
    return _Page(
      title: 'Billing ledgers',
      error: model.error,
      onClear: model.clearError,
      child: Column(
        children: [
          _FormCard(
            children: [
              _ledgerField('Service income', draft.serviceIncomeName, draft.serviceIncomeCode, (name, code) {
                draft.serviceIncomeName = name;
                draft.serviceIncomeCode = code;
              }),
              _ledgerField('Spare income', draft.spareIncomeName, draft.spareIncomeCode, (name, code) {
                draft.spareIncomeName = name;
                draft.spareIncomeCode = code;
              }),
              _ledgerField('Cash', draft.cashName, draft.cashCode, (name, code) {
                draft.cashName = name;
                draft.cashCode = code;
              }),
            ],
          ),
          const SizedBox(height: 12),
          _FormCard(
            children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Tax name'),
                controller: TextEditingController(text: draft.taxName),
                onChanged: (value) => draft.taxName = value,
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(labelText: 'Tax rate, e.g. 0.18'),
                controller: TextEditingController(text: draft.taxRate.toString()),
                keyboardType: TextInputType.number,
                onChanged: (value) => draft.taxRate = double.tryParse(value) ?? draft.taxRate,
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-generate bill at Collect & Bill', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('When off, an authorised user generates the bill manually.'),
                value: draft.autoGenerateOnCollect,
                activeThumbColor: AppColors.primary,
                onChanged: (value) => setState(() => draft.autoGenerateOnCollect = value),
              ),
              const SizedBox(height: 8),
              if (context.watch<SessionViewModel>().user?.can(
                    Perm.billingConfigUpdate,
                  ) ??
                  false)
                PrimaryButton(label: 'Save ledgers', onPressed: () => model.save(() => model.repo.saveLedgers(draft))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ledgerField(String label, String name, String code, void Function(String, String) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              decoration: InputDecoration(labelText: label),
              controller: TextEditingController(text: name),
              onChanged: (value) => onChanged(value, code),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: TextField(
              decoration: const InputDecoration(labelText: 'Code'),
              controller: TextEditingController(text: code),
              onChanged: (value) => onChanged(name, value),
            ),
          ),
        ],
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.child,
    this.error,
    this.onClear,
    this.onAdd,
  });

  final String title;
  final Widget child;
  final String? error;
  final VoidCallback? onClear;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(title),
      ),
      floatingActionButton: onAdd == null
          ? null
          : FloatingActionButton(
              onPressed: onAdd,
              child: const Icon(Icons.add),
            ),
      body: PageFrame(
        child: ListView(
          padding: NexLayout.pagePadding(context, top: 8, bottom: onAdd == null ? 24 : 96),
          children: [
            if (error != null) ...[ErrorBanner(message: error!, onClose: onClear), const SizedBox(height: 12)],
            child,
          ],
        ),
      ),
    );
  }
}

Widget _records({required String empty, required List<Widget> children}) {
  if (children.isEmpty) {
    return EmptyState(title: empty, message: 'Use the add button to create one.');
  }
  return Column(
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        children[i],
      ],
    ],
  );
}

class _Record extends StatelessWidget {
  const _Record({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.onDelete,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: AppColors.muted, height: 1.3)),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, color: AppColors.muted),
                )
              else
                const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Next number', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ],
      ),
    );
  }
}

Widget _toggle(String title, bool value, ValueChanged<bool> onChanged) {
  return SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    value: value,
    activeThumbColor: AppColors.primary,
    onChanged: onChanged,
  );
}

Future<bool?> _popup(BuildContext context, {required String title, required List<Widget> fields}) {
  return showDialog<bool>(
    context: context,
    builder: (context) {
      final height = MediaQuery.sizeOf(context).height;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 420, maxHeight: height * 0.86),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                const SizedBox(height: 16),
                for (var i = 0; i < fields.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  fields[i],
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _popupField(String label, Widget field) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      const SizedBox(height: 6),
      field,
    ],
  );
}

InputDecoration _plain(String hint) {
  return InputDecoration(hintText: hint, floatingLabelBehavior: FloatingLabelBehavior.never);
}

Future<void> _editModel(BuildContext context, ConfigurationViewModel model, {DeviceModel? existing}) async {
  final name = TextEditingController(text: existing?.name ?? '');
  final brand = TextEditingController(text: existing?.brand ?? '');
  var typeId = existing?.serviceTypeId ?? (model.types.isEmpty ? null : model.types.first.id);
  final saved = await _popup(
    context,
    title: 'Device model',
    fields: [
      _popupField('Name', TextField(controller: name, decoration: _plain('Model name'))),
      _popupField('Brand', TextField(controller: brand, decoration: _plain('Brand'))),
      _popupField(
        'Service type',
        DropdownButtonFormField<String>(
          initialValue: typeId,
          isExpanded: true,
          decoration: _plain('Service type'),
          items: [for (final type in model.types) DropdownMenuItem(value: type.id, child: Text(type.name))],
          onChanged: (value) => typeId = value,
        ),
      ),
    ],
  );
  if (saved != true || typeId == null) return;
  await model.save(() => model.repo.saveModel(id: existing?.id, name: name.text, serviceTypeId: typeId!, brand: brand.text, brandId: existing?.brandId ?? ''));
}

Future<void> _editType(BuildContext context, ConfigurationViewModel model, {ServiceType? existing}) async {
  final name = TextEditingController(text: existing?.name ?? '');
  final complaints = TextEditingController(text: existing?.complaintTemplates.join('\n') ?? '');
  final accessories = TextEditingController(text: existing?.accessoryTemplates.join('\n') ?? '');
  final qc = TextEditingController(text: existing?.qcTemplates.join('\n') ?? '');
  var records = existing?.customFields ?? const <CustomFieldDef>[];
  if (existing != null) {
    try {
      records = await model.repo.typeCustomFieldRecords(existing.id);
    } catch (_) {}
  }
  if (!context.mounted) return;
  final fields = TextEditingController(text: records.map((field) => field.required ? '*${field.label}' : field.label).join('\n'));
  final saved = await _popup(
    context,
    title: existing == null ? 'Service type' : existing.name,
    fields: [
      _popupField('Name', TextField(controller: name, decoration: _plain('Type name'))),
      _popupField('Complaints', TextField(controller: complaints, minLines: 2, maxLines: 4, decoration: _plain('One complaint per line'))),
      _popupField('Accessories', TextField(controller: accessories, minLines: 2, maxLines: 3, decoration: _plain('Collected accessories'))),
      _popupField('Quality check', TextField(controller: qc, minLines: 2, maxLines: 4, decoration: _plain('One check per line'))),
      _popupField('Custom fields', TextField(controller: fields, minLines: 2, maxLines: 4, decoration: _plain('Start a line with * if required'))),
    ],
  );
  if (saved != true) return;
  final byLabel = {for (final field in records) field.label: field};
  final defs = <CustomFieldDef>[];
  for (final line in fields.text.split('\n')) {
    final raw = line.trim();
    if (raw.isEmpty) continue;
    final required = raw.startsWith('*');
    final label = required ? raw.substring(1).trim() : raw;
    if (label.isEmpty) continue;
    final prior = byLabel[label];
    defs.add(
      prior == null
          ? CustomFieldDef(id: '', label: label, required: required)
          : CustomFieldDef(
              id: prior.id,
              label: prior.label,
              required: required,
              fieldKey: prior.fieldKey,
              fieldType: prior.fieldType,
              options: prior.options,
              isActive: prior.isActive,
            ),
    );
  }
  await model.save(() => model.repo.saveServiceType(
    id: existing?.id,
    name: name.text,
    complaints: complaints.text.split('\n'),
    accessories: accessories.text.split('\n'),
    qc: qc.text.split('\n'),
    fields: defs,
  ));
}

Future<void> _editPrice(BuildContext context, ConfigurationViewModel model, {ServicePrice? existing}) async {
  final amount = TextEditingController(text: existing == null ? '' : existing.labour.toString());
  var modelId = existing?.modelId ?? (model.models.isEmpty ? null : model.models.first.id);
  final saved = await _popup(
    context,
    title: 'Labour price',
    fields: [
      _popupField(
        'Device model',
        DropdownButtonFormField<String>(
          initialValue: modelId,
          isExpanded: true,
          decoration: _plain('Device model'),
          items: [for (final item in model.models) DropdownMenuItem(value: item.id, child: Text(item.name))],
          onChanged: (value) => modelId = value,
        ),
      ),
      _popupField('Labour', TextField(controller: amount, keyboardType: TextInputType.number, decoration: _plain('Amount'))),
    ],
  );
  if (saved != true || modelId == null) return;
  await model.save(() => model.repo.savePrice(
    id: existing?.id,
    modelId: modelId!,
    labour: double.tryParse(amount.text) ?? 0,
    complaintId: existing?.complaintId ?? '',
    spareAmount: existing?.spare,
    branchId: existing?.branchId,
  ));
}

Future<void> _editRack(BuildContext context, ConfigurationViewModel model, {StorageRack? existing}) async {
  final name = TextEditingController(text: existing?.name ?? '');
  final shelves = TextEditingController(text: existing?.shelves.join(', ') ?? '');
  var branchId = existing?.branchId ?? (model.branches.isEmpty ? null : model.branches.first.id);
  final saved = await _popup(
    context,
    title: 'Rack',
    fields: [
      _popupField(
        'Branch',
        DropdownButtonFormField<String>(
          initialValue: branchId,
          isExpanded: true,
          decoration: _plain('Branch'),
          items: [for (final branch in model.branches) DropdownMenuItem(value: branch.id, child: Text(branch.name))],
          onChanged: (value) => branchId = value,
        ),
      ),
      _popupField('Rack name', TextField(controller: name, decoration: _plain('Rack name'))),
      _popupField('Shelves', TextField(controller: shelves, decoration: _plain('Comma separated, such as A1, A2'))),
    ],
  );
  if (saved != true || branchId == null) return;
  await model.save(() => model.repo.saveRack(
    id: existing?.id,
    branchId: branchId!,
    name: name.text,
    shelves: shelves.text.split(','),
  ));
}
