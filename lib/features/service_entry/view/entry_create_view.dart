import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/drafts.dart';
import '../../../core/model/entities.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../customers/view/customers_view.dart';
import '../viewmodel/entry_create_view_model.dart';
import 'entry_detail_view.dart';

class EntryCreateView extends StatefulWidget {
  const EntryCreateView({super.key});

  @override
  State<EntryCreateView> createState() => _EntryCreateViewState();
}

class _EntryCreateViewState extends State<EntryCreateView> {
  late final EntryCreateViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = EntryCreateViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: Text(const ['Customer', 'Intake', 'Devices', 'Review'][_model.step])),
          body: PageFrame(
            child: _model.loading
                ? const LoadingBlock()
                : Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(NexLayout.gutter(context), 0, NexLayout.gutter(context), 8),
                        child: Row(
                          children: [
                            for (var i = 0; i < 4; i++)
                              Expanded(
                                child: Container(
                                  height: 4,
                                  margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
                                  decoration: BoxDecoration(
                                    color: i <= _model.step ? AppColors.primary : AppColors.line,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: NexLayout.pagePadding(context, top: 8, bottom: 16),
                          children: [
                            if (_model.error != null) ...[
                              ErrorBanner(message: _model.error!, onClose: _model.clearError),
                              const SizedBox(height: 12),
                            ],
                            if (_model.step == 0) _customerStep(),
                            if (_model.step == 1) _intakeStep(),
                            if (_model.step == 2) _devicesStep(),
                            if (_model.step == 3) _reviewStep(),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Row(
                          children: [
                            if (_model.step > 0)
                              Expanded(
                                child: SecondaryButton(
                                  label: 'Back',
                                  onPressed: () {
                                    _model.step -= 1;
                                    _model.refresh();
                                  },
                                ),
                              ),
                            if (_model.step > 0) const SizedBox(width: 10),
                            Expanded(
                              child: PrimaryButton(
                                label: _model.step == 3 ? 'Create entry' : 'Continue',
                                busy: _model.busy,
                                onPressed: _next,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _customerStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Who is the device for?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('Search an existing customer or create one with the ERP fields.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        if (_model.customer != null)
          SurfaceCard(
            child: Text('${_model.customer!.name}\n${_model.customer!.code} · ${_model.customer!.phone}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: _model.customer == null ? 'Find or create customer' : 'Change customer',
          onPressed: () async {
            final customer = await Navigator.of(context).push<Customer>(
              MaterialPageRoute(builder: (_) => const CustomersView(selectMode: true)),
            );
            if (customer != null) _model.selectCustomer(customer);
          },
        ),
      ],
    );
  }

  Widget _intakeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Intake details', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _model.draft.branchId,
          decoration: const InputDecoration(labelText: 'Branch'),
          items: [
            for (final branch in _model.branches)
              DropdownMenuItem(value: branch.id, child: Text(branch.name)),
          ],
          onChanged: _model.setBranch,
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Received date'),
          subtitle: Text(_format(_model.draft.received)),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              firstDate: DateTime(2024),
              lastDate: DateTime.now().add(const Duration(days: 1)),
              initialDate: _model.draft.received,
            );
            if (picked != null) _model.setReceived(picked);
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Estimated ready date'),
          subtitle: Text(_model.draft.estimatedReady == null ? 'Not set' : _format(_model.draft.estimatedReady!)),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              firstDate: DateTime(2024),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              initialDate: _model.draft.estimatedReady ?? DateTime.now(),
            );
            if (picked != null) _model.setReady(picked);
          },
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Entry notes'),
          minLines: 2,
          maxLines: 4,
          onChanged: _model.setNotes,
        ),
      ],
    );
  }

  Widget _devicesStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Devices on this entry', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('Each device keeps its own complaints, assignment and later repair progress.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        for (var i = 0; i < _model.draft.devices.length; i++) ...[
          _DeviceEditor(model: _model, draft: _model.draft.devices[i], index: i),
          const SizedBox(height: 12),
        ],
        SecondaryButton(label: 'Add device', icon: Icons.add, onPressed: _model.addDevice),
      ],
    );
  }

  Widget _reviewStep() {
    final branch = _model.branches.where((item) => item.id == _model.draft.branchId).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Review', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        SurfaceCard(
          child: Column(
            children: [
              InfoRow(label: 'Customer', value: _model.customer?.name ?? '-'),
              InfoRow(label: 'Branch', value: branch.isEmpty ? '-' : branch.first.name),
              InfoRow(label: 'Devices', value: '${_model.draft.devices.length}'),
              if (_model.draft.notes.isNotEmpty) InfoRow(label: 'Notes', value: _model.draft.notes),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _next() async {
    final problem = _model.validateStep();
    if (problem != null) {
      _model.error = problem;
      _model.refresh();
      return;
    }
    if (_model.step < 3) {
      if (_model.step == 1 && _model.draft.devices.isEmpty) _model.addDevice();
      _model.step += 1;
      _model.error = null;
      _model.refresh();
      return;
    }
    final id = await _model.save();
    if (!mounted || id == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => EntryDetailView(entryId: id)),
    );
  }

  String _format(DateTime value) => '${value.day}/${value.month}/${value.year}';
}

class _DeviceEditor extends StatelessWidget {
  const _DeviceEditor({required this.model, required this.draft, required this.index});

  final EntryCreateViewModel model;
  final DeviceDraft draft;
  final int index;

  @override
  Widget build(BuildContext context) {
    final type = model.typeById(draft.serviceTypeId);
    return SurfaceCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Device ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
              if (model.draft.devices.length > 1)
                IconButton(onPressed: () => model.removeDevice(index), icon: const Icon(Icons.close)),
            ],
          ),
          DropdownButtonFormField<String>(
            initialValue: draft.serviceTypeId,
            decoration: const InputDecoration(labelText: 'Service type'),
            items: [
              for (final item in model.types) DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (value) {
              draft.serviceTypeId = value;
              draft.modelId = null;
              model.refresh();
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: draft.modelId,
            decoration: const InputDecoration(labelText: 'Model'),
            items: [
              for (final item in model.modelsFor(draft.serviceTypeId))
                DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (value) {
              draft.modelId = value;
              model.refresh();
            },
          ),
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(labelText: 'Description'),
            onChanged: (value) => draft.description = value,
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              children: [
                for (final complaint in type?.complaintTemplates ?? const <String>[])
                  FilterChip(
                    label: Text(complaint),
                    selected: draft.complaints.contains(complaint),
                    onSelected: (selected) {
                      if (selected) {
                        draft.complaints.add(complaint);
                      } else {
                        draft.complaints.remove(complaint);
                      }
                      model.refresh();
                    },
                  ),
              ],
            ),
          ),
          TextField(
            decoration: const InputDecoration(labelText: 'Other complaint'),
            onSubmitted: (value) {
              if (value.trim().isEmpty) return;
              draft.complaints.add(value.trim());
              model.refresh();
            },
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              children: [
                for (final item in type?.accessoryTemplates ?? const <String>[])
                  FilterChip(
                    label: Text(item),
                    selected: draft.accessories.contains(item),
                    onSelected: (selected) {
                      if (selected) {
                        draft.accessories.add(item);
                      } else {
                        draft.accessories.remove(item);
                      }
                      model.refresh();
                    },
                  ),
              ],
            ),
          ),
          for (final field in type?.customFields ?? const <CustomFieldDef>[])
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                decoration: InputDecoration(labelText: field.required ? '${field.label} *' : field.label),
                onChanged: (value) => draft.customFields[field.key] = value,
              ),
            ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('In warranty'),
            value: draft.inWarranty,
            onChanged: (value) {
              draft.inWarranty = value;
              model.refresh();
            },
          ),
          DropdownButtonFormField<String>(
            initialValue: draft.technicianId,
            decoration: const InputDecoration(labelText: 'Assign technician'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Leave unassigned')),
              for (final tech in model.techniciansFor(draft.serviceTypeId))
                DropdownMenuItem(value: tech.id, child: Text(tech.name)),
            ],
            onChanged: (value) {
              draft.technicianId = value;
              model.refresh();
            },
          ),
        ],
      ),
    );
  }
}
