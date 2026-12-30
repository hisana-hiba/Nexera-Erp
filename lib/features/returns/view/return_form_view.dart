import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/drafts.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../service_entry/view/entry_detail_view.dart';
import '../viewmodel/returns_view_model.dart';

class ReturnFormView extends StatefulWidget {
  const ReturnFormView({super.key, this.deviceId});

  final String? deviceId;

  @override
  State<ReturnFormView> createState() => _ReturnFormViewState();
}

class _ReturnFormViewState extends State<ReturnFormView> {
  late final ReturnsViewModel _model;
  final _draft = ReturnDraft();
  final _reason = TextEditingController();
  final _complaint = TextEditingController();
  final _part = TextEditingController();
  final _refund = TextEditingController();
  String _condition = 'Reusable';

  @override
  void initState() {
    super.initState();
    _draft.deviceId = widget.deviceId;
    _model = ReturnsViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _reason.dispose();
    _complaint.dispose();
    _part.dispose();
    _refund.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        final selected = _model.eligible.where((item) => item.deviceId == _draft.deviceId).toList();
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            backgroundColor: AppColors.bg,
            title: const Text('Book return'),
          ),
          body: PageFrame(
            child: _model.loading
                ? const LoadingBlock()
                : ListView(
                    padding: NexLayout.pagePadding(context, top: 8, bottom: 28),
                    children: [
                      if (_model.error != null) ...[
                        ErrorBanner(message: _model.error!, onClose: _model.clearError),
                        const SizedBox(height: 12),
                      ],
                      if (selected.isNotEmpty) ...[
                        SurfaceCard(
                          child: Column(
                            children: [
                              InfoRow(label: 'Customer', value: selected.first.customerName),
                              InfoRow(label: 'Bill', value: selected.first.billNo ?? 'No bill'),
                              InfoRow(label: 'Collected', value: money(selected.first.paidAmount)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(color: AppColors.line),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Field(
                                label: 'Original device',
                                child: DropdownButtonFormField<String>(
                                  initialValue: _model.eligible.any((item) => item.deviceId == _draft.deviceId) ? _draft.deviceId : null,
                                  isExpanded: true,
                                  decoration: _input(hint: 'Select the original device'),
                                  items: [
                                    for (final item in _model.eligible)
                                      DropdownMenuItem(
                                        value: item.deviceId,
                                        child: Text('${item.serviceNo} · ${item.deviceLabel}', overflow: TextOverflow.ellipsis),
                                      ),
                                  ],
                                  onChanged: (value) => setState(() => _draft.deviceId = value),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _Field(
                                label: 'Return reason',
                                child: TextField(
                                  controller: _reason,
                                  minLines: 3,
                                  maxLines: 4,
                                  decoration: _input(hint: 'Why is the device coming back?'),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _Field(
                                label: 'Complaint',
                                child: TextField(
                                  controller: _complaint,
                                  textInputAction: TextInputAction.done,
                                  decoration: _input(hint: 'Type a complaint, then press done'),
                                  onSubmitted: (value) {
                                    if (value.trim().isEmpty) return;
                                    setState(() {
                                      _draft.complaints.add(value.trim());
                                      _complaint.clear();
                                    });
                                  },
                                ),
                              ),
                              if (_draft.complaints.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final item in _draft.complaints)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppColors.soft,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(item, style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600, fontSize: 12)),
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.line),
                                ),
                                child: SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Under warranty', style: TextStyle(fontWeight: FontWeight.w600)),
                                  value: _draft.underWarranty,
                                  activeThumbColor: AppColors.primary,
                                  onChanged: (value) => setState(() => _draft.underWarranty = value),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _Field(
                                label: 'Returned part',
                                child: TextField(
                                  controller: _part,
                                  decoration: _input(hint: 'Part name, if one comes back'),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _Field(
                                label: 'Part condition',
                                child: DropdownButtonFormField<String>(
                                  initialValue: _condition,
                                  isExpanded: true,
                                  decoration: _input(hint: 'Condition'),
                                  items: const [
                                    DropdownMenuItem(value: 'Reusable', child: Text('Reusable')),
                                    DropdownMenuItem(value: 'Damaged', child: Text('Damaged')),
                                    DropdownMenuItem(value: 'Scrap', child: Text('Scrap')),
                                  ],
                                  onChanged: (value) => setState(() => _condition = value ?? 'Reusable'),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _Field(
                                label: 'Refund',
                                child: TextField(
                                  controller: _refund,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: _input(hint: '0.00', prefix: '₹ '),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(label: 'Save return', busy: _model.busy, onPressed: _save),
                    ],
                  ),
          ),
        );
      },
    );
  }

  InputDecoration _input({required String hint, String? prefix}) {
    return InputDecoration(
      hintText: hint,
      prefixText: prefix,
      floatingLabelBehavior: FloatingLabelBehavior.never,
    );
  }

  Future<void> _save() async {
    _draft.reason = _reason.text;
    _draft.partName = _part.text;
    _draft.partQty = _part.text.trim().isEmpty ? 0 : 1;
    _draft.partCondition = _condition;
    final refund = double.tryParse(_refund.text);
    _draft.refund = refund;
    _model.busy = true;
    _model.refresh();
    final created = await _model.create(_draft);
    _model.busy = false;
    _model.refresh();
    if (!mounted || created == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => EntryDetailView(entryId: created.newEntryId)),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}
