import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/layout/responsive.dart';
import '../core/model/entities.dart';
import '../core/model/permissions.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'kit.dart';

class RequestComplaintPage extends StatefulWidget {
  const RequestComplaintPage(
      {super.key, this.deviceId = '', this.title = '', this.complaint = ''});

  final String deviceId;
  final String title;
  final String complaint;

  @override
  State<RequestComplaintPage> createState() => _RequestComplaintPageState();
}

class _RequestComplaintPageState extends State<RequestComplaintPage> {
  final _fault = TextEditingController();
  final _findings = TextEditingController();

  @override
  void dispose() {
    _fault.dispose();
    _findings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final requester = context.read<SessionViewModel>().user?.name ?? '';
    final deviceTitle = widget.title.isEmpty ? 'Device' : widget.title;
    final existingComplaint = widget.complaint.isEmpty
        ? 'No existing complaint'
        : widget.complaint;
    const fieldFill = Color(0xFFF8F4EF);
    const fieldBorder = Color(0xFFE7E0D8);
    final fieldShape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: fieldBorder),
    );
    return NexScaffold(
      background: const Color(0xFFF6F1EB),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      titleWidget: const Text(
        'Request complaint',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: AppColors.ink,
        ),
      ),
      footer: NexButton('Submit for review', onPressed: () async {
        if (widget.deviceId.isEmpty || _fault.text.trim().isEmpty) {
          nexToast(context, 'Add the fault for this device.');
          return;
        }
        try {
          await context.read<ErpRepository>().requestComplaint(
              widget.deviceId, _fault.text.trim(), _findings.text.trim());
          if (!context.mounted) return;
          nexToast(context, 'Complaint submitted for review.');
          nexOpen(context, const RequestsPage(complaints: true));
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1917),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x331C1917),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.laptop_mac,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            deviceTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            requester.isEmpty ? 'Technician' : requester,
                            style: const TextStyle(
                              color: Color(0xFFD6D3D1),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2624),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Existing complaint',
                        style: TextStyle(
                          color: Color(0xFFA8A29E),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        existingComplaint,
                        style: const TextStyle(
                          color: Color(0xFF86EFAC),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x141C1917),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Additional fault *'),
                TextField(
                  controller: _fault,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, color: AppColors.muted),
                    hintText: 'Fault',
                    suffixIcon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.muted,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: fieldFill,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: fieldShape,
                    enabledBorder: fieldShape,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const NexLabel('Technician findings *'),
                TextField(
                  controller: _findings,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'What you found',
                    isDense: true,
                    filled: true,
                    fillColor: fieldFill,
                    contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    border: fieldShape,
                    enabledBorder: fieldShape,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE7E0D8)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.soft,
                  child: Text(
                    requester.trim().isEmpty
                        ? '?'
                        : requester.trim()[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Requested by',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        requester.isEmpty
                            ? 'Signed-in technician'
                            : requester,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Container(
          //   width: double.infinity,
          //   padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          //   decoration: BoxDecoration(
          //     color: const Color(0xFFFFF4DE),
          //     borderRadius: BorderRadius.circular(18),
          //   ),
          //   child: const Row(
          //     crossAxisAlignment: CrossAxisAlignment.start,
          //     children: [
          //       Icon(
          //         Icons.info_outline,
          //         size: 18,
          //         color: Color(0xFFB45309),
          //       ),
          //       SizedBox(width: 8),
          //       Expanded(
          //         child: Text(
          //           'A reviewer must approve the new fault before it joins the repair checklist.',
          //           style: TextStyle(
          //             color: Color(0xFFB45309),
          //             height: 1.35,
          //             fontWeight: FontWeight.w600,
          //           ),
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
        ],
      ),
   );
  }//
}

class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key, this.complaints = false});
  final bool complaints;

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  late int _tab = widget.complaints ? 1 : 0;
  var _branchId = '';
  var _branches = <Branch>[];
  var _spareStatus = 'PENDING';
  var _complaintStatus = 'PENDING';
  var _loading = true;
  var _busy = false;
  String? _error;
  List<SpareRequest> _spares = [];
  List<ComplaintRequest> _complaints = [];
  var _pendingSpareCount = 0;
  var _pendingComplaintCount = 0;
  final _selected = <String>{};

  bool _wideFor(double width) => width >= NexLayout.wideWidth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String? get _branchFilter => _branchId.isEmpty ? null : _branchId;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final pendingSpares = await repo.spareRequests(
        status: 'PENDING',
        branchId: _branchFilter,
      );
      final pendingComplaints = await repo.complaintRequests(
        status: 'PENDING',
        branchId: _branchFilter,
      );
      final spares = await repo.spareRequests(
        status: _spareStatus,
        branchId: _branchFilter,
      );
      final complaints = await repo.complaintRequests(
        status: _complaintStatus,
        branchId: _branchFilter,
      );
      if (!mounted) return;
      setState(() {
        _branches = branches;
        if (_branchId.isNotEmpty &&
            !_branches.any((branch) => branch.id == _branchId)) {
          _branchId = '';
        }
        _spares = spares;
        _complaints = complaints;
        _pendingSpareCount = pendingSpares.length;
        _pendingComplaintCount = pendingComplaints.length;
        _selected.removeWhere((id) => !_spares.any((row) => row.id == id));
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

  String _spareStatusLabel(SpareRequestStatus status) {
    switch (status) {
      case SpareRequestStatus.pending:
        return 'Pending';
      case SpareRequestStatus.approved:
        return 'Approved';
      case SpareRequestStatus.fulfilled:
        return 'Fulfilled';
      case SpareRequestStatus.rejected:
        return 'Rejected';
      case SpareRequestStatus.cancelled:
        return 'Cancelled';
    }
  }

  NexTone _spareTone(SpareRequestStatus status) {
    switch (status) {
      case SpareRequestStatus.pending:
        return NexTone.amber;
      case SpareRequestStatus.approved:
      case SpareRequestStatus.fulfilled:
        return NexTone.green;
      case SpareRequestStatus.rejected:
        return NexTone.red;
      case SpareRequestStatus.cancelled:
        return NexTone.blue;
    }
  }

  String _complaintStatusLabel(ComplaintRequestStatus status) {
    switch (status) {
      case ComplaintRequestStatus.pending:
        return 'Pending';
      case ComplaintRequestStatus.approved:
        return 'Approved';
      case ComplaintRequestStatus.rejected:
        return 'Rejected';
    }
  }

  String _branchName() {
    if (_branchId.isEmpty) return 'All branches';
    for (final branch in _branches) {
      if (branch.id == _branchId) return branch.name;
    }
    return 'All branches';
  }

  void _pickBranch({required VoidCallback after}) {
    nexPick(
      context,
      title: 'Branch',
      options: [
        'All branches',
        for (final branch in _branches) branch.name,
      ],
      onPick: (value) {
        var next = '';
        if (value != 'All branches') {
          for (final branch in _branches) {
            if (branch.name == value) next = branch.id;
          }
        }
        setState(() {
          _branchId = next;
          _selected.clear();
        });
        after();
      },
    );
  }

  List<SpareRequest> get _visibleSpares => [
        for (final request in _spares)
          if (_selected.isEmpty || _selected.contains(request.id)) request,
      ];

  List<SpareRequest> get _approvable => [
        for (final request in _visibleSpares)
          if (request.status == SpareRequestStatus.pending &&
              request.canApproveFromStock)
            request,
      ];

  List<SpareRequest> get _buyable => [
        for (final request in _visibleSpares)
          if (request.status == SpareRequestStatus.pending &&
              !request.canApproveFromStock)
            request,
      ];

  Future<String?> _askReason(String title) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLength: 300,
          decoration: const InputDecoration(hintText: 'Reason for rejection'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  Future<void> _run(Future<void> Function() action, String ok) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      nexToast(context, ok);
      _selected.clear();
      await _load();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approveSpares(List<SpareRequest> rows) async {
    final ids = [for (final row in rows) row.id];
    if (ids.isEmpty) {
      nexToast(
          context, 'None of the selected spare requests have enough stock.');
      return;
    }
    await _run(
      () => context.read<ErpRepository>().approveSpares(ids),
      ids.length == 1
          ? 'Spare request approved and added to the device.'
          : '${ids.length} spare requests approved from stock.',
    );
  }

  Future<void> _rejectSpare(SpareRequest request) async {
    final reason = await _askReason('Reject spare request');
    if (reason == null || !mounted) return;
    await _run(
      () => context.read<ErpRepository>().rejectSpare(request.id, reason),
      'Spare request rejected.',
    );
  }

  Future<void> _buySpares(List<SpareRequest> rows) async {
    if (rows.isEmpty) return;
    if (rows.any((row) => row.canApproveFromStock)) {
      nexToast(
          context, 'Some selected spare requests already have enough stock.');
      return;
    }
    if (rows
            .map((row) => row.branchId)
            .where((id) => id.isNotEmpty)
            .toSet()
            .length >
        1) {
      nexToast(
          context, 'Choose one branch before buying spare requests in bulk.');
      return;
    }
    if (rows.any((row) => row.productId.isEmpty)) {
      nexToast(
        context,
        'Every spare request must be linked to a product before it can be purchased.',
      );
      return;
    }
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => BuySparePage(requests: rows)),
    );
    if (mounted) await _load();
  }

  Future<void> _approveComplaint(ComplaintRequest request) async {
    await _run(
      () => context.read<ErpRepository>().approveComplaint(request.id, ''),
      'Complaint approved.',
    );
  }

  Future<void> _rejectComplaint(ComplaintRequest request) async {
    final reason = await _askReason('Reject complaint request');
    if (reason == null || !mounted) return;
    await _run(
      () => context.read<ErpRepository>().rejectComplaint(request.id, reason),
      'Complaint rejected.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_wideFor(constraints.maxWidth)) return _buildWeb(context);
        return _buildMobile(context);
      },
    );
  }

  Widget _buildMobile(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    final canReject = user?.can(Perm.spareReview) == true ||
        user?.can(Perm.manageAll) == true;
    final canApprove = user?.can(Perm.spareManage) == true ||
        user?.can(Perm.manageAll) == true;
    final canBuy = user?.can(Perm.purchaseInvoiceCreate) == true ||
        user?.can(Perm.manageAll) == true;
    final canReviewComplaint = user?.can(Perm.complaintReview) == true ||
        user?.can(Perm.manageAll) == true;
    final pendingSpares = _spareStatus == 'PENDING';
    final spare = <Widget>[
      for (final request in _spares)
        _SpareTile(
          '${request.productName} × ${request.qty}',
          _spareStatusLabel(request.status),
          _spareTone(request.status),
          [
            if (request.serviceNo.isNotEmpty) request.serviceNo,
            if (request.deviceLabel.isNotEmpty) request.deviceLabel,
          ].join(' · '),
          'Qty ${request.qty <= 0 ? 1 : request.qty} · In stock ${request.availableStock}',
          '${request.requestedByName} · ${timeAgo(request.createdAt)}',
          extra: request.rejectionReason,
          onTap: () =>
              nexOpenFull(context, ReviewSparePage(requestId: request.id)),
          actions: pendingSpares && request.status == SpareRequestStatus.pending
              ? _mobileSpareActions(
                  request,
                  canReject: canReject,
                  canApprove: canApprove,
                  canBuy: canBuy,
                )
              : null,
        ),
    ];
    final complaints = <Widget>[
      for (final request in _complaints)
        _ComplaintTile(
          Icons.build_outlined,
          request.title,
          _complaintStatusLabel(request.status),
          request.status == ComplaintRequestStatus.rejected
              ? NexTone.red
              : request.status == ComplaintRequestStatus.approved
                  ? NexTone.green
                  : NexTone.amber,
          [
            if (request.serviceNo.isNotEmpty) request.serviceNo,
            if (request.deviceLabel.isNotEmpty) request.deviceLabel,
          ].join(' · '),
          '${request.requestedByName} · ${timeAgo(request.createdAt)}',
          note: request.reviewerRemark ??
              (request.detail.isEmpty ? null : request.detail),
          review: canReviewComplaint &&
              request.status == ComplaintRequestStatus.pending,
          requestId: request.id,
        ),
    ];
    final items = _tab == 0 ? spare : complaints;
    return NexScaffold(
      title: 'Requests',
      onRefresh: _load,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReqDrop(
            _branchName(),
            icon: Icons.apartment_outlined,
            onTap: () => _pickBranch(after: _load),
          ),
          const SizedBox(height: 4),
          _RequestTabs(
            tabs: [
              'Spare requests${_pendingSpareCount > 0 ? ' ($_pendingSpareCount)' : ''}',
              'Complaints${_pendingComplaintCount > 0 ? ' ($_pendingComplaintCount)' : ''}',
            ],
            index: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _tab == 0
                ? _StatusChips(
                    value: _spareStatus,
                    options: const [
                      ('PENDING', 'Pending'),
                      ('FULFILLED', 'Fulfilled'),
                      ('REJECTED', 'Rejected'),
                      ('CANCELLED', 'Cancelled'),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _spareStatus = value;
                        _selected.clear();
                      });
                      _load();
                    },
                  )
                : _StatusChips(
                    value: _complaintStatus,
                    options: const [
                      ('PENDING', 'Pending'),
                      ('APPROVED', 'Approved'),
                      ('REJECTED', 'Rejected'),
                    ],
                    onChanged: (value) {
                      setState(() => _complaintStatus = value);
                      _load();
                    },
                  ),
          ),
          if (_tab == 0 &&
              pendingSpares &&
              (_approvable.isNotEmpty || _buyable.isNotEmpty)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canApprove && _approvable.isNotEmpty)
                  FilledButton(
                    onPressed: _busy ? null : () => _approveSpares(_approvable),
                    style: _webButtonStyle(),
                    child: Text('Approve All (${_approvable.length})'),
                  ),
                if (canBuy && _buyable.isNotEmpty)
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _buySpares(_buyable),
                    style: _webButtonStyle(),
                    icon: const Icon(Icons.shopping_cart_outlined, size: 16),
                    label: Text('Buy All (${_buyable.length})'),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 28),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Text(
                'No requests for this status.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            ...items,
        ],
      ),
    );
  }

  Widget? _mobileSpareActions(
    SpareRequest request, {
    required bool canReject,
    required bool canApprove,
    required bool canBuy,
  }) {
    final enough = request.canApproveFromStock;
    if (enough) {
      if (!canReject && !canApprove) return null;
      return Row(
        children: [
          if (canReject)
            TextButton(
              onPressed: _busy ? null : () => _rejectSpare(request),
              child: const Text('Reject'),
            ),
          if (canApprove)
            FilledButton(
              onPressed: _busy ? null : () => _approveSpares([request]),
              style: _webButtonStyle(compact: true),
              child: const Text('Approve'),
            ),
        ],
      );
    }
    if (!canBuy) {
      return const _StockBadge('Awaiting purchase', NexTone.amber);
    }
    return FilledButton(
      onPressed: _busy ? null : () => _buySpares([request]),
      style: _webButtonStyle(compact: true),
      child: const Text('Buy'),
    );
  }

  Widget _buildWeb(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    final canReject = user?.can(Perm.spareReview) == true ||
        user?.can(Perm.manageAll) == true;
    final canApprove = user?.can(Perm.spareManage) == true ||
        user?.can(Perm.manageAll) == true;
    final canBuy = user?.can(Perm.purchaseInvoiceCreate) == true ||
        user?.can(Perm.manageAll) == true;
    final canReviewComplaint = user?.can(Perm.complaintReview) == true ||
        user?.can(Perm.manageAll) == true;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      body: SafeArea(
        child: NexResponsiveBody(
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                NexLayout.gutter(context) + 12,
                22,
                NexLayout.gutter(context) + 12,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (Navigator.of(context).canPop())
                        IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon:
                              const Icon(Icons.chevron_left_rounded, size: 28),
                        ),
                      const Text(
                        'SERVICE',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Requests',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Review and process spare and additional complaint requests.',
                    style: TextStyle(color: AppColors.muted, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 18,
                    runSpacing: 8,
                    children: [
                      _WebTab(
                        label: 'Spare Requests',
                        count: _pendingSpareCount,
                        selected: _tab == 0,
                        onTap: () => setState(() {
                          _tab = 0;
                          _selected.clear();
                        }),
                      ),
                      _WebTab(
                        label: 'Complaint Requests',
                        count: _pendingComplaintCount,
                        selected: _tab == 1,
                        onTap: () => setState(() {
                          _tab = 1;
                          _selected.clear();
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE6E8EE)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
                child: _tab == 0
                    ? _webSpares(
                        canReject: canReject,
                        canApprove: canApprove,
                        canBuy: canBuy,
                      )
                    : _webComplaints(canReview: canReviewComplaint),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _webSpares({
    required bool canReject,
    required bool canApprove,
    required bool canBuy,
  }) {
    final pending = _spareStatus == 'PENDING';
    final approveRows = _approvable;
    final buyRows = _buyable;
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            return Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _StatusChips(
                    value: _spareStatus,
                    options: const [
                      ('PENDING', 'Pending'),
                      ('FULFILLED', 'Fulfilled'),
                      ('REJECTED', 'Rejected'),
                      ('CANCELLED', 'Cancelled'),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _spareStatus = value;
                        _selected.clear();
                      });
                      _load();
                    },
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: _BranchSelect(
                    label: _branchName(),
                    onTap: () => _pickBranch(after: _load),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _load,
                  style: _webButtonStyle(outlined: true),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Refresh'),
                ),
                if (pending && canApprove && approveRows.isNotEmpty)
                  FilledButton(
                    onPressed: _busy ? null : () => _approveSpares(approveRows),
                    style: _webButtonStyle(),
                    child: Text(
                      '${_selected.isEmpty ? 'Approve All' : 'Approve Selected'} (${approveRows.length})',
                    ),
                  ),
                if (pending && canBuy && buyRows.isNotEmpty)
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _buySpares(buyRows),
                    style: _webButtonStyle(),
                    icon: const Icon(Icons.shopping_cart_outlined, size: 16),
                    label: Text(
                      '${_selected.isEmpty ? 'Buy All' : 'Buy Selected'} (${buyRows.length})',
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : _SpareTable(
                      rows: _spares,
                      pending: pending,
                      selected: _selected,
                      canReject: canReject,
                      canApprove: canApprove,
                      canBuy: canBuy,
                      busy: _busy,
                      onToggle: (id, on) => setState(() {
                        if (on) {
                          _selected.add(id);
                        } else {
                          _selected.remove(id);
                        }
                      }),
                      onToggleAll: (on) => setState(() {
                        _selected
                          ..clear()
                          ..addAll(on
                              ? [for (final row in _spares) row.id]
                              : const []);
                      }),
                      onReject: _rejectSpare,
                      onApprove: (row) => _approveSpares([row]),
                      onBuy: (row) => _buySpares([row]),
                    ),
        ),
      ],
    );
  }

  Widget _webComplaints({required bool canReview}) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            return Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _StatusChips(
                    value: _complaintStatus,
                    options: const [
                      ('PENDING', 'Pending'),
                      ('APPROVED', 'Approved'),
                      ('REJECTED', 'Rejected'),
                    ],
                    onChanged: (value) {
                      setState(() => _complaintStatus = value);
                      _load();
                    },
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: _BranchSelect(
                    label: _branchName(),
                    onTap: () => _pickBranch(after: _load),
                  ),
                ),
                OutlinedButton(
                  onPressed: _loading ? null : _load,
                  style: _webButtonStyle(outlined: true),
                  child: const Text('Refresh'),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : _ComplaintTable(
                      rows: _complaints,
                      pending: _complaintStatus == 'PENDING',
                      canReview: canReview,
                      busy: _busy,
                      onApprove: _approveComplaint,
                      onReject: _rejectComplaint,
                    ),
        ),
      ],
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge(this.label, this.tone);
  final String label;
  final NexTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

ButtonStyle _webButtonStyle({bool outlined = false, bool compact = false}) {
  return (outlined ? OutlinedButton.styleFrom : FilledButton.styleFrom)(
    minimumSize: Size(0, compact ? 32 : 36),
    padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
    textStyle: TextStyle(
      fontSize: compact ? 12 : 13,
      fontWeight: FontWeight.w700,
    ),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.compact,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 8 : 10),
    ),
  );
}

class _WebTab extends StatelessWidget {
  const _WebTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color:
                        selected ? AppColors.primary : const Color(0xFF6B7280),
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 3,
              width: 92,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChips extends StatelessWidget {
  const _StatusChips({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF0F4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Material(
                color: value == option.$1 ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () => onChanged(option.$1),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Text(
                      option.$2,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: value == option.$1
                            ? AppColors.ink
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BranchSelect extends StatelessWidget {
  const _BranchSelect({required this.label, required this.onTap});
  final String label;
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
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: NexLayout.pillMaxWidth(context) + 80,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpareTable extends StatelessWidget {
  const _SpareTable({
    required this.rows,
    required this.pending,
    required this.selected,
    required this.canReject,
    required this.canApprove,
    required this.canBuy,
    required this.busy,
    required this.onToggle,
    required this.onToggleAll,
    required this.onReject,
    required this.onApprove,
    required this.onBuy,
  });

  final List<SpareRequest> rows;
  final bool pending;
  final Set<String> selected;
  final bool canReject;
  final bool canApprove;
  final bool canBuy;
  final bool busy;
  final void Function(String id, bool on) onToggle;
  final ValueChanged<bool> onToggleAll;
  final ValueChanged<SpareRequest> onReject;
  final ValueChanged<SpareRequest> onApprove;
  final ValueChanged<SpareRequest> onBuy;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Center(
        child: Text(
          'No requests for this status.',
          style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
        ),
      );
    }
    final allOn =
        rows.isNotEmpty && rows.every((row) => selected.contains(row.id));
    final table = DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6E8EE)),
      ),
      child: Column(
        children: [
          _SpareHeader(
            pending: pending,
            allOn: allOn,
            onToggleAll: onToggleAll,
          ),
          const Divider(height: 1, color: Color(0xFFE6E8EE)),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: 1, color: Color(0xFFF0F1F4)),
              itemBuilder: (context, index) {
                final row = rows[index];
                return _SpareRow(
                  request: row,
                  pending: pending,
                  selected: selected.contains(row.id),
                  canReject: canReject,
                  canApprove: canApprove,
                  canBuy: canBuy,
                  busy: busy,
                  onToggle: onToggle,
                  onReject: onReject,
                  onApprove: onApprove,
                  onBuy: onBuy,
                );
              },
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        const minWidth = 860.0;
        if (constraints.maxWidth >= minWidth) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: minWidth,
            height: constraints.maxHeight.isFinite ? constraints.maxHeight : null,
            child: table,
          ),
        );
      },
    );
  }
}

class _SpareHeader extends StatelessWidget {
  const _SpareHeader({
    required this.pending,
    required this.allOn,
    required this.onToggleAll,
  });

  final bool pending;
  final bool allOn;
  final ValueChanged<bool> onToggleAll;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: Color(0xFF6B7280),
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          if (pending)
            SizedBox(
              width: 36,
              child: Checkbox(
                value: allOn,
                onChanged: (value) => onToggleAll(value == true),
              ),
            ),
          const Expanded(flex: 3, child: Text('Device', style: style)),
          const Expanded(flex: 2, child: Text('Service code', style: style)),
          const Expanded(flex: 3, child: Text('Spare needed', style: style)),
          const SizedBox(
              width: 56,
              child: Text('Qty', style: style, textAlign: TextAlign.center)),
          const SizedBox(
              width: 80,
              child:
                  Text('In stock', style: style, textAlign: TextAlign.center)),
          const Expanded(flex: 3, child: Text('Requested', style: style)),
          const SizedBox(width: 108, child: Text('Status', style: style)),
          const SizedBox(width: 168),
        ],
      ),
    );
  }
}

class _SpareRow extends StatelessWidget {
  const _SpareRow({
    required this.request,
    required this.pending,
    required this.selected,
    required this.canReject,
    required this.canApprove,
    required this.canBuy,
    required this.busy,
    required this.onToggle,
    required this.onReject,
    required this.onApprove,
    required this.onBuy,
  });

  final SpareRequest request;
  final bool pending;
  final bool selected;
  final bool canReject;
  final bool canApprove;
  final bool canBuy;
  final bool busy;
  final void Function(String id, bool on) onToggle;
  final ValueChanged<SpareRequest> onReject;
  final ValueChanged<SpareRequest> onApprove;
  final ValueChanged<SpareRequest> onBuy;

  @override
  Widget build(BuildContext context) {
    final enough = request.canApproveFromStock;
    final stockTone = enough
        ? NexTone.green
        : request.availableStock > 0
            ? NexTone.amber
            : NexTone.red;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          if (pending)
            SizedBox(
              width: 36,
              child: Checkbox(
                value: selected,
                onChanged: (value) => onToggle(request.id, value == true),
              ),
            ),
          Expanded(
            flex: 3,
            child: Text(
              request.deviceLabel.isEmpty ? '—' : request.deviceLabel,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              request.serviceNo.isEmpty ? '—' : request.serviceNo,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              request.productName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '${request.qty <= 0 ? 1 : request.qty}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 80,
            child: Center(
                child: _StockBadge('${request.availableStock}', stockTone)),
          ),
          Expanded(
            flex: 3,
            child: Text(
              formatDateTime(request.createdAt),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          SizedBox(
            width: 108,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _StockBadge(
                spareStatusApi(request.status),
                request.status == SpareRequestStatus.pending
                    ? NexTone.amber
                    : request.status == SpareRequestStatus.rejected
                        ? NexTone.red
                        : request.status == SpareRequestStatus.cancelled
                            ? NexTone.gray
                            : NexTone.green,
              ),
            ),
          ),
          SizedBox(
            width: 168,
            child: pending
                ? Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      if (enough) ...[
                        if (canReject)
                          TextButton(
                            onPressed: busy ? null : () => onReject(request),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 32),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Reject'),
                          ),
                        if (canApprove)
                          FilledButton(
                            onPressed: busy ? null : () => onApprove(request),
                            style: _webButtonStyle(compact: true),
                            child: const Text('Approve'),
                          ),
                      ] else if (canBuy)
                        FilledButton(
                          onPressed: busy ? null : () => onBuy(request),
                          style: _webButtonStyle(compact: true),
                          child: const Text('Buy'),
                        )
                      else
                        const _StockBadge('Awaiting purchase', NexTone.amber),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

String spareStatusApi(SpareRequestStatus status) {
  switch (status) {
    case SpareRequestStatus.pending:
      return 'PENDING';
    case SpareRequestStatus.approved:
      return 'APPROVED';
    case SpareRequestStatus.fulfilled:
      return 'FULFILLED';
    case SpareRequestStatus.rejected:
      return 'REJECTED';
    case SpareRequestStatus.cancelled:
      return 'CANCELLED';
  }
}

class _ComplaintTable extends StatelessWidget {
  const _ComplaintTable({
    required this.rows,
    required this.pending,
    required this.canReview,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final List<ComplaintRequest> rows;
  final bool pending;
  final bool canReview;
  final bool busy;
  final ValueChanged<ComplaintRequest> onApprove;
  final ValueChanged<ComplaintRequest> onReject;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Center(
        child: Text(
          pending ? 'No pending complaint requests' : 'No requests found',
          style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
        ),
      );
    }
    final table = DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6E8EE)),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                    flex: 3,
                    child: Text('Service / Device',
                        style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 12,
                            fontWeight: FontWeight.w700))),
                Expanded(
                    flex: 2,
                    child: Text('Complaint',
                        style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 12,
                            fontWeight: FontWeight.w700))),
                Expanded(
                    flex: 2,
                    child: Text('Requested by',
                        style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 12,
                            fontWeight: FontWeight.w700))),
                Expanded(
                    flex: 2,
                    child: Text('Requested',
                        style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 12,
                            fontWeight: FontWeight.w700))),
                SizedBox(
                    width: 108,
                    child: Text('Status',
                        style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 12,
                            fontWeight: FontWeight.w700))),
                Expanded(
                    flex: 2,
                    child: Text('Note / decision',
                        style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 12,
                            fontWeight: FontWeight.w700))),
                SizedBox(width: 176),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE6E8EE)),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: 1, color: Color(0xFFF0F1F4)),
              itemBuilder: (context, index) {
                final row = rows[index];
                final note = (row.reviewerRemark ?? '').isNotEmpty
                    ? row.reviewerRemark!
                    : (row.detail.isEmpty ? '—' : row.detail);
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                if (row.entryNo.isNotEmpty) row.entryNo,
                                if (row.serviceNo.isNotEmpty) row.serviceNo,
                              ].join(' · '),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              [
                                row.deviceLabel.isEmpty
                                    ? 'Device'
                                    : row.deviceLabel,
                                if (row.customerName.isNotEmpty)
                                  row.customerName,
                              ].join(' · '),
                              style: const TextStyle(
                                  color: AppColors.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                          flex: 2,
                          child: Text(row.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600))),
                      Expanded(flex: 2, child: Text(row.requestedByName)),
                      Expanded(
                          flex: 2,
                          child: Text(formatDateTime(row.createdAt),
                              style: const TextStyle(fontSize: 13))),
                      SizedBox(
                        width: 108,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _StockBadge(
                            row.status.name.toUpperCase(),
                            row.status == ComplaintRequestStatus.rejected
                                ? NexTone.red
                                : row.status == ComplaintRequestStatus.approved
                                    ? NexTone.green
                                    : NexTone.amber,
                          ),
                        ),
                      ),
                      Expanded(
                          flex: 2,
                          child:
                              Text(note, style: const TextStyle(fontSize: 13))),
                      SizedBox(
                        width: 176,
                        child: pending && canReview
                            ? Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  FilledButton(
                                    onPressed:
                                        busy ? null : () => onApprove(row),
                                    style: _webButtonStyle(compact: true),
                                    child: const Text('Approve'),
                                  ),
                                  OutlinedButton(
                                    onPressed:
                                        busy ? null : () => onReject(row),
                                    style: _webButtonStyle(
                                        outlined: true, compact: true),
                                    child: const Text('Reject'),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        const minWidth = 860.0;
        if (constraints.maxWidth >= minWidth) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: minWidth,
            height: constraints.maxHeight.isFinite ? constraints.maxHeight : null,
            child: table,
          ),
        );
      },
    );
  }
}

class _SpareTile extends StatelessWidget {
  const _SpareTile(
    this.title,
    this.status,
    this.tone,
    this.line,
    this.stock,
    this.meta, {
    this.extra,
    this.onTap,
    this.actions,
  });
  final String title;
  final String status;
  final NexTone tone;
  final String line;
  final String stock;
  final String meta;
  final String? extra;
  final VoidCallback? onTap;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                    backgroundColor: AppColors.soft,
                    child: Icon(Icons.inventory_2_outlined,
                        color: AppColors.primary)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            NexPill(status, tone: tone)
                          ]),
                      Text(line,
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 12)),
                      if (stock.isNotEmpty)
                        Text(stock,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12)),
                      if (meta.isNotEmpty)
                        Text(meta,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12)),
                      if (extra != null) NexPill(extra!, tone: NexTone.red),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            if (actions != null) ...[
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: actions),
            ],
          ],
        ),
      ),
    );
  }
}

class _ComplaintTile extends StatelessWidget {
  const _ComplaintTile(
      this.icon, this.title, this.status, this.tone, this.line, this.meta,
      {this.note, this.review = false, this.requestId = ''});
  final IconData icon;
  final String title;
  final String status;
  final NexTone tone;
  final String line;
  final String meta;
  final String? note;
  final bool review;
  final String requestId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: () =>
            nexOpenFull(context, ReviewComplaintPage(requestId: requestId)),
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 20, color: const Color(0xFF3A4150)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                              child: Text(title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800))),
                          const SizedBox(width: 6),
                          _StatusPill(status, tone),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(line,
                          style: const TextStyle(
                              color: Color(0xFF4B5160),
                              fontSize: 12,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.person_outline,
                              size: 13, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Expanded(
                              child: Text(meta,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: AppColors.muted, fontSize: 12))),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right,
                    size: 20, color: Color(0xFFC5CAD3)),
              ],
            ),
            if (note != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 50),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.chat_bubble_outline,
                        size: 14, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(note!,
                            style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                                height: 1.3))),
                  ],
                ),
              ),
            ],
            if (review) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 50),
                child: FilledButton(
                  onPressed: () => nexOpenFull(
                      context, ReviewComplaintPage(requestId: requestId)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Review'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RequestTabs extends StatelessWidget {
  const _RequestTabs(
      {required this.tabs, required this.index, required this.onChanged});
  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tabs.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(i),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: Text(
                      tabs[i],
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: i == index
                              ? AppColors.primary
                              : const Color(0xFF9AA1AE)),
                    ),
                  ),
                  Container(
                    height: 3,
                    width: 72,
                    decoration: BoxDecoration(
                      color:
                          i == index ? AppColors.primary : Colors.transparent,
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

class _ReqDrop extends StatelessWidget {
  const _ReqDrop(this.value,
      {this.icon, this.compact = false, required this.onTap});
  final String value;
  final IconData? icon;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: const Color(0xFF3A4150)),
          const SizedBox(width: 8),
        ],
        if (compact)
          Text(value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
        else
          Expanded(
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600))),
        const SizedBox(width: 6),
        const Icon(Icons.keyboard_arrow_down_rounded,
            size: 20, color: Color(0xFF6B7280)),
      ],
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 40,
            width: compact ? null : double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE3E5EB)),
            ),
            child: row,
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label, this.tone);
  final String label;
  final NexTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
          color: colors.bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label,
          style: TextStyle(
              color: colors.fg, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class ReviewComplaintPage extends StatefulWidget {
  const ReviewComplaintPage({super.key, this.requestId = ''});

  final String requestId;

  @override
  State<ReviewComplaintPage> createState() => _ReviewComplaintPageState();
}

class _ReviewComplaintPageState extends State<ReviewComplaintPage> {
  ComplaintRequest? _request;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.requestId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final rows = await context.read<ErpRepository>().complaintRequests();
      if (!mounted) return;
      ComplaintRequest? match;
      for (final row in rows) {
        if (row.id == widget.requestId) match = row;
      }
      setState(() {
        _request = match;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    return NexScaffold(
      title: 'Review complaint',
      onRefresh: _load,
      footer: Row(
        children: [
          Expanded(
              child: NexButton('Reject', outline: true, onPressed: () async {
            if (widget.requestId.isEmpty) {
              nexToast(context, 'This request is no longer available.');
              return;
            }
            try {
              await context
                  .read<ErpRepository>()
                  .rejectComplaint(widget.requestId, '');
              if (!context.mounted) return;
              nexToast(context, 'Complaint rejected.');
              Navigator.pop(context);
            } catch (error) {
              if (!context.mounted) return;
              nexToast(context, '$error');
            }
          })),
          const SizedBox(width: 8),
          Expanded(
              child: NexButton('Approve', onPressed: () async {
            if (widget.requestId.isEmpty) {
              nexToast(context, 'This request is no longer available.');
              return;
            }
            try {
              await context
                  .read<ErpRepository>()
                  .approveComplaint(widget.requestId, '');
              if (!context.mounted) return;
              nexToast(context, 'Added to the repair checklist.');
              Navigator.pop(context);
            } catch (error) {
              if (!context.mounted) return;
              nexToast(context, '$error');
            }
          })),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : request == null
              ? const Text('This complaint could not be found.',
                  style: TextStyle(
                      color: AppColors.muted, fontWeight: FontWeight.w600))
              : Column(
                  children: [
                    NexCard(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.confirmation_number_outlined,
                                  size: 20, color: Color(0xFF3A4150)),
                              const SizedBox(width: 8),
                              Text(request.title,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(width: 8),
                              NexPill(request.status.name, tone: NexTone.amber),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(height: 1, color: Color(0xFFE6E8EE)),
                          ),
                          _ReviewLine(Icons.laptop_mac_outlined,
                              '${request.serviceNo} · ${request.deviceLabel}'),
                          const SizedBox(height: 8),
                          _ReviewLine(Icons.person_outline,
                              '${request.requestedByName} · ${formatDate(request.createdAt)}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ReviewBlock(
                        Icons.build_outlined,
                        'Additional fault',
                        request.detail.isEmpty
                            ? 'No detail recorded.'
                            : request.detail),
                    const SizedBox(height: 10),
                    _ReviewBlock(
                        Icons.chat_bubble_outline,
                        'Reviewer remarks',
                        request.reviewerRemark?.isNotEmpty == true
                            ? request.reviewerRemark!
                            : 'No remarks yet.'),
                    const SizedBox(height: 10),
                    NexCard(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Decision history',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 12),
                          if (request.history.isEmpty)
                            Text('Submitted ${formatDate(request.createdAt)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700))
                          else
                            for (final item in request.history)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                    '${item.actor} · ${item.action} · ${formatDate(item.at)}'),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _ReviewLine extends StatelessWidget {
  const _ReviewLine(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF3A4150)),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500))),
      ],
    );
  }
}

class _ReviewBlock extends StatelessWidget {
  const _ReviewBlock(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return NexCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF3A4150)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(body,
                    style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryDot extends StatelessWidget {
  const _HistoryDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary, width: 2),
      ),
    );
  }
}

class SparePartsPage extends StatefulWidget {
  const SparePartsPage({super.key, this.deviceId = '', this.title = ''});

  final String deviceId;
  final String title;

  @override
  State<SparePartsPage> createState() => _SparePartsPageState();
}

class _SparePartsPageState extends State<SparePartsPage> {
  final _search = TextEditingController();
  var _loading = true;
  String? _error;
  var _catalog = <CatalogProduct>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final branchId = context.read<SessionViewModel>().branchId ?? '';
      final products = await context.read<ErpRepository>().searchProducts(
            _search.text,
            branchId,
            ProductKind.spare,
          );
      if (!mounted) return;
      setState(() {
        _catalog = products;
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
    final branchId = context.watch<SessionViewModel>().branchId ?? '';
    final query = _search.text.trim().toLowerCase();
    final visible = [
      for (final item in _catalog)
        if (query.isEmpty || item.name.toLowerCase().contains(query)) item,
    ];
    return NexScaffold(
      title: 'Spare parts',
      onRefresh: _load,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title.isEmpty ? 'Device' : widget.title,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _load(),
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: 'Search parts'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(
                child: Text('Matching parts',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            Text('${visible.length} result${visible.length == 1 ? '' : 's'}',
                style: const TextStyle(color: AppColors.muted)),
          ]),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Text(_error!,
                style: const TextStyle(
                    color: AppColors.primary, fontWeight: FontWeight.w600))
          else if (visible.isEmpty)
                        const Text('No spare parts found for this branch.', style: TextStyle(color: AppColors.muted))
          else
            for (final item in visible) ...[
              NexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.battery_full, size: 42),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              Text(money(item.price),
                                  style: const TextStyle(
                                      color: AppColors.muted, fontSize: 12)),
                            ],
                          ),
                        ),
                        NexPill(
                          item.stockAt(branchId) > 0
                              ? 'In stock'
                              : 'Out of stock',
                          tone: item.stockAt(branchId) > 0
                              ? NexTone.green
                              : NexTone.amber,
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(children: [
                      const Expanded(child: Text('Branch stock')),
                      Text('${item.stockAt(branchId)} units')
                    ]),
                    const SizedBox(height: 8),
                    NexButton(
                      'Request part +',
                      onPressed: () => nexOpenFull(
                          context,
                          RequestPartPage(
                              deviceId: widget.deviceId, title: widget.title)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class RequestPartPage extends StatefulWidget {
  const RequestPartPage({super.key, this.deviceId = '', this.title = ''});

  final String deviceId;
  final String title;

  @override
  State<RequestPartPage> createState() => _RequestPartPageState();
}

class _RequestPartPageState extends State<RequestPartPage> {
  final _reason = TextEditingController();
  final _notes = TextEditingController();
  var _qty = 1;
  var _product = 'Search branch product…';
  var _batch = 'Select batch';
  final _lines = <String>[];

  var _catalog = <CatalogProduct>[];
  CatalogProduct? _selected;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final branchId = context.read<SessionViewModel>().branchId ?? '';
      final products = await context
          .read<ErpRepository>()
          .searchProducts('', branchId, ProductKind.spare);
      if (!mounted) return;
      setState(() => _catalog = products);
    } catch (_) {}
  }

  List<String> get _products => [for (final item in _catalog) item.name];

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      onRefresh: _loadProducts,
      titleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Request part',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, height: 1.1)),
          const SizedBox(height: 2),
          Text(widget.title.isEmpty ? 'Device' : widget.title,
              style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ],
      ),
      footer: NexButton('Submit request', onPressed: () async {
        final product = _selected;
        if (widget.deviceId.isEmpty || product == null) {
          nexToast(context, 'Choose a product for this device.');
          return;
        }
        try {
          await context.read<ErpRepository>().requestSpare(
              widget.deviceId, product.id, _qty, _reason.text.trim());
          if (!context.mounted) return;
          nexToast(context, 'Spare request submitted.');
          Navigator.pop(context);
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Product',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
              'Select a branch product and quantity to request for this repair.',
              style: TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 8),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => nexPick(
                context,
                title: 'Search branch product',
                options: _products,
                onPick: (value) => setState(() {
                  _product = value;
                  _selected = _catalog.cast<CatalogProduct?>().firstWhere(
                      (item) => item?.name == value,
                      orElse: () => null);
                  _batch = 'Branch stock';
                }),
              ),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE3E5EB))),
                child: Row(
                  children: [
                    Expanded(
                        child: Text(_product,
                            maxLines: 2,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700))),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () {
                if (_selected == null) {
                  nexToast(context, 'No open batches for this product.');
                  return;
                }
                nexPick(
                  context,
                  title: 'Select batch',
                  options: const ['OPEN · branch stock · Main Warehouse'],
                  onPick: (value) => setState(() => _batch = value),
                );
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE3E5EB))),
                child: Row(
                  children: [
                    const Expanded(
                        child: Text('Batch',
                            style: TextStyle(fontWeight: FontWeight.w800))),
                    Text(_batch,
                        style: const TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600)),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_lines.isEmpty)
            const Text('Select spares above to add request lines.',
                style: TextStyle(color: AppColors.muted))
          else
            for (final line in _lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: NexCard(
                  child: Text(line,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
          const SizedBox(height: 8),
          NexButton(
            'Add line',
            outline: true,
            onPressed: () {
              if (_product.startsWith('Search')) {
                nexToast(context, 'Select a branch product.');
                return;
              }
              setState(() => _lines.add('$_product × $_qty'));
            },
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _BatteryArt(),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_selected?.name ?? 'Select a product',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text(_selected == null ? 'Catalogue' : _selected!.sku,
                              style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
                          SizedBox(height: 8),
                          _StockPill('Out of stock'),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(
                      height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                Row(
                  children: [
                    Icon(Icons.location_on, size: 18, color: AppColors.primary),
                    SizedBox(width: 8),
                    Expanded(
                        child: Text('Branch stock',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800))),
                    Text('0 available',
                        style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 14,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Row(
              children: [
                const Expanded(
                    child: Text('Quantity',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800))),
                _QtyBtn(Icons.remove,
                    onTap: () => setState(() => _qty = (_qty - 1).clamp(1, 9))),
                const SizedBox(width: 6),
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE3E5EB)),
                  ),
                  child: Text('$_qty',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 6),
                _QtyBtn(Icons.add,
                    pink: true,
                    onTap: () => setState(() => _qty = (_qty + 1).clamp(1, 9))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Reason for request',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE3E5EB)),
            ),
            child: TextField(
              controller: _reason,
              maxLines: 3,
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
          ),
          const SizedBox(height: 16),
          const Text('Notes (optional)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Container(
            height: 44,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE3E5EB)),
            ),
            child: TextField(
              controller: _notes,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink),
              cursorColor: AppColors.primary,
              decoration: const InputDecoration(
                isCollapsed: true,
                isDense: true,
                filled: false,
                hintText: 'Add a note for the store team',
                hintStyle: TextStyle(
                    color: Color(0xFF9AA1AE),
                    fontSize: 14,
                    fontWeight: FontWeight.w500),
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
        ],
      ),
    );
  }
}

class _BatteryArt extends StatelessWidget {
  const _BatteryArt();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 68,
      padding: const EdgeInsets.fromLTRB(8, 10, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B1B),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF3A3A3A)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DELL',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6)),
          SizedBox(height: 6),
          _BatteryLine(width: 62),
          SizedBox(height: 3),
          _BatteryLine(width: 46),
          Spacer(),
          Text('42 Wh',
              style: TextStyle(
                  color: Color(0xFFB5B5B5),
                  fontSize: 8,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _BatteryLine extends StatelessWidget {
  const _BatteryLine({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
        width: width,
        height: 3,
        decoration: BoxDecoration(
            color: const Color(0xFF4A4A4A),
            borderRadius: BorderRadius.circular(2)));
  }
}

class _StockPill extends StatelessWidget {
  const _StockPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                  color: Color(0xFFF5A524), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Color(0xFFB45309),
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _RouteChoice extends StatelessWidget {
  const _RouteChoice(this.label, this.selected, this.onTap);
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
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.primary : AppColors.muted),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class ReviewSparePage extends StatefulWidget {
  const ReviewSparePage({super.key, this.requestId = ''});

  final String requestId;

  @override
  State<ReviewSparePage> createState() => _ReviewSparePageState();
}

class _ReviewSparePageState extends State<ReviewSparePage> {
  var _purchase = true;
  SpareRequest? _request;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.requestId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final rows = await context.read<ErpRepository>().spareRequests();
      if (!mounted) return;
      SpareRequest? match;
      for (final row in rows) {
        if (row.id == widget.requestId) match = row;
      }
      setState(() {
        _request = match;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _askRejectReason() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject spare request'),
        content: TextField(
          controller: controller,
          maxLength: 300,
          decoration: const InputDecoration(hintText: 'Reason'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    final request = _request;
    final pending = request?.status == SpareRequestStatus.pending;
    final canReject = user?.can(Perm.spareReview) == true ||
        user?.can(Perm.manageAll) == true;
    final canApprove = user?.can(Perm.spareManage) == true ||
        user?.can(Perm.manageAll) == true;
    final canBuy = user?.can(Perm.purchaseInvoiceCreate) == true ||
        user?.can(Perm.manageAll) == true;
    return NexScaffold(
      title: 'Review spare',
      onRefresh: _load,
      footer: !pending || request == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (request.canApproveFromStock)
                  Row(
                    children: [
                      if (canReject)
                        Expanded(
                          child: NexButton(
                            'Reject',
                            outline: true,
                            onPressed: () async {
                              final reason = await _askRejectReason();
                              if (reason == null || !context.mounted) return;
                              try {
                                await context
                                    .read<ErpRepository>()
                                    .rejectSpare(request.id, reason);
                                if (!context.mounted) return;
                                nexToast(context, 'Spare request rejected.');
                                Navigator.pop(context);
                              } catch (error) {
                                if (!context.mounted) return;
                                nexToast(context, '$error');
                              }
                            },
                          ),
                        ),
                      if (canReject && canApprove) const SizedBox(width: 8),
                      if (canApprove)
                        Expanded(
                          child: NexButton(
                            'Approve',
                            onPressed: () async {
                              try {
                                await context
                                    .read<ErpRepository>()
                                    .approveSpare(request.id, '');
                                if (!context.mounted) return;
                                nexToast(
                                  context,
                                  'Spare request approved and added to the device.',
                                );
                                Navigator.pop(context);
                              } catch (error) {
                                if (!context.mounted) return;
                                nexToast(context, '$error');
                              }
                            },
                          ),
                        ),
                    ],
                  )
                else if (canBuy)
                  NexButton(
                    'Buy',
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      await Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute<void>(
                          builder: (_) => BuySparePage(requests: [request]),
                        ),
                      );
                      if (!mounted) return;
                      await _load();
                      if (!mounted) return;
                      if (_request?.status != SpareRequestStatus.pending) {
                        navigator.pop();
                      }
                    },
                  )
                else
                  const NexInfo(
                    'Purchasing will buy this. You can fulfil it from stock once it arrives.',
                    tone: NexTone.amber,
                  ),
              ],
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _request == null
              ? const Text('This spare request could not be found.',
                  style: TextStyle(
                      color: AppColors.muted, fontWeight: FontWeight.w600))
              : Column(
                  children: [
                    NexCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Text(_request!.productName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 18)),
                            const SizedBox(width: 8),
                            NexPill(_request!.status.name, tone: NexTone.blue)
                          ]),
                          Text(
                              'Request from ${_request!.requestedByName} · ${formatDate(_request!.createdAt)}',
                              style: const TextStyle(color: AppColors.muted)),
                          const Divider(),
                          Text(
                              '${_request!.serviceNo} · ${_request!.deviceLabel}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    NexCard(
                      child: Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(_request!.productName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800))),
                          Text('Requested ${_request!.qty}',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    NexCard(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Text('Reason',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          Text(_request!.note.isEmpty
                              ? 'No reason recorded.'
                              : _request!.note)
                        ])),
                    const SizedBox(height: 8),
                    NexCard(
                      child: Column(
                        children: [
                          const Align(
                              alignment: Alignment.centerLeft,
                              child: Text('Supply route',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800))),
                          _RouteChoice('From stock', !_purchase,
                              () => setState(() => _purchase = false)),
                          _RouteChoice('Via purchase', _purchase,
                              () => setState(() => _purchase = true)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const NexCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Reviewer remarks',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          SizedBox(height: 6),
                          TextField(
                              decoration: InputDecoration(
                                  hintText: 'Order one compatible unit.')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const NexCard(
                        child: Row(children: [
                      Icon(Icons.schedule, color: AppColors.primary),
                      SizedBox(width: 8),
                      Expanded(
                          child: Text('Decision history',
                              style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800))),
                      Icon(Icons.chevron_right)
                    ])),
                  ],
                ),
    );
  }
}

class FulfilStockPage extends StatefulWidget {
  const FulfilStockPage({super.key});

  @override
  State<FulfilStockPage> createState() => _FulfilStockPageState();
}

class _FulfilStockPageState extends State<FulfilStockPage> {
  var _qty = 1;
  var _add = true;
  var _resume = true;
  var _store = 'Main store · 3 available';

  int get _available {
    final count = _store.split('·').last.trim().split(' ').first;
    return int.tryParse(count) ?? 3;
  }

  String get _storeName => _store.split('·').first.trim();

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Fulfil from stock',
      footer: NexButton('Fulfil request', onPressed: () {
        nexToast(context, 'SR-205 fulfilled from $_storeName.');
        Navigator.pop(context);
      }),
      body: Column(
        children: [
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Spare request',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                SizedBox(height: 10),
                Row(
                  children: [
                    _StockTile(Icons.smartphone_outlined),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Device',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Display × 1',
                              style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    NexPill('Approved', tone: NexTone.green),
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
                const Text('Main Branch',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    _StockTile(Icons.warehouse_outlined),
                    SizedBox(width: 8),
                    Text('Warehouse',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 10),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    onTap: () => nexPick(
                      context,
                      title: 'Store',
                      options: const [
                        'Main store · 3 available',
                        'City store · 1 available'
                      ],
                      onPick: (value) => setState(() {
                        _store = value;
                        _qty = _qty.clamp(1, _available);
                      }),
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
                          Expanded(
                            child: Text(_store,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w600)),
                          ),
                          const Icon(Icons.keyboard_arrow_down_rounded,
                              size: 20, color: AppColors.muted),
                        ],
                      ),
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
                const Text('Quantity to issue',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _QtyBtn(Icons.remove,
                        onTap: () => setState(
                            () => _qty = (_qty - 1).clamp(1, _available))),
                    const SizedBox(width: 8),
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE3E5EB)),
                      ),
                      child: Text('$_qty',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    _QtyBtn(Icons.add,
                        pink: true,
                        onTap: () => setState(
                            () => _qty = (_qty + 1).clamp(1, _available))),
                    Container(
                      width: 1,
                      height: 28,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: const Color(0xFFE7E9EF),
                    ),
                    const Text('Requested 1',
                        style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 14,
                            fontWeight: FontWeight.w500)),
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
                const Text('After issue',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined,
                        size: 20, color: Color(0xFF3A4150)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_available - _qty} remaining in $_storeName',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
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
              children: [
                _StockCheck(
                    'Add to device', _add, () => setState(() => _add = !_add)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Divider(
                      height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                _StockCheck('Resume repair', _resume,
                    () => setState(() => _resume = !_resume)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexCard(
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: Color(0xFF9AA1AE)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'This issue is linked to SR-205.',
                    style: TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockTile extends StatelessWidget {
  const _StockTile(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: const Color(0xFFF4F2F4),
          borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, size: 18, color: const Color(0xFF3A4150)),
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
    final color = pink ? AppColors.primary : const Color(0xFF3A4150);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: pink ? AppColors.primary : const Color(0xFFE3E5EB)),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }
}

class _StockCheck extends StatelessWidget {
  const _StockCheck(this.label, this.on, this.onTap);
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: on ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                    color: on ? AppColors.primary : const Color(0xFFD0D5DD),
                    width: 1.4),
              ),
              child: on
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700))),
          ],
        ),
      ),
    );
  }
}

class PurchaseRequestPage extends StatelessWidget {
  const PurchaseRequestPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Purchase request',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NexButton('Fulfil via purchase',
              onPressed: () =>
                  nexOpenFull(context, const FulfilPurchasePage())),
          const SizedBox(height: 6),
          const Text(
            'Links the purchase to SR-204.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
      body: Column(
        children: [
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    NexLogo(size: 18),
                    Spacer(),
                    NexPill('Approved', tone: NexTone.blue),
                  ],
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.laptop_mac_outlined,
                        size: 22, color: Color(0xFF3A4150)),
                    SizedBox(width: 10),
                    SizedBox(
                        height: 34,
                        child: VerticalDivider(
                            width: 1, thickness: 1, color: Color(0xFFE7E9EF))),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Device',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('SR-204',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(
                      height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.battery_charging_full,
                        size: 22, color: Color(0xFF3A4150)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Requested product',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.muted),
                              children: [
                                TextSpan(text: 'Main Branch · '),
                                TextSpan(
                                    text: 'No stock',
                                    style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexCard(
            child: _PurchaseTimeline(),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
                color: const Color(0xFFE7F8EE),
                borderRadius: BorderRadius.circular(14)),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: Color(0xFF16A34A)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Device is waiting for this spare.',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            onTap: () => nexOpenFull(context, const ReviewSparePage()),
            child: const Row(
              children: [
                Icon(Icons.link, size: 20, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                    child: Text('View spare request',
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

class _PurchaseTimeline extends StatelessWidget {
  const _PurchaseTimeline();

  @override
  Widget build(BuildContext context) {
    const steps = [
      ('Requested by Arun K.', 0),
      ('Approved', 0),
      ('Awaiting purchase', 1),
      ('Received & added to device', 2),
    ];
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          _TimeStep(
            steps[i].$1,
            steps[i].$2,
            last: i == steps.length - 1,
            line: i == steps.length - 1
                ? null
                : (steps[i].$2 == 0
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFE3E5EB)),
          ),
      ],
    );
  }
}

class _TimeStep extends StatelessWidget {
  const _TimeStep(this.label, this.state, {required this.last, this.line});
  final String label;
  final int state;
  final bool last;
  final Color? line;

  @override
  Widget build(BuildContext context) {
    final textColor = state == 1
        ? AppColors.primary
        : state == 2
            ? const Color(0xFF9AA1AE)
            : AppColors.ink;
    return SizedBox(
      height: last ? 24 : 42,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                _TimeMark(state),
                if (line != null)
                  Expanded(child: Container(width: 2, color: line)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight:
                          state == 1 ? FontWeight.w800 : FontWeight.w600,
                      color: textColor)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeMark extends StatelessWidget {
  const _TimeMark(this.state);
  final int state;

  @override
  Widget build(BuildContext context) {
    if (state == 0) {
      return const Icon(Icons.check_circle, size: 22, color: Color(0xFF16A34A));
    }
    if (state == 1) {
      return Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        child: Container(
          width: 12,
          height: 12,
          decoration: const BoxDecoration(
              color: AppColors.primary, shape: BoxShape.circle),
        ),
      );
    }
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD0D5DD), width: 1.6),
        ),
      ),
    );
  }
}

class FulfilPurchasePage extends StatefulWidget {
  const FulfilPurchasePage({super.key});

  @override
  State<FulfilPurchasePage> createState() => _FulfilPurchasePageState();
}

class _FulfilPurchasePageState extends State<FulfilPurchasePage> {
  final _invoice = TextEditingController(text: 'INV-082');
  final _qty = TextEditingController(text: '1');
  final _cost = TextEditingController(text: '₹1,500.00');
  var _supplier = 'Central Spares';
  var _store = 'Main store';

  @override
  void dispose() {
    _invoice.dispose();
    _qty.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Fulfil via purchase',
      footer: NexButton('Review linked purchase', onPressed: () {
        nexToast(context, 'Purchase ${_invoice.text} linked to SR-204.');
        Navigator.pop(context);
      }),
      body: Column(
        children: [
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexPill('Purchasing', tone: NexTone.pink),
                SizedBox(height: 12),
                Row(
                  children: [
                    _StockTile(Icons.battery_charging_full),
                    SizedBox(width: 10),
                    SizedBox(
                        height: 36,
                        child: VerticalDivider(
                            width: 1, thickness: 1, color: Color(0xFFE7E9EF))),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Spare request',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Requested product',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                          SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined,
                                  size: 14, color: AppColors.muted),
                              SizedBox(width: 4),
                              Text('Main Branch',
                                  style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ],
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
                const Text('Supplier',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _BuyField(
                  value: _supplier,
                  icon: Icons.search,
                  chevron: true,
                  onTap: () => nexPick(
                    context,
                    title: 'Supplier',
                    options: const ['Central Spares', 'Metro Parts'],
                    onPick: (value) => setState(() => _supplier = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Invoice number',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      _BuyField(controller: _invoice),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Date',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      SizedBox(height: 8),
                      _BuyField(
                          value: '15 Dec 2026',
                          icon: Icons.calendar_today_outlined),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Quantity',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      _BuyField(controller: _qty),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: NexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Unit cost',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      _BuyField(controller: _cost),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Receive at',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _BuyField(
                  value: _store,
                  icon: Icons.storefront_outlined,
                  chevron: true,
                  onTap: () => nexPick(
                    context,
                    title: 'Receive at',
                    options: const ['Main store', 'City store'],
                    onPick: (value) => setState(() => _store = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
                color: const Color(0xFFE8F3FF),
                borderRadius: BorderRadius.circular(14)),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: Color(0xFF3B82F6)),
                SizedBox(width: 10),
                SizedBox(
                    height: 32,
                    child: VerticalDivider(
                        width: 1, thickness: 1, color: Color(0xFFD5E4F5))),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'On receipt, add the battery to this device and clear the spare hold.',
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuyField extends StatelessWidget {
  const _BuyField(
      {this.controller,
      this.value,
      this.icon,
      this.onTap,
      this.chevron = false});
  final TextEditingController? controller;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final field = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: const Color(0xFF6B7280)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: controller == null
                ? Text(value ?? '',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600))
                : TextField(
                    controller: controller,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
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
          ),
          if (chevron)
            const Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: AppColors.muted),
        ],
      ),
    );
    if (onTap == null) return field;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
          onTap: onTap, borderRadius: BorderRadius.circular(10), child: field),
    );
  }
}

class ReturnUnusedPage extends StatefulWidget {
  const ReturnUnusedPage({super.key});

  @override
  State<ReturnUnusedPage> createState() => _ReturnUnusedPageState();
}

class _ReturnUnusedPageState extends State<ReturnUnusedPage> {
  var _qty = 1;
  var _reason = 'Part not needed';

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Return unused spare',
      footer: NexButton('Confirm return', onPressed: () {
        nexToast(context, '$_qty unit back to Main store.');
        Navigator.pop(context);
      }),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Device',
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.primary)),
          const SizedBox(height: 8),
          const NexCard(
            child: Row(
              children: [
                CircleAvatar(
                    backgroundColor: AppColors.soft,
                    child: Icon(Icons.battery_charging_full,
                        color: AppColors.primary)),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Requested product',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      NexPill('SR-204 · Fulfilled', tone: NexTone.green),
                      Text('Issued 1 · Used 0',
                          style:
                              TextStyle(color: AppColors.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: Row(
              children: [
                const Expanded(
                    child: Text('Quantity to return',
                        style: TextStyle(fontWeight: FontWeight.w800))),
                IconButton(
                    onPressed: () =>
                        setState(() => _qty = (_qty - 1).clamp(1, 5)),
                    icon: const Icon(Icons.remove)),
                Text('$_qty',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(
                    onPressed: () => setState(() => _qty++),
                    icon: const Icon(Icons.add, color: AppColors.primary)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Return to',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                NexSelect(
                    value: 'Branch store', icon: Icons.storefront_outlined)
              ])),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Reason *'),
                NexSelect(
                    value: _reason,
                    onTap: () => nexPick(context,
                        title: 'Reason',
                        options: const [
                          'Part not needed',
                          'Wrong part',
                          'Damaged'
                        ],
                        onPick: (v) => setState(() => _reason = v))),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Notes', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                TextField(decoration: InputDecoration(hintText: 'Notes'))
              ])),
          const SizedBox(height: 8),
          NexInfo('$_qty unit back to stock',
              tone: NexTone.blue, icon: Icons.arrow_forward),
        ],
      ),
    );
  }
}

class BuySparePage extends StatefulWidget {
  const BuySparePage({super.key, required this.requests});

  final List<SpareRequest> requests;

  @override
  State<BuySparePage> createState() => _BuySparePageState();
}

class _BuySparePageState extends State<BuySparePage> {
  final _billNumber = TextEditingController();
  var _loading = true;
  var _saving = false;
  String? _error;
  var _suppliers = <({String id, String name})>[];
  var _warehouses = <({String id, String name, String branchId})>[];
  String _supplierId = '';
  String _warehouseId = '';

  SpareRequest get _first => widget.requests.first;

  @override
  void initState() {
    super.initState();
    _billNumber.text = 'SR-${DateTime.now().millisecondsSinceEpoch}';
    _load();
  }

  @override
  void dispose() {
    _billNumber.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final suppliers = await repo.suppliers();
      final warehouses = await repo.warehouses();
      if (!mounted) return;
      final branchId = _first.branchId;
      final branchWarehouses = [
        for (final warehouse in warehouses)
          if (branchId.isEmpty || warehouse.branchId == branchId) warehouse,
      ];
      setState(() {
        _suppliers = suppliers;
        _warehouses = branchWarehouses.isEmpty ? warehouses : branchWarehouses;
        _supplierId = _suppliers.isEmpty ? '' : _suppliers.first.id;
        _warehouseId = _warehouses.isEmpty ? '' : _warehouses.first.id;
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

  Future<void> _save() async {
    if (_supplierId.isEmpty || _warehouseId.isEmpty) {
      nexToast(context, 'Choose a supplier and warehouse.');
      return;
    }
    if (_billNumber.text.trim().isEmpty) {
      nexToast(context, 'Enter a bill number.');
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = context.read<ErpRepository>();
      final sessionBranch = context.read<SessionViewModel>().branchId ?? '';
      final lines = <Map<String, dynamic>>[];
      for (final request in widget.requests) {
        final facts = await repo.productPurchaseFacts(request.productId);
        lines.add({
          'productId': request.productId,
          'quantity': request.qty <= 0 ? 1 : request.qty,
          if (facts.unitId.isNotEmpty) 'unitId': facts.unitId,
          'purchasePriceExcl': facts.purchasePriceExcl > 0
              ? facts.purchasePriceExcl
              : request.purchasePrice,
          if (facts.purchasePriceIncl > 0)
            'purchasePriceIncl': facts.purchasePriceIncl,
          if (facts.taxGroupId.isNotEmpty) 'taxGroupId': facts.taxGroupId,
        });
      }
      final branchId =
          _first.branchId.isNotEmpty ? _first.branchId : sessionBranch;
      if (branchId.isEmpty) {
        throw Exception('Choose a branch before buying this spare.');
      }
      final purchaseId = await repo.createPurchase(
        branchId: branchId,
        warehouseId: _warehouseId,
        supplierId: _supplierId,
        billNumber: _billNumber.text.trim(),
        billDate: DateTime.now().toIso8601String().split('T').first,
        lines: lines,
      );
      if (purchaseId.isEmpty) {
        throw Exception('Purchase was not created.');
      }
      await repo.fulfilSparesAfterPurchase(
        spareRequestIds: [for (final request in widget.requests) request.id],
        purchaseVoucherId: purchaseId,
      );
      if (!mounted) return;
      nexToast(context, 'Spare purchased and added to the device.');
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
    String supplierName = 'Select supplier';
    for (final supplier in _suppliers) {
      if (supplier.id == _supplierId) supplierName = supplier.name;
    }
    String warehouseName = 'Select warehouse';
    for (final warehouse in _warehouses) {
      if (warehouse.id == _warehouseId) warehouseName = warehouse.name;
    }
    return NexScaffold(
      title: 'Buy spare',
      footer: NexButton(
        'Buy and fulfil',
        onPressed: _saving || _loading ? null : _save,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Text(_error!, style: const TextStyle(color: AppColors.primary))
              : Column(
                  children: [
                    NexCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final request in widget.requests)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '${request.productName} × ${request.qty <= 0 ? 1 : request.qty}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    NexCard(
                      child: Column(
                        children: [
                          NexSelect(
                            value: supplierName,
                            onTap: () => nexPick(
                              context,
                              title: 'Supplier',
                              options: [
                                for (final supplier in _suppliers) supplier.name
                              ],
                              onPick: (value) {
                                for (final supplier in _suppliers) {
                                  if (supplier.name == value) {
                                    setState(() => _supplierId = supplier.id);
                                  }
                                }
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          NexSelect(
                            value: warehouseName,
                            onTap: () => nexPick(
                              context,
                              title: 'Warehouse',
                              options: [
                                for (final warehouse in _warehouses)
                                  warehouse.name
                              ],
                              onPick: (value) {
                                for (final warehouse in _warehouses) {
                                  if (warehouse.name == value) {
                                    setState(() => _warehouseId = warehouse.id);
                                  }
                                }
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _billNumber,
                            decoration:
                                const InputDecoration(hintText: 'Bill number'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
