import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'kit.dart';

class RequestComplaintPage extends StatefulWidget {
  const RequestComplaintPage({super.key, this.deviceId = '', this.title = '', this.complaint = ''});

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
    return NexScaffold(
      title: 'Request complaint',
      footer: NexButton('Submit for review', onPressed: () async {
        if (widget.deviceId.isEmpty || _fault.text.trim().isEmpty) {
          nexToast(context, 'Add the fault for this device.');
          return;
        }
        try {
          await context.read<ErpRepository>().requestComplaint(widget.deviceId, _fault.text.trim(), _findings.text.trim());
          if (!context.mounted) return;
          nexToast(context, 'Complaint submitted for review.');
          nexOpen(context, const RequestsPage(complaints: true));
        } catch (error) {
          if (!context.mounted) return;
          nexToast(context, '$error');
        }
      }),
      body: Column(
        children: [
          NexCard(
            child: Row(
              children: [
                const CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.laptop_mac, color: AppColors.primary)),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title.isEmpty ? 'Device' : widget.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(requester.isEmpty ? 'Technician' : requester, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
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
                const Text('Existing complaint', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                NexPill(widget.complaint.isEmpty ? 'No existing complaint' : widget.complaint, tone: NexTone.green),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Additional fault *'),
                TextField(controller: _fault, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Fault', suffixIcon: Icon(Icons.keyboard_arrow_down_rounded))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Technician findings *'),
                TextField(controller: _findings, maxLines: 3, decoration: const InputDecoration(hintText: 'What you found')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.person_outline),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Requested by', style: TextStyle(fontWeight: FontWeight.w800)),
                    Text(requester.isEmpty ? 'Signed-in technician' : requester),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexInfo('A reviewer must approve the new fault before it joins the repair checklist.'),
        ],
      ),
    );
  }
}

class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key, this.complaints = false});
  final bool complaints;

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  late int _tab = widget.complaints ? 1 : 0;
  var _branch = '';
  var _branches = <String>[];
  var _status = 'All statuses';
  var _loading = true;
  String? _error;
  List<SpareRequest> _spares = [];
  List<ComplaintRequest> _complaints = [];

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
      final branches = await repo.branches();
      final spares = await repo.spareRequests();
      final complaints = await repo.complaintRequests();
      if (!mounted) return;
      setState(() {
        _branches = [for (final branch in branches) branch.name];
        if (_branch.isEmpty && _branches.isNotEmpty) _branch = _branches.first;
        _spares = spares;
        _complaints = complaints;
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

  bool _show(String status) => _status == 'All statuses' || _status == status;

  String _spareStatus(SpareRequestStatus status) {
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

  String _complaintStatus(ComplaintRequestStatus status) {
    switch (status) {
      case ComplaintRequestStatus.pending:
        return 'Pending';
      case ComplaintRequestStatus.approved:
        return 'Approved';
      case ComplaintRequestStatus.rejected:
        return 'Rejected';
    }
  }

  void _openStatusFilter() {
    nexPick(
      context,
      title: 'Status',
      options: const ['All statuses', 'Pending', 'Approved', 'Fulfilled', 'Rejected', 'Cancelled'],
      onPick: (value) => setState(() => _status = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spare = <Widget>[
      for (final request in _spares)
        if (_show(_spareStatus(request.status)))
          _SpareTile(
            '${request.productName} × ${request.qty}',
            _spareStatus(request.status),
            _spareTone(request.status),
            [
              if (request.serviceNo.isNotEmpty) request.serviceNo,
              if (request.deviceLabel.isNotEmpty) request.deviceLabel,
            ].join(' · '),
            '${request.requestedByName} · ${timeAgo(request.createdAt)}',
            extra: request.rejectionReason,
            onTap: () => nexOpenFull(context, ReviewSparePage(requestId: request.id)),
          ),
    ];
    final complaints = <Widget>[
      for (final request in _complaints)
        if (_show(_complaintStatus(request.status)))
          _ComplaintTile(
            Icons.build_outlined,
            request.title,
            _complaintStatus(request.status),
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
            note: request.reviewerRemark ?? (request.detail.isEmpty ? null : request.detail),
            review: request.status == ComplaintRequestStatus.pending,
            requestId: request.id,
          ),
    ];
    final items = _tab == 0 ? spare : complaints;
    return NexScaffold(
      title: 'Requests',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReqDrop(
            _branch.isEmpty ? 'All branches' : _branch,
            icon: Icons.apartment_outlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branches.isEmpty ? const ['No branches'] : _branches,
              onPick: (value) => setState(() => _branch = value),
            ),
          ),
          const SizedBox(height: 4),
          _RequestTabs(tabs: const ['Spare requests', 'Complaints'], index: _tab, onChanged: (v) => setState(() => _tab = v)),
          const SizedBox(height: 12),
          _ReqDrop(_status, compact: true, onTap: _openStatusFilter),
          const SizedBox(height: 10),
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
          else if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Text('No requests for this status.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
            )
          else
            ...items,
        ],
      ),
    );
  }
}

class _SpareTile extends StatelessWidget {
  const _SpareTile(this.title, this.status, this.tone, this.line, this.meta, {this.extra, this.onTap});
  final String title;
  final String status;
  final NexTone tone;
  final String line;
  final String meta;
  final String? extra;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: onTap,
        child: Row(
          children: [
            const CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.inventory_2_outlined, color: AppColors.primary)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), NexPill(status, tone: tone)]),
                  Text(line, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  if (meta.isNotEmpty) Text(meta, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  if (extra != null) NexPill(extra!, tone: NexTone.red),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _ComplaintTile extends StatelessWidget {
  const _ComplaintTile(this.icon, this.title, this.status, this.tone, this.line, this.meta, {this.note, this.review = false, this.requestId = ''});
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
        onTap: () => nexOpenFull(context, ReviewComplaintPage(requestId: requestId)),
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
                  decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 20, color: const Color(0xFF3A4150)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                          const SizedBox(width: 6),
                          _StatusPill(status, tone),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(line, style: const TextStyle(color: Color(0xFF4B5160), fontSize: 12, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.person_outline, size: 13, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Expanded(child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12))),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20, color: Color(0xFFC5CAD3)),
              ],
            ),
            if (note != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 50),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.chat_bubble_outline, size: 14, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(note!, style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.3))),
                  ],
                ),
              ),
            ],
            if (review) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 50),
                child: FilledButton(
                  onPressed: () => nexOpenFull(context, ReviewComplaintPage(requestId: requestId)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
  const _RequestTabs({required this.tabs, required this.index, required this.onChanged});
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
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: i == index ? AppColors.primary : const Color(0xFF9AA1AE)),
                    ),
                  ),
                  Container(
                    height: 3,
                    width: 72,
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

class _ReqDrop extends StatelessWidget {
  const _ReqDrop(this.value, {this.icon, this.compact = false, required this.onTap});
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
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
        else
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
        const SizedBox(width: 6),
        const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Color(0xFF6B7280)),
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
      decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: TextStyle(color: colors.fg, fontSize: 11, fontWeight: FontWeight.w700)),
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
      footer: Row(
        children: [
          Expanded(child: NexButton('Reject', outline: true, onPressed: () async {
            if (widget.requestId.isEmpty) {
              nexToast(context, 'This request is no longer available.');
              return;
            }
            try {
              await context.read<ErpRepository>().rejectComplaint(widget.requestId, '');
              if (!context.mounted) return;
              nexToast(context, 'Complaint rejected.');
              Navigator.pop(context);
            } catch (error) {
              if (!context.mounted) return;
              nexToast(context, '$error');
            }
          })),
          const SizedBox(width: 8),
          Expanded(child: NexButton('Approve', onPressed: () async {
            if (widget.requestId.isEmpty) {
              nexToast(context, 'This request is no longer available.');
              return;
            }
            try {
              await context.read<ErpRepository>().approveComplaint(widget.requestId, '');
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
          ? const Text('This complaint could not be found.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))
          : Column(
        children: [
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.confirmation_number_outlined, size: 20, color: Color(0xFF3A4150)),
                    const SizedBox(width: 8),
                    Text(request.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    NexPill(request.status.name, tone: NexTone.amber),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: Color(0xFFE6E8EE)),
                ),
                _ReviewLine(Icons.laptop_mac_outlined, '${request.serviceNo} · ${request.deviceLabel}'),
                const SizedBox(height: 8),
                _ReviewLine(Icons.person_outline, '${request.requestedByName} · ${formatDate(request.createdAt)}'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _ReviewBlock(Icons.build_outlined, 'Additional fault', request.detail.isEmpty ? 'No detail recorded.' : request.detail),
          const SizedBox(height: 10),
          _ReviewBlock(Icons.chat_bubble_outline, 'Reviewer remarks', request.reviewerRemark?.isNotEmpty == true ? request.reviewerRemark! : 'No remarks yet.'),
          const SizedBox(height: 10),
          NexCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Decision history', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (request.history.isEmpty)
                  Text('Submitted ${formatDate(request.createdAt)}', style: const TextStyle(fontWeight: FontWeight.w700))
                else
                  for (final item in request.history)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('${item.actor} · ${item.action} · ${formatDate(item.at)}'),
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
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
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
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(body, style: const TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w500)),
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

class SparePartsPage extends StatelessWidget {
  const SparePartsPage({super.key, this.deviceId = '', this.title = ''});

  final String deviceId;
  final String title;

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Spare parts',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.isEmpty ? 'Device' : title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Battery', suffixIcon: Icon(Icons.close))),
          const SizedBox(height: 8),
          NexCard(
            onTap: () {},
            child: const Row(children: [Icon(Icons.location_on_outlined), SizedBox(width: 8), Expanded(child: Text('Branch', style: TextStyle(fontWeight: FontWeight.w700))), Icon(Icons.chevron_right)]),
          ),
          const SizedBox(height: 12),
          const Row(children: [Expanded(child: Text('Matching parts', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))), Text('2 results', style: TextStyle(color: AppColors.muted))]),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.battery_full, size: 42),
                    SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Search the catalogue', style: TextStyle(fontWeight: FontWeight.w800)), Text('Stock comes from the branch catalogue', style: TextStyle(color: AppColors.muted, fontSize: 12))])),
                    NexPill('Out of stock', tone: NexTone.amber),
                  ],
                ),
                const Divider(),
                const Row(children: [Expanded(child: Text('Branch stock')), Text('0 units')]),
                const SizedBox(height: 8),
                NexButton('Request part +', onPressed: () => nexOpenFull(context, RequestPartPage(deviceId: deviceId, title: title))),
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
                    Icon(Icons.battery_full, size: 42),
                    SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Branch stock', style: TextStyle(fontWeight: FontWeight.w800)), Text('Open request part to choose a product', style: TextStyle(color: AppColors.muted, fontSize: 12))])),
                    NexPill('In stock', tone: NexTone.green),
                  ],
                ),
                const Divider(),
                const Row(children: [Expanded(child: Text('Branch stock')), Text('5 units')]),
                const Text('Main store          3', style: TextStyle(color: AppColors.muted)),
                const Text('Service desk        2', style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 8),
                NexButton('Add to job', outline: true, onPressed: () => nexOpenFull(context, RequestPartPage(deviceId: deviceId, title: title))),
              ],
            ),
          ),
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
      final products = await context.read<ErpRepository>().searchProducts('', branchId, ProductKind.spare);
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
      titleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Request part', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.1)),
          const SizedBox(height: 2),
          Text(widget.title.isEmpty ? 'Device' : widget.title, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
      footer: NexButton('Submit request', onPressed: () async {
        final product = _selected;
        if (widget.deviceId.isEmpty || product == null) {
          nexToast(context, 'Choose a product for this device.');
          return;
        }
        try {
          await context.read<ErpRepository>().requestSpare(widget.deviceId, product.id, _qty, _reason.text.trim());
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
          const Text('Product', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Select a branch product and quantity to request for this repair.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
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
                  _selected = _catalog.cast<CatalogProduct?>().firstWhere((item) => item?.name == value, orElse: () => null);
                  _batch = 'Branch stock';
                }),
              ),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3E5EB))),
                child: Row(
                  children: [
                    Expanded(child: Text(_product, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w700))),
                    const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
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
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3E5EB))),
                child: Row(
                  children: [
                    const Expanded(child: Text('Batch', style: TextStyle(fontWeight: FontWeight.w800))),
                    Text(_batch, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                    const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_lines.isEmpty)
            const Text('Select spares above to add request lines.', style: TextStyle(color: AppColors.muted))
          else
            for (final line in _lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: NexCard(
                  child: Text(line, style: const TextStyle(fontWeight: FontWeight.w700)),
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
                          Text(_selected?.name ?? 'Select a product', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text(_selected == null ? 'Catalogue' : _selected!.sku, style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
                          SizedBox(height: 8),
                          _StockPill('Out of stock'),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                Row(
                  children: [
                    Icon(Icons.location_on, size: 18, color: AppColors.primary),
                    SizedBox(width: 8),
                    Expanded(child: Text('Branch stock', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                    Text('0 available', style: TextStyle(color: AppColors.muted, fontSize: 14, fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Row(
              children: [
                const Expanded(child: Text('Quantity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                _QtyBtn(Icons.remove, onTap: () => setState(() => _qty = (_qty - 1).clamp(1, 9))),
                const SizedBox(width: 6),
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE3E5EB)),
                  ),
                  child: Text('$_qty', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 6),
                _QtyBtn(Icons.add, pink: true, onTap: () => setState(() => _qty = (_qty + 1).clamp(1, 9))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Reason for request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
              style: const TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.ink),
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
          const Text('Notes (optional)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.ink),
              cursorColor: AppColors.primary,
              decoration: const InputDecoration(
                isCollapsed: true,
                isDense: true,
                filled: false,
                hintText: 'Add a note for the store team',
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
          Text('DELL', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
          SizedBox(height: 6),
          _BatteryLine(width: 62),
          SizedBox(height: 3),
          _BatteryLine(width: 46),
          Spacer(),
          Text('42 Wh', style: TextStyle(color: Color(0xFFB5B5B5), fontSize: 8, fontWeight: FontWeight.w600)),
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
    return Container(width: width, height: 3, decoration: BoxDecoration(color: const Color(0xFF4A4A4A), borderRadius: BorderRadius.circular(2)));
  }
}

class _StockPill extends StatelessWidget {
  const _StockPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xFFFFF3D6), borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFF5A524), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Color(0xFFB45309), fontSize: 12, fontWeight: FontWeight.w700)),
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
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? AppColors.primary : AppColors.muted),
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

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Review spare',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: NexButton('Reject', outline: true, onPressed: () async {
                if (widget.requestId.isEmpty) {
                  nexToast(context, 'This request is no longer available.');
                  return;
                }
                try {
                  await context.read<ErpRepository>().rejectSpare(widget.requestId, '');
                  if (!context.mounted) return;
                  nexToast(context, 'Spare request rejected.');
                  Navigator.pop(context);
                } catch (error) {
                  if (!context.mounted) return;
                  nexToast(context, '$error');
                }
              })),
              const SizedBox(width: 8),
              Expanded(child: NexButton('Approve request', onPressed: () async {
                if (widget.requestId.isEmpty) {
                  nexToast(context, 'This request is no longer available.');
                  return;
                }
                try {
                  await context.read<ErpRepository>().approveSpare(widget.requestId, '');
                  if (!context.mounted) return;
                  nexToast(context, 'Spare request approved.');
                  Navigator.pop(context);
                } catch (error) {
                  if (!context.mounted) return;
                  nexToast(context, '$error');
                }
              })),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Approval is not fulfilment.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _request == null
          ? const Text('This spare request could not be found.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))
          : Column(
        children: [
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [Text(_request!.productName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)), const SizedBox(width: 8), NexPill(_request!.status.name, tone: NexTone.blue)]),
                Text('Request from ${_request!.requestedByName} · ${formatDate(_request!.createdAt)}', style: const TextStyle(color: AppColors.muted)),
                const Divider(),
                Text('${_request!.serviceNo} · ${_request!.deviceLabel}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.inventory_2_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text(_request!.productName, style: const TextStyle(fontWeight: FontWeight.w800))),
                Text('Requested ${_request!.qty}', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Reason', style: TextStyle(fontWeight: FontWeight.w800)), Text(_request!.note.isEmpty ? 'No reason recorded.' : _request!.note)])),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              children: [
                const Align(alignment: Alignment.centerLeft, child: Text('Supply route', style: TextStyle(fontWeight: FontWeight.w800))),
                _RouteChoice('From stock', !_purchase, () => setState(() => _purchase = false)),
                _RouteChoice('Via purchase', _purchase, () => setState(() => _purchase = true)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reviewer remarks', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                TextField(decoration: InputDecoration(hintText: 'Order one compatible unit.')),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(child: Row(children: [Icon(Icons.schedule, color: AppColors.primary), SizedBox(width: 8), Expanded(child: Text('Decision history', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800))), Icon(Icons.chevron_right)])),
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
                Text('Spare request', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                SizedBox(height: 10),
                Row(
                  children: [
                    _StockTile(Icons.smartphone_outlined),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Device', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Display × 1', style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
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
                const Text('Main Branch', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    _StockTile(Icons.warehouse_outlined),
                    SizedBox(width: 8),
                    Text('Warehouse', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
                      options: const ['Main store · 3 available', 'City store · 1 available'],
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
                            child: Text(_store, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          ),
                          const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.muted),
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
                const Text('Quantity to issue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _QtyBtn(Icons.remove, onTap: () => setState(() => _qty = (_qty - 1).clamp(1, _available))),
                    const SizedBox(width: 8),
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE3E5EB)),
                      ),
                      child: Text('$_qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    _QtyBtn(Icons.add, pink: true, onTap: () => setState(() => _qty = (_qty + 1).clamp(1, _available))),
                    Container(
                      width: 1,
                      height: 28,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: const Color(0xFFE7E9EF),
                    ),
                    const Text('Requested 1', style: TextStyle(color: AppColors.muted, fontSize: 14, fontWeight: FontWeight.w500)),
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
                const Text('After issue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined, size: 20, color: Color(0xFF3A4150)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_available - _qty} remaining in $_storeName',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
                _StockCheck('Add to device', _add, () => setState(() => _add = !_add)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                _StockCheck('Resume repair', _resume, () => setState(() => _resume = !_resume)),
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
                    style: TextStyle(color: Color(0xFF6B7280), fontSize: 13, fontWeight: FontWeight.w500),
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
      decoration: BoxDecoration(color: const Color(0xFFF4F2F4), borderRadius: BorderRadius.circular(10)),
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
            border: Border.all(color: pink ? AppColors.primary : const Color(0xFFE3E5EB)),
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
                border: Border.all(color: on ? AppColors.primary : const Color(0xFFD0D5DD), width: 1.4),
              ),
              child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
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
          NexButton('Fulfil via purchase', onPressed: () => nexOpenFull(context, const FulfilPurchasePage())),
          const SizedBox(height: 6),
          const Text(
            'Links the purchase to SR-204.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500),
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
                    Icon(Icons.laptop_mac_outlined, size: 22, color: Color(0xFF3A4150)),
                    SizedBox(width: 10),
                    SizedBox(height: 34, child: VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE7E9EF))),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Device', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('SR-204', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, thickness: 1, color: Color(0xFFE7E9EF)),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.battery_charging_full, size: 22, color: Color(0xFF3A4150)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Requested product', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.muted),
                              children: [
                                TextSpan(text: 'Main Branch · '),
                                TextSpan(text: 'No stock', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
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
            decoration: BoxDecoration(color: const Color(0xFFE7F8EE), borderRadius: BorderRadius.circular(14)),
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
                Expanded(child: Text('View spare request', style: TextStyle(color: AppColors.primary, fontSize: 15, fontWeight: FontWeight.w800))),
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
            line: i == steps.length - 1 ? null : (steps[i].$2 == 0 ? const Color(0xFF16A34A) : const Color(0xFFE3E5EB)),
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
    final textColor = state == 1 ? AppColors.primary : state == 2 ? const Color(0xFF9AA1AE) : AppColors.ink;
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
                if (line != null) Expanded(child: Container(width: 2, color: line)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(label, style: TextStyle(fontSize: 15, fontWeight: state == 1 ? FontWeight.w800 : FontWeight.w600, color: textColor)),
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
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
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
                    SizedBox(height: 36, child: VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE7E9EF))),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Spare request', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Requested product', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined, size: 14, color: AppColors.muted),
                              SizedBox(width: 4),
                              Text('Main Branch', style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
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
                const Text('Supplier', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
                      const Text('Invoice number', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
                      Text('Date', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      SizedBox(height: 8),
                      _BuyField(value: '15 Dec 2026', icon: Icons.calendar_today_outlined),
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
                      const Text('Quantity', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
                      const Text('Unit cost', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
                const Text('Receive at', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
            decoration: BoxDecoration(color: const Color(0xFFE8F3FF), borderRadius: BorderRadius.circular(14)),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: Color(0xFF3B82F6)),
                SizedBox(width: 10),
                SizedBox(height: 32, child: VerticalDivider(width: 1, thickness: 1, color: Color(0xFFD5E4F5))),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'On receipt, add the battery to this device and clear the spare hold.',
                    style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.ink),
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
  const _BuyField({this.controller, this.value, this.icon, this.onTap, this.chevron = false});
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
                ? Text(value ?? '', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
                : TextField(
                    controller: controller,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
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
          if (chevron) const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.muted),
        ],
      ),
    );
    if (onTap == null) return field;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: field),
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
          const Text('Device', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
          const SizedBox(height: 8),
          const NexCard(
            child: Row(
              children: [
                CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.battery_charging_full, color: AppColors.primary)),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Requested product', style: TextStyle(fontWeight: FontWeight.w800)),
                      NexPill('SR-204 · Fulfilled', tone: NexTone.green),
                      Text('Issued 1 · Used 0', style: TextStyle(color: AppColors.muted, fontSize: 12)),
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
                const Expanded(child: Text('Quantity to return', style: TextStyle(fontWeight: FontWeight.w800))),
                IconButton(onPressed: () => setState(() => _qty = (_qty - 1).clamp(1, 5)), icon: const Icon(Icons.remove)),
                Text('$_qty', style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(onPressed: () => setState(() => _qty++), icon: const Icon(Icons.add, color: AppColors.primary)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Return to', style: TextStyle(fontWeight: FontWeight.w800)), SizedBox(height: 6), NexSelect(value: 'Branch store', icon: Icons.storefront_outlined)])),
          const SizedBox(height: 8),
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Reason *'),
                NexSelect(value: _reason, onTap: () => nexPick(context, title: 'Reason', options: const ['Part not needed', 'Wrong part', 'Damaged'], onPick: (v) => setState(() => _reason = v))),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const NexCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Notes', style: TextStyle(fontWeight: FontWeight.w800)), SizedBox(height: 6), TextField(decoration: InputDecoration(hintText: 'Notes'))])),
          const SizedBox(height: 8),
          NexInfo('$_qty unit back to stock', tone: NexTone.blue, icon: Icons.arrow_forward),
        ],
      ),
    );
  }
}
