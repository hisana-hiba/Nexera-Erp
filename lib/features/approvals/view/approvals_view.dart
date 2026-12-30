import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/entities.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../work/view/device_work_view.dart';
import '../../../ui/request_pages.dart';
import '../viewmodel/approvals_view_model.dart';

class ApprovalsView extends StatefulWidget {
  const ApprovalsView({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ApprovalsView> createState() => _ApprovalsViewState();
}

class _ApprovalsViewState extends State<ApprovalsView> {
  late final ApprovalsViewModel _model;
  final _search = TextEditingController();
  int _section = 0;

  @override
  void initState() {
    super.initState();
    _model = ApprovalsViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    final showPurchase = user?.can(Perm.purchasePost) == true;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: widget.embedded
          ? null
          : AppBar(
              backgroundColor: AppColors.bg,
              title: const Text('Spare parts & requests'),
            ),
      body: PageFrame(
        child: AnimatedBuilder(
        animation: _model,
        builder: (context, _) {
          if (_model.loading && _model.spares.isEmpty && _model.complaints.isEmpty) {
            return const LoadingBlock();
          }
          final chips = [
            'Spares (${_model.spares.length})',
            'Complaints (${_model.complaints.length})',
            if (showPurchase) 'Purchasing (${_model.purchases.length})',
          ];
          if (_section >= chips.length) _section = 0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.embedded)
                Padding(
                  padding: EdgeInsets.fromLTRB(NexLayout.gutter(context), 14, NexLayout.gutter(context), 0),
                  child: const Text('Spare parts & requests', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(NexLayout.gutter(context), 12, NexLayout.gutter(context), 0),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search part, requester or status',
                    prefixIcon: const Icon(Icons.search, color: AppColors.muted),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: AppColors.line)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: AppColors.line)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: AppColors.primary)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: NexLayout.gutter(context)),
                  itemCount: chips.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final selected = _section == index;
                    return Material(
                      color: selected ? AppColors.primary : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                        side: BorderSide(color: selected ? AppColors.primary : AppColors.line),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setState(() => _section = index),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Center(
                            child: Text(
                              chips[index],
                              style: TextStyle(
                                color: selected ? Colors.white : AppColors.ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              if (_model.error != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(NexLayout.gutter(context), 8, NexLayout.gutter(context), 0),
                  child: ErrorBanner(message: _model.error!, onClose: _model.clearError),
                ),
              Expanded(child: _body(user, showPurchase)),
            ],
          );
        },
        ),
      ),
    );
  }

  Widget _body(AppUser? user, bool showPurchase) {
    if (_section == 1) return _complaintList(user);
    if (_section == 2 && showPurchase) return _purchaseList();
    return _spareList(user);
  }

  bool _matches(String text) {
    final needle = _search.text.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return text.toLowerCase().contains(needle);
  }

  Widget _spareList(AppUser? user) {
    final items = _model.spares.where((item) {
      return _matches('${item.productName} ${item.requestedByName} ${item.status.name} ${item.rejectionReason ?? ''} ${item.reviewerRemark ?? ''}');
    }).toList();
    return _cards(
      empty: 'No spare requests.',
      count: items.length,
      children: [
        for (final item in items)
          _RequestCard(
            code: item.id.toUpperCase(),
            title: '${item.productName} × ${item.qty}',
            subtitle: 'Requested by ${item.requestedByName}',
            status: _spareStatus(item.status),
            note: item.status == SpareRequestStatus.rejected
                ? item.rejectionReason
                : item.reviewerRemark,
            action: user?.can(Perm.spareReview) == true && item.status == SpareRequestStatus.pending ? 'Review' : null,
            onOpen: () => _openDevice(item.deviceId),
            onAction: () => _reviewSpare(item),
          ),
      ],
    );
  }

  Widget _complaintList(AppUser? user) {
    final items = _model.complaints.where((item) {
      return _matches('${item.title} ${item.detail} ${item.requestedByName} ${item.status.name}');
    }).toList();
    return _cards(
      empty: 'No complaint requests.',
      count: items.length,
      children: [
        for (final item in items)
          _RequestCard(
            code: item.id.toUpperCase(),
            title: item.title,
            subtitle: '${item.requestedByName} · ${item.detail}',
            status: _complaintStatus(item.status),
            note: item.reviewerRemark,
            action: user?.can(Perm.complaintReview) == true && item.status == ComplaintRequestStatus.pending ? 'Review' : null,
            onOpen: () => _openDevice(item.deviceId),
            onAction: () => _reviewComplaint(item),
          ),
      ],
    );
  }

  Widget _purchaseList() {
    final items = _model.purchases.where((item) {
      return _matches('${item.productName} ${item.requestedByName} ${item.status.name} ${item.purchaseVoucherNo ?? ''}');
    }).toList();
    return _cards(
      empty: 'No purchase requests.',
      count: items.length,
      children: [
        for (final item in items)
          _RequestCard(
            code: item.id.toUpperCase(),
            title: '${item.productName} × ${item.qty}',
            subtitle: item.purchaseVoucherNo == null ? 'Requested by ${item.requestedByName}' : 'Voucher ${item.purchaseVoucherNo}',
            status: _purchaseStatus(item.status),
            note: null,
            action: item.status == PurchaseStatus.inReview || item.status == PurchaseStatus.purchased ? 'Post and fulfil' : null,
            onOpen: () => _openDevice(item.deviceId),
            onAction: () => _reviewPurchase(item),
          ),
      ],
    );
  }

  Widget _cards({required String empty, required int count, required List<Widget> children}) {
    if (count == 0) {
      return EmptyState(title: empty, message: 'New requests will appear here.');
    }
    return ListView(
      padding: NexLayout.pagePadding(context, top: 8),
      children: [
        for (final child in children) ...[child, const SizedBox(height: 10)],
      ],
    );
  }

  _Status _spareStatus(SpareRequestStatus status) {
    return switch (status) {
      SpareRequestStatus.pending => const _Status('Pending', AppColors.warning, AppColors.warningSoft),
      SpareRequestStatus.approved => const _Status('Approved', AppColors.info, AppColors.infoSoft),
      SpareRequestStatus.fulfilled => const _Status('Fulfilled', AppColors.success, AppColors.successSoft),
      SpareRequestStatus.rejected => const _Status('Rejected', AppColors.danger, AppColors.dangerSoft),
      SpareRequestStatus.cancelled => const _Status('Cancelled', AppColors.muted, AppColors.bg),
    };
  }

  _Status _complaintStatus(ComplaintRequestStatus status) {
    return switch (status) {
      ComplaintRequestStatus.pending => const _Status('Pending', AppColors.warning, AppColors.warningSoft),
      ComplaintRequestStatus.approved => const _Status('Approved', AppColors.success, AppColors.successSoft),
      ComplaintRequestStatus.rejected => const _Status('Rejected', AppColors.danger, AppColors.dangerSoft),
    };
  }

  _Status _purchaseStatus(PurchaseStatus status) {
    return switch (status) {
      PurchaseStatus.submitted => const _Status('Submitted', AppColors.muted, AppColors.bg),
      PurchaseStatus.inReview => const _Status('Purchase pending', AppColors.warning, AppColors.warningSoft),
      PurchaseStatus.purchased => const _Status('Purchased', AppColors.info, AppColors.infoSoft),
      PurchaseStatus.fulfilled => const _Status('Fulfilled', AppColors.success, AppColors.successSoft),
    };
  }

  void _openDevice(String deviceId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DeviceWorkView(deviceId: deviceId)),
    );
  }

  Future<void> _reviewSpare(SpareRequest item) async {
    if (item.status != SpareRequestStatus.pending) return;
    if (!item.canApproveFromStock) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => BuySparePage(requests: [item])),
      );
      if (mounted) await _model.load();
      return;
    }
    final approve = await showConfirm(
      context,
      title: 'Approve spare',
      message: 'Approve ${item.productName}? Stock will be fulfilled and added to the device.',
      confirm: 'Approve',
    );
    if (!mounted) return;
    if (approve) {
      await _model.act(() => _model.repo.approveSpare(item.id, ''));
      return;
    }
    final reason = await showReasonSheet(context, title: 'Reject spare', hint: 'Why is this rejected?', confirm: 'Reject');
    if (reason == null) return;
    await _model.act(() => _model.repo.rejectSpare(item.id, reason));
  }

  Future<void> _reviewComplaint(ComplaintRequest item) async {
    if (item.status != ComplaintRequestStatus.pending) return;
    final approve = await showConfirm(context, title: 'Approve additional fault', message: item.title, confirm: 'Approve');
    if (!mounted) return;
    if (approve) {
      await _model.act(() => _model.repo.approveComplaint(item.id, 'Approved'));
      return;
    }
    final reason = await showReasonSheet(context, title: 'Reject complaint', hint: 'Reviewer remarks', confirm: 'Reject');
    if (reason == null) return;
    await _model.act(() => _model.repo.rejectComplaint(item.id, reason));
  }

  Future<void> _reviewPurchase(PurchaseRequest item) async {
    if (item.status != PurchaseStatus.inReview && item.status != PurchaseStatus.purchased) return;
    final ok = await showConfirm(
      context,
      title: 'Record purchase',
      message: 'Post the purchase and fulfil ${item.productName} onto the device?',
      confirm: 'Post and fulfil',
    );
    if (!ok) return;
    await _model.act(() => _model.repo.recordPurchase(item.id));
  }
}

class _Status {
  const _Status(this.label, this.color, this.background);
  final String label;
  final Color color;
  final Color background;
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.note,
    required this.action,
    required this.onOpen,
    required this.onAction,
  });

  final String code;
  final String title;
  final String subtitle;
  final _Status status;
  final String? note;
  final String? action;
  final VoidCallback onOpen;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final remark = (note ?? '').trim();
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(code, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: status.background, borderRadius: BorderRadius.circular(999)),
                    child: Text(status.label, style: TextStyle(color: status.color, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: AppColors.muted, height: 1.3)),
              if (remark.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: status.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(remark, style: TextStyle(color: status.color, height: 1.35, fontWeight: FontWeight.w500)),
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: onAction,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    child: Text(action!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
