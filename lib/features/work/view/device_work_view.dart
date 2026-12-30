import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/entities.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../billing/view/bill_detail_view.dart';
import '../../billing/view/bill_preview_view.dart';
import '../../requests/view/complaint_request_view.dart';
import '../../requests/view/spare_request_view.dart';
import '../viewmodel/device_work_view_model.dart';

class DeviceWorkView extends StatefulWidget {
  const DeviceWorkView({super.key, required this.deviceId});

  final String deviceId;

  @override
  State<DeviceWorkView> createState() => _DeviceWorkViewState();
}

class _DeviceWorkViewState extends State<DeviceWorkView> {
  late final DeviceWorkViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = DeviceWorkViewModel(
      context.read<ErpRepository>(),
      context.read<SessionViewModel>(),
      widget.deviceId,
    )..load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        final detail = _model.detail;
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            backgroundColor: AppColors.bg,
            title: const Text('Service Details'),
          ),
          body: PageFrame(
            child: _model.loading && detail == null
                ? const LoadingBlock()
                : detail == null
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: ErrorBanner(message: _model.error ?? 'Device unavailable.'),
                  )
                : ListView(
                    padding: NexLayout.pagePadding(context, bottom: 28),
                    children: [
                      if (_model.error != null) ...[
                        ErrorBanner(message: _model.error!, onClose: _model.clearError),
                        const SizedBox(height: 12),
                      ],
                      _header(detail),
                      const SizedBox(height: 12),
                      StatusBanner(message: detail.device.stage == DeviceStage.incoming
                          ? 'Accept the assignment to start repair, or reject it so it can be reassigned. Rejection does not cancel the entry.'
                          : 'Next: ${_next(detail.device, user)}'),
                      if (detail.device.cantRepair) ...[
                        const SizedBox(height: 10),
                        StatusBanner(
                          message: 'Cannot repair. ${detail.device.cantRepairExplanation}',
                          color: AppColors.warning,
                          background: AppColors.warningSoft,
                          icon: Icons.report_gmailerrorred_outlined,
                        ),
                      ],
                      const SizedBox(height: 16),
                      _heading(
                        'Complaints (${detail.device.complaints.length})',
                        icon: Icons.search_rounded,
                        trailing: _canRepair(detail, user)
                            ? TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                onPressed: () => _openComplaint(detail),
                                child: const Text('Request fault'),
                              )
                            : null,
                      ),
                      if (detail.device.complaints.isEmpty)
                        _panel(
                          child: const Text('No complaints recorded.', style: TextStyle(color: AppColors.muted, height: 1.35)),
                        )
                      else
                        _panel(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < detail.device.complaints.length; i++) ...[
                                if (i > 0) const Divider(height: 1, indent: 44, endIndent: 12),
                                _complaintTile(detail, detail.device.complaints[i], user),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      _heading('Diagnosis and notes', icon: Icons.edit_note_rounded),
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail.device.diagnosis.isEmpty ? 'No diagnosis yet.' : detail.device.diagnosis,
                              style: const TextStyle(height: 1.45, fontSize: 15),
                            ),
                            for (final note in detail.device.notes) ...[
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              Text(note.text, style: const TextStyle(height: 1.4)),
                              const SizedBox(height: 2),
                              Text('${note.actor} · ${formatDate(note.at)}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                            ],
                            if (_canRepair(detail, user)) ...[
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(child: _softButton('Diagnosis', () => _diagnosis(detail))),
                                  const SizedBox(width: 8),
                                  Expanded(child: _softButton('Add note', () => _note(detail))),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SectionTitle('Parts, consumables and charges'),
                      if (detail.parts.isEmpty && detail.device.charges.isEmpty)
                        const Text('Nothing recorded yet.', style: TextStyle(color: AppColors.muted))
                      else
                        _panel(
                          child: Column(
                            children: [
                              for (final charge in detail.device.charges)
                                InfoRow(label: charge.label, value: money(charge.amount)),
                              for (final part in detail.parts.where((part) => part.unused > 0))
                                if (_canRepair(detail, user))
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed: () => _returnUnused(part),
                                      child: Text('Return unused ${part.productName}'),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      if (_canRepair(detail, user)) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _softButton('Request part', () => _openSpare(detail))),
                            const SizedBox(width: 8),
                            Expanded(child: _softButton('Additional fault', () => _openComplaint(detail))),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: _softButton('Consumable', () => _consumable(detail))),
                            const SizedBox(width: 8),
                            Expanded(child: _softButton('Charge', () => _charge(detail))),
                          ],
                        ),
                      ],
                      if (detail.spareRequests.isNotEmpty || detail.complaintRequests.isNotEmpty || detail.purchaseRequests.isNotEmpty) ...[
                        const SectionTitle('Requests'),
                        for (final request in detail.spareRequests) _requestCard(request.productName, request.status.name, request.rejectionReason),
                        for (final request in detail.complaintRequests) _requestCard(request.title, request.status.name, request.reviewerRemark),
                        for (final request in detail.purchaseRequests)
                          _requestCard('Purchase · ${request.productName}', request.status.name, request.purchaseVoucherNo),
                      ],
                      if (user?.can(Perm.qcRead) == true && detail.device.qcHistory.isNotEmpty) ...[
                        const SectionTitle('Quality checks'),
                        for (var i = 0; i < detail.device.qcHistory.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _panel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(detail.device.qcHistory[i].passed ? 'Passed' : 'Failed', style: TextStyle(fontWeight: FontWeight.w700, color: detail.device.qcHistory[i].passed ? AppColors.success : AppColors.danger)),
                                const SizedBox(height: 2),
                                Text('${detail.device.qcHistory[i].actor} · ${formatDate(detail.device.qcHistory[i].at)}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                if (detail.device.qcHistory[i].remarks.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(detail.device.qcHistory[i].remarks, style: const TextStyle(height: 1.35)),
                                ],
                                for (final check in detail.device.qcHistory[i].checks)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text('${check.passed == true ? 'Pass' : 'Fail'} · ${check.label}${check.remark.isEmpty ? '' : ' · ${check.remark}'}', style: const TextStyle(height: 1.3)),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      if (detail.device.stage == DeviceStage.qualityCheck && user?.can(Perm.qcUpdate) == true) ...[
                        const SectionTitle('Checklist'),
                        for (final check in detail.device.qcDraft) _qcRow(check),
                        const SizedBox(height: 8),
                        PrimaryButton(label: 'Submit quality check', busy: _model.busy, onPressed: _submitQc),
                      ] else if (detail.device.stage == DeviceStage.qualityCheck)
                        const StatusBanner(message: 'Waiting for an authorised quality check.'),
                      if (detail.rack != null || detail.device.stage == DeviceStage.readyRack) ...[
                        const SectionTitle('Storage'),
                        _panel(
                          child: Text(detail.rack == null ? 'No rack recorded yet.' : '${detail.rack!.name} · ${detail.device.shelf ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
                        ),
                      ],
                      if (detail.device.stage == DeviceStage.readyRack && user?.can(Perm.rackUpdate) == true) ...[
                        const SizedBox(height: 8),
                        PrimaryButton(label: 'Set rack and shelf', onPressed: () => _rack(detail)),
                        const SizedBox(height: 8),
                        SecondaryButton(label: 'Move to Collect & Bill', onPressed: () => _model.run(() => _model.repo.moveToCollect(detail.device.id))),
                      ],
                      if (detail.bill != null) ...[
                        const SectionTitle('Bill'),
                        _panel(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => BillDetailView(billId: detail.bill!.id)),
                          ),
                          child: InfoRow(label: detail.bill!.billNo, value: '${money(detail.bill!.outstanding)} outstanding'),
                        ),
                      ],
                      const SectionTitle('Activity'),
                      if (detail.device.activity.isNotEmpty)
                        _panel(
                          child: Column(
                            children: [
                              for (var i = 0; i < detail.device.activity.take(8).length; i++)
                                _activityRow(
                                  title: detail.device.activity[i].title,
                                  detail: '${detail.device.activity[i].detail}\n${detail.device.activity[i].actor}',
                                  last: i == detail.device.activity.take(8).length - 1,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          bottomNavigationBar: detail == null ? null : _actions(detail, user),
        );
      },
    );
  }

  Widget _panel({required Widget child, EdgeInsets padding = const EdgeInsets.all(14), VoidCallback? onTap}) {
    const radius = BorderRadius.all(Radius.circular(18));
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.fromBorderSide(BorderSide(color: AppColors.line)),
        boxShadow: [BoxShadow(color: Color(0x0A4B0F1E), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }

  Widget _heading(String title, {IconData? icon, Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 17, color: AppColors.primary),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: -0.2)),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _softButton(String label, VoidCallback onPressed) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryDark,
        backgroundColor: Colors.white,
        minimumSize: const Size.fromHeight(46),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    );
  }

  Widget _header(dynamic detail) {
    final accessories = detail.device.accessories as List<String>;
    final stage = detail.device.stage as DeviceStage;
    final phone = detail.customer.phone as String;
    return _panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.smartphone_rounded, color: AppColors.primary, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            detail.entry.serviceNo as String,
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StagePill(stage: stage),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail.customer.name as String,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined, size: 14, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(phone, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _meta(Icons.smartphone_outlined, detail.model.name as String)),
              const SizedBox(width: 8),
              Expanded(child: _meta(Icons.event_outlined, dueLabel(detail.entry.estimatedReady))),
            ],
          ),
          if (detail.technician != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Assigned to ${detail.technician!.name}',
                    style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          _StageTrack(stage: stage),
          if (accessories.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in accessories)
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
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 16, color: AppColors.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityRow({required String title, required String detail, required bool last}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.soft, width: 2),
                  ),
                ),
                if (!last) Expanded(child: Container(width: 2, color: AppColors.line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(detail, style: const TextStyle(color: AppColors.muted, height: 1.3)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _complaintTile(dynamic detail, DeviceComplaint complaint, AppUser? user) {
    final resolved = complaint.resolved;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            resolved ? Icons.check_circle : Icons.circle_outlined,
            color: resolved ? AppColors.success : AppColors.warning,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(complaint.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  resolved ? 'Resolved' : (complaint.unresolvedReason.isEmpty ? 'Still open' : complaint.unresolvedReason),
                  style: TextStyle(color: resolved ? AppColors.success : AppColors.warning, height: 1.3),
                ),
              ],
            ),
          ),
          if (_canRepair(detail, user))
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'resolved') {
                  await _model.run(() => _model.repo.setComplaintResolution(detail.device.id, complaint.id, true, ''));
                  return;
                }
                final reason = await showReasonSheet(context, title: 'Unresolved complaint', hint: 'Why is this still open?', confirm: 'Save');
                if (reason == null) return;
                await _model.run(() => _model.repo.setComplaintResolution(detail.device.id, complaint.id, false, reason));
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'resolved', child: Text('Mark resolved')),
                PopupMenuItem(value: 'open', child: Text('Mark unresolved')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _requestCard(String title, String status, String? note) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(999)),
                  child: Text(status, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12)),
                ),
              ],
            ),
            if ((note ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(note!, style: const TextStyle(color: AppColors.muted, height: 1.35)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _qcRow(QcCheck check) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _panel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(check.isGate ? '${check.label} · Required' : check.label, style: const TextStyle(fontWeight: FontWeight.w600))),
            TextButton(onPressed: () { check.passed = true; _model.refresh(); }, child: Text('Pass', style: TextStyle(color: check.passed == true ? AppColors.success : AppColors.muted, fontWeight: FontWeight.w700))),
            TextButton(onPressed: () { check.passed = false; _model.refresh(); }, child: Text('Fail', style: TextStyle(color: check.passed == false ? AppColors.danger : AppColors.muted, fontWeight: FontWeight.w700))),
          ],
        ),
      ),
    );
  }

  Widget? _actions(dynamic detail, AppUser? user) {
    final stage = detail.device.stage as DeviceStage;
    final buttons = <Widget>[];
    if (stage == DeviceStage.incoming && user?.can(Perm.accept) == true) {
      buttons.add(Expanded(child: SecondaryButton(label: 'Reject', onPressed: () => _reject(detail))));
      buttons.add(const SizedBox(width: 10));
      buttons.add(Expanded(child: PrimaryButton(label: 'Accept', busy: _model.busy, onPressed: () => _model.run(() => _model.repo.accept(detail.device.id)))));
    } else if (stage == DeviceStage.serviceEntry && user?.can(Perm.assign) == true) {
      buttons.add(Expanded(child: PrimaryButton(label: 'Assign technician', onPressed: () => _assign(detail))));
    } else if ((stage == DeviceStage.repair || stage == DeviceStage.waitingSpare) && user?.can(Perm.repair) == true) {
      buttons.add(Expanded(child: PrimaryButton(label: 'Submit outcome', onPressed: () => _outcome(detail))));
    } else if (stage == DeviceStage.collectBill && user?.can(Perm.billCreate) == true && detail.bill == null) {
      buttons.add(Expanded(child: PrimaryButton(label: 'Generate bill', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BillPreviewView(entryId: detail.entry.id))))));
    } else if (stage == DeviceStage.collectBill && user?.can(Perm.handover) == true) {
      buttons.add(Expanded(child: PrimaryButton(label: detail.device.cantRepair ? 'Hand over unrepaired' : 'Complete handover', onPressed: () => _handover(detail))));
    }
    if (buttons.isEmpty) return null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(children: buttons),
        ),
      ),
    );
  }

  bool _canRepair(dynamic detail, AppUser? user) {
    final stage = detail.device.stage as DeviceStage;
    return user?.can(Perm.repair) == true && (stage == DeviceStage.repair || stage == DeviceStage.waitingSpare);
  }

  String _next(ServiceDevice device, AppUser? user) {
    return switch (device.stage) {
      DeviceStage.incoming => 'Accept or reject',
      DeviceStage.repair => 'Record work, then submit an outcome',
      DeviceStage.waitingSpare => 'Spare request in progress',
      DeviceStage.qualityCheck => user?.can(Perm.qcUpdate) == true ? 'Complete the checklist' : 'Waiting for quality check',
      DeviceStage.readyRack => 'Record the rack and shelf',
      DeviceStage.collectBill => device.cantRepair ? 'Bill or hand over unrepaired' : 'Generate the bill and collect cash',
      DeviceStage.serviceEntry => 'Assign a technician',
      DeviceStage.completed => 'Completed',
      DeviceStage.cancelled => 'Cancelled',
    };
  }

  Future<void> _reject(dynamic detail) async {
    final reason = await showReasonSheet(context, title: 'Reject assignment', hint: 'Why are you sending this back?', confirm: 'Reject');
    if (reason == null) return;
    await _model.run(() => _model.repo.reject(detail.device.id, reason));
  }

  Future<void> _assign(dynamic detail) async {
    final techs = _model.technicians;
    if (!mounted || techs.isEmpty) return;
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final tech in techs)
              ListTile(title: Text(tech.name), subtitle: Text(tech.designation ?? tech.role), onTap: () => Navigator.pop(context, tech.id)),
          ],
        ),
      ),
    );
    if (id == null) return;
    await _model.run(() => _model.repo.assign(detail.device.id, id));
  }

  Future<void> _diagnosis(dynamic detail) async {
    final text = await showReasonSheet(context, title: 'Diagnosis', hint: 'What did you find?', confirm: 'Save');
    if (text == null) return;
    await _model.run(() => _model.repo.saveDiagnosis(detail.device.id, text));
  }

  Future<void> _note(dynamic detail) async {
    final text = await showReasonSheet(context, title: 'Work note', hint: 'What work was done?', confirm: 'Add note');
    if (text == null) return;
    await _model.run(() => _model.repo.addNote(detail.device.id, text));
  }

  Future<void> _openSpare(dynamic detail) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SpareRequestView(deviceId: detail.device.id, branchId: detail.branch.id)));
  }

  Future<void> _openComplaint(dynamic detail) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ComplaintRequestView(deviceId: detail.device.id)));
  }

  Future<void> _consumable(dynamic detail) async {
    final products = await _model.repo.searchProducts('', detail.branch.id, ProductKind.consumable);
    if (!mounted || products.isEmpty) return;
    final product = await showModalBottomSheet<CatalogProduct>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in products)
              ListTile(
                title: Text(item.name),
                subtitle: Text('${money(item.price)} · stock ${item.stockAt(detail.branch.id)}'),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      ),
    );
    if (product == null) return;
    await _model.run(() => _model.repo.addConsumable(detail.device.id, product.id, 1));
  }

  Future<void> _charge(dynamic detail) async {
    final label = TextEditingController();
    final amount = TextEditingController();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: label, decoration: const InputDecoration(labelText: 'Charge')),
            const SizedBox(height: 8),
            TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount')),
            const SizedBox(height: 12),
            PrimaryButton(label: 'Add charge', onPressed: () => Navigator.pop(context, true)),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final value = double.tryParse(amount.text) ?? 0;
    await _model.run(() => _model.repo.addCharge(detail.device.id, label.text, value, ChargeKind.labour));
  }

  Future<void> _returnUnused(PartIssue part) async {
    final ok = await showConfirm(context, title: 'Return unused part', message: 'Return 1 ${part.productName} to branch stock?');
    if (!ok) return;
    final deviceId = _model.detail?.device.id;
    if (deviceId == null) return;
    await _model.run(() => _model.repo.returnUnused(deviceId, part.id, 1));
  }

  Future<void> _submitQc() async {
    final device = _model.detail?.device;
    if (device == null) return;
    if (device.qcDraft.any((check) => check.passed == null)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Complete every quality check.')));
      return;
    }
    final failed = device.qcDraft.any((check) => check.passed == false);
    var remarks = '';
    if (failed) {
      final text = await showReasonSheet(context, title: 'Failed quality check', hint: 'What failed and what should happen next?', confirm: 'Submit');
      if (text == null) return;
      remarks = text;
    }
    await _model.run(() => _model.repo.submitQc(device.id, device.qcDraft, remarks));
  }

  Future<void> _rack(dynamic detail) async {
    final racks = await _model.repo.racks(branchId: detail.branch.id);
    final currentRackId = detail.device.rackId ?? '';
    final branchRacks = racks
        .where((rack) =>
            rack.isActive &&
            (rack.free > 0 || rack.id == currentRackId) &&
            rack.branchId == detail.branch.id)
        .toList();
    if (!mounted || branchRacks.isEmpty) return;
    StorageRack? rack = branchRacks.cast<StorageRack?>().firstWhere(
          (item) => item?.id == currentRackId,
          orElse: () => branchRacks.first,
        );
    final shelf = TextEditingController(text: detail.device.shelf ?? '');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: rack?.id,
                decoration: const InputDecoration(labelText: 'Rack'),
                items: [for (final item in branchRacks) DropdownMenuItem(value: item.id, child: Text(item.name))],
                onChanged: (value) => setLocal(() {
                  rack = branchRacks.firstWhere((item) => item.id == value);
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: shelf,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Shelf (optional)',
                  hintText: 'e.g. Middle, Top, Row 2',
                ),
              ),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Save location', onPressed: () => Navigator.pop(context, true)),
            ],
          ),
        ),
      ),
    );
    final typedShelf = shelf.text.trim();
    shelf.dispose();
    if (saved != true || rack == null) return;
    await _model.run(
      () => _model.repo.setRack(
        detail.device.id,
        rack!.id,
        typedShelf,
        branchId: detail.branch.id,
        entryId: detail.entry.id,
      ),
    );
  }

  Future<void> _outcome(dynamic detail) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: const Text('Repaired'), subtitle: const Text('Send to quality check'), onTap: () => Navigator.pop(context, 'repaired')),
            ListTile(title: const Text('Cannot repair'), subtitle: const Text('Route to Collect & Bill. The entry stays open.'), onTap: () => Navigator.pop(context, 'cannot')),
            ListTile(title: const Text('Requires another technician'), subtitle: const Text('Reassign. The new technician must accept.'), onTap: () => Navigator.pop(context, 'reassign')),
            ListTile(title: const Text('Completed portion / handoff'), subtitle: const Text('Hand off the finished portion. History is kept.'), onTap: () => Navigator.pop(context, 'handoff')),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final pendingSpares = [
      for (final request in detail.spareRequests)
        if (request.status == SpareRequestStatus.pending) request,
    ];
    if (pendingSpares.isNotEmpty && (choice == 'repaired' || choice == 'cannot')) {
      _model.error = 'Resolve pending spare requests before moving to Quality Check.';
      _model.refresh();
      return;
    }
    if (choice == 'repaired') {
      await _model.run(() => _model.repo.submitRepaired(detail.device.id));
      return;
    }
    if (choice == 'cannot') {
      final reason = await showReasonSheet(context, title: 'Cannot repair', hint: 'Explain why this device cannot be repaired.', confirm: 'Submit');
      if (reason == null) return;
      await _model.run(() => _model.repo.submitCannotRepair(detail.device.id, reason));
      return;
    }
    final techs = _model.technicians.where((tech) => tech.id != detail.device.technicianId).toList();
    if (techs.isEmpty) {
      _model.error = 'No other eligible technician is available.';
      _model.refresh();
      return;
    }
    final techId = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final tech in techs)
              ListTile(title: Text(tech.name), onTap: () => Navigator.pop(context, tech.id)),
          ],
        ),
      ),
    );
    if (techId == null || !mounted) return;
    final reason = await showReasonSheet(
      context,
      title: choice == 'handoff' ? 'Handoff note' : 'Reassignment reason',
      hint: choice == 'handoff' ? 'What portion did you complete?' : 'Why does another technician need to take this?',
      confirm: choice == 'handoff' ? 'Hand off' : 'Reassign',
    );
    if (reason == null) return;
    await _model.run(() => _model.repo.reassign(detail.device.id, techId, reason, handoff: choice == 'handoff'));
  }

  Future<void> _handover(dynamic detail) async {
    final bill = detail.bill;
    final outstanding = bill?.outstanding ?? 0;
    if (bill != null && outstanding > 0) {
      final ok = await showConfirm(
        context,
        title: 'Balance still due',
        message: '${money(outstanding)} is still outstanding. Hand over and leave the balance on the service bill?',
        confirm: 'Hand over',
      );
      if (!ok) return;
      await _model.run(() => _model.repo.completeHandover(detail.device.id, allowOutstanding: true));
      return;
    }
    await _model.run(() => _model.repo.completeHandover(detail.device.id));
  }
}

class _StageTrack extends StatelessWidget {
  const _StageTrack({required this.stage});

  final DeviceStage stage;

  @override
  Widget build(BuildContext context) {
    const labels = ['Received', 'Assigned', 'Repair', 'QC', 'Ready'];
    final index = switch (stage) {
      DeviceStage.serviceEntry => 0,
      DeviceStage.incoming => 1,
      DeviceStage.repair || DeviceStage.waitingSpare => 2,
      DeviceStage.qualityCheck => 3,
      DeviceStage.readyRack || DeviceStage.collectBill || DeviceStage.completed => 4,
      DeviceStage.cancelled => 0,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: 22,
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i == 0 ? Colors.transparent : (i <= index ? AppColors.primary : AppColors.line),
                        ),
                      ),
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i <= index ? AppColors.primary : Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: i <= index ? AppColors.primary : AppColors.line, width: 2),
                        ),
                        child: i < index
                            ? const Icon(Icons.check, size: 12, color: Colors.white)
                            : i == index
                                ? Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                  )
                                : null,
                      ),
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i == labels.length - 1 ? Colors.transparent : (i < index ? AppColors.primary : AppColors.line),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                    color: i == index ? AppColors.primary : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
