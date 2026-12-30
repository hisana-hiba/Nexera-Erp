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
import '../../../core/widgets/service_sticker.dart';
import '../../billing/view/bill_preview_view.dart';
import '../../returns/view/return_form_view.dart';
import '../../work/view/device_work_view.dart';
import '../viewmodel/entry_detail_view_model.dart';

class EntryDetailView extends StatefulWidget {
  const EntryDetailView({super.key, required this.entryId});

  final String entryId;

  @override
  State<EntryDetailView> createState() => _EntryDetailViewState();
}

class _EntryDetailViewState extends State<EntryDetailView> {
  late final EntryDetailViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = EntryDetailViewModel(context.read<ErpRepository>(), widget.entryId)..load();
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
          appBar: AppBar(title: Text(detail?.entry.serviceNo ?? 'Service entry')),
          body: PageFrame(
            child: _model.loading && detail == null
                ? const LoadingBlock()
                : detail == null
                ? ErrorBanner(message: _model.error ?? 'Entry unavailable.')
                : ListView(
                    padding: NexLayout.pagePadding(context, top: 8, bottom: 28),
                    children: [
                      if (_model.error != null) ...[
                        ErrorBanner(message: _model.error!, onClose: _model.clearError),
                        const SizedBox(height: 12),
                      ],
                      SurfaceCard(
                        child: Column(
                          children: [
                            InfoRow(label: 'Customer', value: detail.customer.name),
                            InfoRow(label: 'Phone', value: detail.customer.phone),
                            InfoRow(label: 'Branch', value: detail.branch.name),
                            InfoRow(label: 'Received', value: formatDate(detail.entry.receivedAt)),
                            InfoRow(label: 'Ready date', value: detail.entry.estimatedReady == null ? 'Not set' : formatDate(detail.entry.estimatedReady!)),
                            InfoRow(label: 'Status', value: StageStyle.entryLabel(detail.status)),
                            if (detail.entry.notes.isNotEmpty) InfoRow(label: 'Notes', value: detail.entry.notes),
                            if (detail.entry.isReturn)
                              InfoRow(label: 'Return of', value: detail.entry.returnOfServiceNo ?? '-'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const SectionTitle('Devices'),
                      for (final item in detail.devices) ...[
                        SurfaceCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DeviceWorkView(deviceId: item.device.id),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.model.name,
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                    ),
                                  ),
                                  StagePill(stage: item.device.stage),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('${item.serviceType.name}${item.model.brand.isEmpty ? '' : ' · ${item.model.brand}'}'),
                              if (item.device.description.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(item.device.description),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                item.device.complaints.map((c) => c.title).join(', '),
                                style: const TextStyle(color: AppColors.muted),
                              ),
                              if (item.device.accessories.isNotEmpty)
                                InfoRow(label: 'Accessories', value: item.device.accessories.join(', ')),
                              if (item.device.customValues.isNotEmpty)
                                for (final field in item.serviceType.customFields)
                                  if ((item.device.customValues[field.key] ?? item.device.customValues[field.id] ?? '').isNotEmpty)
                                    InfoRow(label: field.label, value: item.device.customValues[field.key] ?? item.device.customValues[field.id]!),
                              InfoRow(label: 'Estimate', value: money(item.device.estimate)),
                              InfoRow(
                                label: 'Warranty',
                                value: item.device.inWarranty
                                    ? 'In warranty${item.device.warrantyNote.isEmpty ? '' : ' · ${item.device.warrantyNote}'}'
                                    : 'Out of warranty',
                              ),
                              InfoRow(label: 'Assignment', value: item.technicianName ?? 'Unassigned'),
                              if (item.rackName != null) InfoRow(label: 'Location', value: item.rackName!),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (_model.sticker != null) ...[
                        const SectionTitle('Service sticker'),
                        ServiceSticker(
                          config: _model.sticker!,
                          serviceNo: detail.entry.serviceNo,
                          customer: detail.customer.name,
                          device: detail.devices.map((item) => item.model.name).join(', '),
                          branch: detail.branch.name,
                          date: formatDate(detail.entry.receivedAt),
                        ),
                      ],
                      if (detail.bills.isNotEmpty) ...[
                        const SectionTitle('Linked bills'),
                        for (final bill in detail.bills)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SurfaceCard(
                              child: InfoRow(
                                label: bill.billNo,
                                value: '${money(bill.outstanding)} due',
                              ),
                            ),
                          ),
                      ],
                      const SectionTitle('Activity'),
                      if (detail.activities.isEmpty)
                        const Text('No activity yet.', style: TextStyle(color: AppColors.muted))
                      else
                        for (final event in detail.activities.take(12))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${event.detail}\n${event.actor} · ${formatDate(event.at)}'),
                          ),
                      const SizedBox(height: 12),
                      if (user?.can(Perm.billCreate) ?? false)
                        PrimaryButton(
                          label: 'Bill preview',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => BillPreviewView(entryId: detail.entry.id),
                            ),
                          ),
                        ),
                      if ((user?.can(Perm.returns) ?? false) &&
                          detail.devices.any((item) => item.device.stage == DeviceStage.completed)) ...[
                        const SizedBox(height: 8),
                        SecondaryButton(
                          label: 'Book a service return',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ReturnFormView(
                                deviceId: detail.devices
                                    .firstWhere((item) => item.device.stage == DeviceStage.completed)
                                    .device
                                    .id,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if ((user?.can(Perm.entryCancel) ?? false) &&
                          detail.status != EntryStatus.closed &&
                          detail.status != EntryStatus.cancelled) ...[
                        const SizedBox(height: 8),
                        SecondaryButton(
                          label: 'Cancel entry',
                          onPressed: () async {
                            final reason = await showReasonSheet(
                              context,
                              title: 'Cancel service entry',
                              hint: 'Why is this entry being cancelled?',
                              confirm: 'Cancel entry',
                            );
                            if (reason == null) return;
                            await _model.cancel(reason);
                          },
                        ),
                      ],
                    ],
                  ),
          ),
        );
      },
    );
  }
}
