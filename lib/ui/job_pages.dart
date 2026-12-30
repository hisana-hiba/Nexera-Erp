import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'kit.dart';
import 'qc_pages.dart';
import 'repair_pages.dart';
import 'request_pages.dart';
import 'service_pages.dart';

class AssignDevice {
  const AssignDevice({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}

class AssignTechnicianPage extends StatefulWidget {
  const AssignTechnicianPage({
    super.key,
    this.rejected = false,
    this.reason = '',
    this.closeParent = false,
    this.entryId = '',
    this.serviceNo = '',
    this.devices = const [],
  });

  final bool rejected;
  final String reason;
  final bool closeParent;
  final String entryId;
  final String serviceNo;
  final List<AssignDevice> devices;

  @override
  State<AssignTechnicianPage> createState() => _AssignTechnicianPageState();
}

class _AssignTechnicianPageState extends State<AssignTechnicianPage> {
  var _device = 0;
  var _tech = 0;
  var _loading = true;
  List<AppUser> _technicians = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    try {
      final repo = context.read<ErpRepository>();
      final deviceId = widget.devices.isEmpty
          ? ''
          : widget.devices[_device.clamp(0, widget.devices.length - 1)].id;
      final people = deviceId.isEmpty
          ? await repo.technicians()
          : await repo.eligibleTechnicians(
              deviceId,
              entryId: widget.entryId,
              serviceNo: widget.serviceNo,
            );
      if (!mounted) return;
      setState(() {
        _technicians = people;
        if (_tech >= people.length) _tech = 0;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _technicians = [];
        _loading = false;
      });
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _technicians.isEmpty
        ? null
        : _technicians[_tech.clamp(0, _technicians.length - 1)];
    final tech = selected == null ? '' : selected.name.split(' ').first;
    return NexScaffold(
      background: const Color(0xFFF4F6FA),
      title: widget.rejected ? 'Reassign technician' : 'Assign technician',
      onRefresh: _load,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      footer: SizedBox(
        height: 38,
        width: double.infinity,
        child: FilledButton(
          onPressed: selected == null || widget.devices.isEmpty
              ? null
              : () async {
                  final name = selected.name;
                  final device = widget
                      .devices[_device.clamp(0, widget.devices.length - 1)];
                  try {
                    await context.read<ErpRepository>().assign(
                      device.id,
                      selected.id,
                    );
                  } catch (error) {
                    if (!context.mounted) return;
                    nexToast(context, '$error');
                    return;
                  }
                  if (!context.mounted) return;
                  nexToast(
                    context,
                    '$tech will receive this device in Incoming.',
                  );
                  final nav = Navigator.of(context);
                  nav.pop(name);
                  if (widget.rejected && widget.closeParent) nav.pop();
                },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 38),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          child: const Text('Assign device'),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.rejected) ...[
            const NexInfo(
              'Rejected. The device is back at Service Entry and the entry stays open.',
              tone: NexTone.amber,
              icon: Icons.assignment_return_outlined,
            ),
            if (widget.reason.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE6EAF1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rejection reason',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(widget.reason.trim()),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE6EAF1)),
            ),
            child: const Row(
              children: [
                Icon(Icons.laptop_mac, color: AppColors.primary, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Select an eligible technician',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Device',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          if (widget.devices.isEmpty)
            const Text(
              'No devices are ready to assign.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            )
          else
            for (var index = 0; index < widget.devices.length; index++)
              _PickRow(
                index: (index + 1).toString().padLeft(2, '0'),
                title: widget.devices[index].title,
                subtitle: widget.devices[index].subtitle.isEmpty
                    ? 'Complaint not recorded'
                    : widget.devices[index].subtitle,
                selected: _device == index,
                onTap: () {
                  if (_device == index) return;
                  setState(() => _device = index);
                  _load();
                },
              ),
          const SizedBox(height: 6),
          const Text(
            'Eligible technicians',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const TextField(
            decoration: InputDecoration(
              hintText: 'Find technician',
              prefixIcon: Icon(Icons.search, size: 18, color: AppColors.muted),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: EdgeInsets.symmetric(vertical: 8),
            ),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_technicians.isEmpty)
            const Text(
              'No eligible technicians.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            )
          else
            for (var index = 0; index < _technicians.length; index++)
              _TechRow(
                initials(_technicians[index].name),
                _technicians[index].name,
                _technicians[index].role,
                _tech == index,
                () => setState(() => _tech = index),
              ),
          const SizedBox(height: 6),
          NexInfo(
            tech.isEmpty
                ? 'Choose a technician.'
                : '$tech will receive this device in Incoming.',
            tone: NexTone.green,
            icon: Icons.check_circle_outline,
          ),
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final String index;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? const Color(0xFFFFF5F8) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.primary : const Color(0xFFE6EAF1),
              ),
            ),
            child: Row(
              children: [
                Text(
                  index,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.laptop_mac_outlined, size: 15),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? AppColors.primary : AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 16,
                  color: selected ? AppColors.primary : AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TechRow extends StatelessWidget {
  const _TechRow(
    this.initials,
    this.name,
    this.meta,
    this.selected,
    this.onTap,
  );
  final String initials;
  final String name;
  final String meta;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? const Color(0xFFFFF5F8) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.primary : const Color(0xFFE6EAF1),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: selected
                      ? AppColors.soft
                      : const Color(0xFFEEF2FF),
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: selected ? AppColors.primary : const Color(0xFF2563EB),
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        meta,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 16,
                  color: selected ? AppColors.primary : AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TechJob {
  const TechJob({
    required this.id,
    required this.code,
    required this.device,
    required this.customer,
    required this.complaint,
    required this.stage,
    required this.ready,
    required this.branch,
    required this.buckets,
    this.entryId = '',
    this.incoming = false,
    this.waiting = false,
  });

  final String id;
  final String entryId;
  final String code;
  final String device;
  final String customer;
  final String complaint;
  final String stage;
  final String ready;
  final String branch;
  final Set<String> buckets;
  final bool incoming;
  final bool waiting;

  bool matches(String query) {
    final value = query.trim().toLowerCase();
    if (value.isEmpty) return true;
    return code.toLowerCase().contains(value) ||
        device.toLowerCase().contains(value) ||
        customer.toLowerCase().contains(value) ||
        complaint.toLowerCase().contains(value);
  }
}

List<TechJob> techJobs = [];

const _bucketFilters = {
  'INCOMING': 'Incoming',
  'ACTIVE': 'Active',
  'DUE_TODAY': 'Due today',
  'WAITING_SPARE': 'Waiting for spare',
  'OVERDUE': 'Overdue',
  'COMPLETED': 'Completed',
};

Future<void> loadTechJobs(ErpRepository repo, {String? branchId}) async {
  final merged = <String, TechJob>{};
  for (final filter in _bucketFilters.entries) {
    final snapshot = await repo.workQueue(
      bucket: filter.key,
      branchId: branchId,
    );
    for (final item in snapshot.items) {
      final previous = merged[item.deviceId];
      final buckets = {...?previous?.buckets, filter.value};
      merged[item.deviceId] = _jobFrom(item, buckets);
    }
  }
  techJobs = merged.values.toList();
}

TechJob _jobFrom(WorkItem item, Set<String> buckets) {
  return TechJob(
    id: item.deviceId,
    entryId: item.entryId,
    code: item.serviceNo,
    device: item.deviceLabel,
    customer: item.customerName,
    complaint: item.complaintSummary,
    stage: stageLabel(item.stage),
    ready: dueLabel(item.expectedReady),
    branch: item.branchName.isEmpty ? 'Branch' : item.branchName,
    buckets: buckets,
    incoming:
        buckets.contains('Incoming') || item.stage == DeviceStage.incoming,
    waiting:
        buckets.contains('Waiting for spare') ||
        item.stage == DeviceStage.waitingSpare,
  );
}

int techCount(String bucket, String branch) => techJobs
    .where(
      (job) =>
          (branch.isEmpty || job.branch == branch) &&
          job.buckets.contains(bucket),
    )
    .length;

void openTechJob(BuildContext context, TechJob job) {
  if (job.incoming) {
    nexOpenFull(context, IncomingAssignmentPage(job: job));
    return;
  }
  nexOpenFull(context, EntryOverviewPage(code: job.code, entryId: job.entryId));
}

void openTechJobFlow(BuildContext context, TechJob? job) {
  nexOpenFull(
    context,
    EntryOverviewPage(code: job?.code ?? '', entryId: job?.entryId ?? ''),
  );
}

_JobThumb _thumbFor(String device) {
  final name = device.toLowerCase();
  if (name.contains('hp')) return _JobThumb.hp;
  if (name.contains('samsung') ||
      name.contains('iphone') ||
      name.contains('ipad') ||
      name.contains('oneplus'))
    return _JobThumb.samsung;
  return _JobThumb.dell;
}

NexTone _toneFor(String stage) {
  if (stage == 'Waiting for spare') return NexTone.amber;
  if (stage == 'Delivered') return NexTone.green;
  if (stage == 'Assign Technician') return NexTone.amber;
  return NexTone.blue;
}

class MyJobsPage extends StatefulWidget {
  const MyJobsPage({super.key, this.bucket});

  final String? bucket;

  @override
  State<MyJobsPage> createState() => _MyJobsPageState();
}

class _MyJobsPageState extends State<MyJobsPage> {
  final _search = TextEditingController();
  var _tab = 0;
  var _branch = '';
  var _branches = <String>[];
  var _filter = 'All';
  var _query = '';
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    final bucket = widget.bucket;
    if (bucket == 'Incoming') {
      _tab = 1;
    } else if (bucket == 'Due today') {
      _tab = 2;
    } else if (bucket == 'Waiting for spare' ||
        bucket == 'Overdue' ||
        bucket == 'Completed') {
      _filter = bucket!;
    }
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
      final repo = context.read<ErpRepository>();
      final branchId = context.read<SessionViewModel>().branchId;
      final branches = await repo.branches();
      await loadTechJobs(repo, branchId: branchId);
      if (!mounted) return;
      setState(() {
        _branches = [for (final branch in branches) branch.name];
        if (_branch.isNotEmpty && !_branches.contains(_branch)) _branch = '';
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

  bool _visible(TechJob job) {
    if (_branch.isNotEmpty && job.branch != _branch) return false;
    if (!job.matches(_query)) return false;
    if (_filter != 'All') return job.buckets.contains(_filter);
    if (_tab == 1) return job.buckets.contains('Incoming');
    if (_tab == 2) return job.buckets.contains('Due today');
    return job.buckets.contains('Active');
  }

  void _open(TechJob job) => openTechJob(context, job);

  @override
  Widget build(BuildContext context) {
    final jobs = [
      for (final job in techJobs)
        if (_visible(job))
          _JobCard(
            code: job.code,
            stage: job.stage,
            tone: _toneFor(job.stage),
            device: job.device,
            customer: job.customer,
            issue: job.complaint,
            due: job.ready,
            dueColor: job.buckets.contains('Overdue')
                ? AppColors.primary
                : const Color(0xFF6B7280),
            thumb: _thumbFor(job.device),
            onTap: () => _open(job),
          ),
    ];
    final moreOn =
        _filter == 'Overdue' ||
        _filter == 'Waiting for spare' ||
        _filter == 'Completed';
    return NexScaffold(
      title: 'My jobs',
      onRefresh: _load,
      actions: [
        IconButton(
          onPressed: () => nexPick(
            context,
            title: 'Filter',
            options: const [
              'All',
              'Incoming',
              'Active',
              'Due today',
              'Waiting for spare',
              'Overdue',
              'Completed',
            ],
            onPick: (value) => setState(() {
              _filter = value;
              if (value == 'Incoming') _tab = 1;
              if (value == 'Due today') _tab = 2;
              if (value == 'Active' || value == 'All') _tab = 0;
            }),
          ),
          icon: Icon(
            Icons.tune,
            color: _filter == 'All' ? AppColors.ink : AppColors.primary,
          ),
        ),
      ],
      body: Column(
        children: [
          _JobSelect(
            _branch.isEmpty ? 'All branches' : _branch,
            icon: Icons.storefront_outlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branches.isEmpty
                  ? const ['No branches']
                  : ['All branches', ..._branches],
              onPick: (value) => setState(
                () => _branch = value == 'All branches' ? '' : value,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _JobSearch(
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 10),
          _JobTabs(
            index: moreOn ? 3 : _tab,
            labels: [
              'Active ${techCount('Active', _branch)}',
              'Incoming ${techCount('Incoming', _branch)}',
              'Due today ${techCount('Due today', _branch)}',
            ],
            moreLabel: moreOn ? _filter : 'More',
            onChanged: (value) => setState(() {
              _tab = value;
              _filter = 'All';
            }),
            onMore: () => nexPick(
              context,
              title: 'More',
              options: const ['Overdue', 'Waiting for spare', 'Completed'],
              onPick: (value) => setState(() => _filter = value),
            ),
          ),
          const SizedBox(height: 12),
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
          else if (jobs.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Text(
                'No jobs match.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            ...jobs,
        ],
      ),
    );
  }
}

class _JobSelect extends StatelessWidget {
  const _JobSelect(this.value, {required this.icon, required this.onTap});
  final String value;
  final IconData icon;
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
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE3E5EB)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: AppColors.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JobSearch extends StatelessWidget {
  const _JobSearch({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E5EB)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 18, color: Color(0xFF9AA1AE)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
              cursorColor: AppColors.primary,
              decoration: const InputDecoration(
                isCollapsed: true,
                isDense: true,
                filled: false,
                hintText: 'Service no., customer or device',
                hintStyle: TextStyle(
                  color: Color(0xFF9AA1AE),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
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

class _JobTabs extends StatelessWidget {
  const _JobTabs({
    required this.index,
    required this.labels,
    required this.moreLabel,
    required this.onChanged,
    required this.onMore,
  });
  final int index;
  final List<String> labels;
  final String moreLabel;
  final ValueChanged<int> onChanged;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final moreOn = index == 3;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(i),
              child: Column(
                children: [
                  Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: i == index ? AppColors.primary : AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 3,
                    width: 48,
                    decoration: BoxDecoration(
                      color: i == index
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: InkWell(
            onTap: onMore,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        moreLabel,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: moreOn ? AppColors.primary : AppColors.muted,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: moreOn ? AppColors.primary : AppColors.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 3,
                  width: 48,
                  decoration: BoxDecoration(
                    color: moreOn ? AppColors.primary : Colors.transparent,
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

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.code,
    required this.stage,
    required this.tone,
    required this.device,
    required this.customer,
    required this.issue,
    required this.due,
    required this.dueColor,
    required this.thumb,
    required this.onTap,
  });
  final String code;
  final String stage;
  final NexTone tone;
  final String device;
  final String customer;
  final String issue;
  final String due;
  final Color dueColor;
  final _JobThumb thumb;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NexCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            _JobArt(thumb),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        code,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _JobPill(stage, tone),
                    ],
                  ),
                  Text(
                    device,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  _JobMeta(
                    Icons.person_outline,
                    customer,
                    const Color(0xFF4B5160),
                  ),
                  _JobMeta(
                    Icons.build_outlined,
                    issue,
                    const Color(0xFF4B5160),
                  ),
                  _JobMeta(
                    Icons.schedule,
                    due,
                    dueColor,
                    strong: dueColor == AppColors.primary,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Color(0xFFC5CAD3)),
          ],
        ),
      ),
    );
  }
}

class _JobMeta extends StatelessWidget {
  const _JobMeta(this.icon, this.label, this.color, {this.strong = false});
  final IconData icon;
  final String label;
  final Color color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: strong ? color : const Color(0xFF9AA1AE)),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _JobPill extends StatelessWidget {
  const _JobPill(this.label, this.tone);
  final String label;
  final NexTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
  }
}

enum _JobThumb { dell, samsung, hp }

class _JobArt extends StatelessWidget {
  const _JobArt(this.kind);
  final _JobThumb kind;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 44,
      child: CustomPaint(painter: _JobArtPainter(kind)),
    );
  }
}

class _JobArtPainter extends CustomPainter {
  const _JobArtPainter(this.kind);
  final _JobThumb kind;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == _JobThumb.samsung) {
      _phone(canvas, size);
    } else {
      _laptop(canvas, size, hp: kind == _JobThumb.hp);
    }
  }

  void _laptop(Canvas canvas, Size size, {required bool hp}) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(4, 6, size.width - 8, size.height - 18),
      const Radius.circular(4),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFFD5D8DE));
    final screen = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 9, size.width - 16, size.height - 26),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7EB6FF), Color(0xFF2F6FE4)],
        ).createShader(screen.outerRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height - 14, size.width, 8),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFC5C9D1),
    );
    final label = hp ? 'hp' : '';
    if (label.isNotEmpty) {
      final builder = TextPainter(
        text: const TextSpan(
          text: 'hp',
          style: TextStyle(
            color: Color(0xFF123A8C),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      builder.paint(canvas, Offset((size.width - builder.width) / 2, 22));
    }
  }

  void _phone(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.28, 2, size.width * 0.44, size.height - 4),
      const Radius.circular(6),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF2C313A));
    final screen = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.31, 6, size.width * 0.38, size.height - 12),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE9D5FF), Color(0xFF7C3AED)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(screen.outerRect),
    );
  }

  @override
  bool shouldRepaint(covariant _JobArtPainter oldDelegate) =>
      oldDelegate.kind != kind;
}

class IncomingAssignmentPage extends StatefulWidget {
  const IncomingAssignmentPage({super.key, this.job});

  final TechJob? job;

  @override
  State<IncomingAssignmentPage> createState() => _IncomingAssignmentPageState();
}

class _IncomingAssignmentPageState extends State<IncomingAssignmentPage> {
  var _rejecting = false;
  final _reason = TextEditingController();
  late TechJob? job = widget.job;

  Future<void> _load() async {
    final id = job?.id ?? '';
    try {
      final repo = context.read<ErpRepository>();
      final branchId = context.read<SessionViewModel>().branchId;
      await loadTechJobs(repo, branchId: branchId);
      if (!mounted) return;
      TechJob? match;
      for (final item in techJobs) {
        if (item.id == id) {
          match = item;
          break;
        }
      }
      setState(() => job = match ?? job);
    } catch (_) {}
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Incoming assignment',
      onRefresh: _load,
      footer: _rejecting
          ? Row(
              children: [
                Expanded(
                  child: NexButton(
                    'Back',
                    outline: true,
                    onPressed: () => setState(() => _rejecting = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: NexButton(
                    'Confirm rejection',
                    onPressed: () async {
                      final reason = _reason.text.trim();
                      if (reason.isEmpty) {
                        nexToast(context, 'Add a reason before rejecting.');
                        return;
                      }
                      final id = job?.id ?? '';
                      if (id.isEmpty) {
                        nexToast(
                          context,
                          'This assignment is no longer available.',
                        );
                        return;
                      }
                      try {
                        await context.read<ErpRepository>().reject(id, reason);
                        if (!context.mounted) return;
                        nexOpenFull(
                          context,
                          AssignTechnicianPage(
                            rejected: true,
                            reason: reason,
                            closeParent: true,
                            serviceNo: job?.code ?? '',
                            devices: job == null
                                ? const []
                                : [
                                    AssignDevice(
                                      id: job!.id,
                                      title: job!.device,
                                      subtitle: job!.complaint,
                                    ),
                                  ],
                          ),
                        );
                      } catch (error) {
                        if (!context.mounted) return;
                        nexToast(context, '$error');
                      }
                    },
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: NexButton(
                    'Reject',
                    outline: true,
                    onPressed: () => setState(() => _rejecting = true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: NexButton(
                    'Accept job',
                    onPressed: () async {
                      final id = job?.id ?? '';
                      if (id.isEmpty) {
                        nexToast(
                          context,
                          'This assignment is no longer available.',
                        );
                        return;
                      }
                      try {
                        await context.read<ErpRepository>().accept(id);
                        if (!context.mounted) return;
                        nexToast(context, 'Job accepted.');
                        openTechJobFlow(context, job);
                      } catch (error) {
                        if (!context.mounted) return;
                        nexToast(context, '$error');
                      }
                    },
                  ),
                ),
              ],
            ),
      body: _rejecting ? _rejectBody() : _acceptBody(),
    );
  }

  Widget _acceptBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const NexPill(
          'Awaiting acceptance',
          tone: NexTone.amber,
          icon: Icons.schedule,
        ),
        const SizedBox(height: 10),
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                job?.code ?? 'Job',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                job?.branch ?? '',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.laptop_mac,
                    size: 64,
                    color: Color(0xFF3B82F6),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job?.device ?? 'Device',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(job?.customer ?? 'Customer'),
                        Text(
                          job?.ready ?? '',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(),
              const Text(
                'Reported issue',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              Text(
                job?.complaint.isNotEmpty == true
                    ? job!.complaint
                    : 'No complaint recorded.',
              ),
              const SizedBox(height: 8),
              const Divider(),
              NexLink(
                'View entry & history',
                onTap: () => openTechJobFlow(context, job),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const NexInfo('If rejected, this device returns for reassignment.'),
      ],
    );
  }

  Widget _rejectBody() {
    return Column(
      children: [
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      job?.code ?? 'Job',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const NexPill('Awaiting acceptance', tone: NexTone.amber),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.laptop_mac, color: Color(0xFF3B82F6)),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job?.device ?? 'Device',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        job?.customer ?? 'Customer',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        job?.branch ?? '',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Divider(),
              Text(
                job?.ready.isNotEmpty == true
                    ? 'Due ${job!.ready}'
                    : 'No due date',
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Complaint',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                job?.complaint.isNotEmpty == true
                    ? job!.complaint
                    : 'No complaint recorded.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        NexCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Collected items',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(job?.device ?? 'Device'),
                  ],
                ),
              ),
              NexLink(
                'View entry >',
                onTap: () => openTechJobFlow(context, job),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        NexCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rejection reason',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              TextField(controller: _reason, maxLines: 2),
              const SizedBox(height: 6),
              const Text(
                'Returns this device for reassignment. The entry stays open.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class JobDetailsPage extends StatefulWidget {
  const JobDetailsPage({super.key, this.waiting = false, this.job});
  final bool waiting;
  final TechJob? job;

  @override
  State<JobDetailsPage> createState() => _JobDetailsPageState();
}

class _JobDetailsPageState extends State<JobDetailsPage> {
  late int _tab = widget.waiting ? 2 : 0;
  late TechJob? job = widget.job;

  String get _jobLabel {
    if (job == null) return '';
    return '${job!.code} · ${job!.device}';
  }

  Future<void> _load() async {
    final id = job?.id ?? '';
    try {
      final repo = context.read<ErpRepository>();
      final branchId = context.read<SessionViewModel>().branchId;
      await loadTechJobs(repo, branchId: branchId);
      if (!mounted) return;
      TechJob? match;
      for (final item in techJobs) {
        if (item.id == id) {
          match = item;
          break;
        }
      }
      setState(() => job = match ?? job);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Job details',
      onRefresh: _load,
      actions: [
        IconButton(
          onPressed: () => nexOpenFull(
            context,
            TransferDevicePage(deviceId: job?.id ?? '', title: _jobLabel),
          ),
          icon: const Icon(Icons.more_horiz),
        ),
      ],
      footer: NexButton(
        'Update status',
        icon: Icons.keyboard_arrow_down,
        onPressed: () => nexPick(
          context,
          title: 'Update status',
          options: const [
            'Continue repair',
            'Waiting for spare',
            'Send to Quality Check',
            'Transfer device',
          ],
          onPick: (value) {
            if (value == 'Continue repair')
              nexOpenFull(
                context,
                RepairPage(deviceId: job?.id ?? '', title: _jobLabel),
              );
            if (value == 'Send to Quality Check')
              nexOpenFull(
                context,
                RepairOutcomePage(deviceId: job?.id ?? '', title: _jobLabel),
              );
            if (value == 'Transfer device')
              nexOpenFull(
                context,
                TransferDevicePage(deviceId: job?.id ?? '', title: _jobLabel),
              );
            if (value == 'Waiting for spare') setState(() => _tab = 2);
          },
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      job?.code ?? 'Job',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    NexPill(
                      widget.waiting || _tab == 2
                          ? 'Waiting for spare'
                          : 'In progress',
                      tone: widget.waiting || _tab == 2
                          ? NexTone.amber
                          : NexTone.blue,
                      icon: Icons.circle,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.laptop_mac,
                      size: 56,
                      color: Color(0xFF3B82F6),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job?.device ?? 'Device',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          job?.stage ?? '',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(),
                Row(
                  children: [
                    const Icon(Icons.person_outline),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        job?.customer ?? 'Customer',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    CircleAvatar(
                      backgroundColor: AppColors.soft,
                      child: IconButton(
                        onPressed: () => nexToast(
                          context,
                          'No phone number is on this job.',
                        ),
                        icon: const Icon(Icons.phone, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Reported issue',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  job?.complaint.isNotEmpty == true
                      ? job!.complaint
                      : 'No complaint recorded.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NexTabs(
            tabs: const ['Work log', 'Spare parts', 'Timeline'],
            index: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          if (_tab == 0) ...[
            NexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Diagnosis',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        onPressed: () => nexOpenFull(
                          context,
                          RepairNotesPage(
                            deviceId: job?.id ?? '',
                            title: _jobLabel,
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                    ],
                  ),
                  Text(
                    job?.complaint.isNotEmpty == true
                        ? job!.complaint
                        : 'No diagnosis yet.',
                  ),
                  const Divider(),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 16,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          job?.ready.isNotEmpty == true
                              ? job!.ready
                              : 'No time recorded',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                      NexLink(
                        '+ Add note',
                        onTap: () => nexOpenFull(
                          context,
                          RepairNotesPage(
                            deviceId: job?.id ?? '',
                            title: _jobLabel,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            NexCard(
              onTap: () => nexOpenFull(
                context,
                SparePartsPage(deviceId: job?.id ?? '', title: _jobLabel),
              ),
              child: const Row(
                children: [
                  Icon(Icons.inventory_2_outlined, color: AppColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Check spare parts',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: AppColors.primary),
                ],
              ),
            ),
          ],
          if (_tab == 1)
            NexCard(
              onTap: () => nexOpenFull(
                context,
                SparePartsPage(deviceId: job?.id ?? '', title: _jobLabel),
              ),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.inventory_2_outlined),
                title: Text(
                  'Spare requests',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text('Open the spare list for this device'),
                trailing: Icon(Icons.chevron_right),
              ),
            ),
          if (_tab == 2)
            NexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Job timeline',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Activity appears here after the device is updated.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  _Time(
                    'Opened',
                    job?.code ?? 'This job',
                    job?.ready ?? '',
                    active: true,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Time extends StatelessWidget {
  const _Time(this.title, this.subtitle, this.time, {this.active = false});
  final String title;
  final String subtitle;
  final String time;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              active ? Icons.circle : Icons.circle_outlined,
              size: 12,
              color: active ? AppColors.primary : AppColors.muted,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            time,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class ServiceWorkflowPage extends StatelessWidget {
  const ServiceWorkflowPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Service workflow',
      footer: NexButton(
        'Open Quality Check',
        onPressed: () => nexOpenFull(context, const QcChecklistPage()),
      ),
      body: Column(
        children: [
          const NexCard(
            child: Row(
              children: [
                Icon(Icons.smartphone_outlined),
                SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No job selected',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text('Open a job to see its stage'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Column(
              children: [
                const _Step(
                  '1',
                  'Service Entry',
                  '14 Dec',
                  'Completed',
                  done: true,
                ),
                const _Step(
                  '2',
                  'Assign Technician',
                  'Assigned technician',
                  'Completed',
                  done: true,
                ),
                const _Step(
                  '3',
                  'Repair',
                  'Display replaced',
                  'Completed',
                  done: true,
                ),
                _Step(
                  '4',
                  'Quality Check',
                  '',
                  'Start check >',
                  current: true,
                  onTap: () => nexOpenFull(context, const QcChecklistPage()),
                ),
                const _Step('5', 'Ready / Rack', '', ''),
                const _Step('6', 'Collect & Bill', '', ''),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            onTap: () => nexOpenFull(context, const JobDetailsPage()),
            child: const Row(
              children: [
                Icon(Icons.receipt_long_outlined, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'View activity log',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(
    this.n,
    this.title,
    this.subtitle,
    this.trailing, {
    this.done = false,
    this.current = false,
    this.onTap,
  });
  final String n;
  final String title;
  final String subtitle;
  final String trailing;
  final bool done;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = done
        ? const Color(0xFF16A34A)
        : current
        ? AppColors.primary
        : AppColors.muted;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: done
                  ? const Color(0xFF16A34A)
                  : current
                  ? AppColors.primary
                  : const Color(0xFFE5E7EB),
              child: Text(
                n,
                style: TextStyle(
                  color: done || current ? Colors.white : AppColors.muted,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            if (done) const NexPill('Completed', tone: NexTone.green),
            if (current)
              Text(
                trailing,
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
          ],
        ),
      ),
    );
  }
}

class _RadioChoice extends StatelessWidget {
  const _RadioChoice({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransferDevicePage extends StatefulWidget {
  const TransferDevicePage({
    super.key,
    this.deviceId = '',
    this.title = '',
    this.technician = '',
    this.entryId = '',
  });

  final String deviceId;
  final String title;
  final String technician;
  final String entryId;

  @override
  State<TransferDevicePage> createState() => _TransferDevicePageState();
}

class _TransferDevicePageState extends State<TransferDevicePage> {
  var _handoff = true;
  var _next = '';
  String? _nextId;
  var _people = <AppUser>[];
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final people = widget.deviceId.isEmpty
          ? await repo.technicians()
          : await repo.eligibleTechnicians(
              widget.deviceId,
              entryId: widget.entryId,
            );
      if (!mounted) return;
      setState(() {
        _people = people;
        if (people.isNotEmpty) {
          _next = people.first.name;
          _nextId = people.first.id;
        }
      });
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexScaffold(
      title: 'Transfer device',
      onRefresh: _load,
      footer: NexButton(
        _handoff ? 'Send handoff' : 'Send reassignment',
        onPressed: () async {
          if (widget.deviceId.isEmpty || (_nextId ?? '').isEmpty) {
            nexToast(context, 'Choose a technician for this device.');
            return;
          }
          try {
            await context.read<ErpRepository>().reassign(
              widget.deviceId,
              _nextId!,
              _notes.text,
              handoff: _handoff,
            );
          } catch (error) {
            if (!context.mounted) return;
            nexToast(context, '$error');
            return;
          }
          if (!context.mounted) return;
          nexToast(
            context,
            _handoff
                ? 'Handoff sent to $_next.'
                : 'Device reassigned to $_next.',
          );
          Navigator.pop(context);
        },
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexCard(
            child: Row(
              children: [
                const Icon(Icons.laptop_mac_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title.isEmpty ? 'Device' : widget.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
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
                const Text(
                  'Transfer type',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                _RadioChoice(
                  title: 'Reassign',
                  subtitle: 'I need help to finish this repair.',
                  selected: !_handoff,
                  onTap: () => setState(() => _handoff = false),
                ),
                _RadioChoice(
                  title: 'Handoff',
                  subtitle: 'My portion is complete.',
                  selected: _handoff,
                  onTap: () => setState(() => _handoff = true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NexCard(
            child: Row(
              children: [
                NexAvatar(
                  initials(
                    widget.technician.isEmpty ? 'Tech' : widget.technician,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Current technician',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    Text(
                      widget.technician.isEmpty
                          ? 'Not assigned'
                          : widget.technician,
                      style: const TextStyle(fontWeight: FontWeight.w800),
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
                const Text(
                  'Next technician',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                NexSelect(
                  value: _next.isEmpty ? 'Select technician' : _next,
                  icon: Icons.search,
                  onTap: () => nexPick(
                    context,
                    title: 'Technician',
                    options: _people.isEmpty
                        ? const ['No technicians']
                        : [for (final person in _people) person.name],
                    onPick: (value) {
                      final match = _people.cast<AppUser?>().firstWhere(
                        (person) => person?.name == value,
                        orElse: () => null,
                      );
                      if (match == null) return;
                      setState(() {
                        _next = match.name;
                        _nextId = match.id;
                      });
                    },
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
                const Text(
                  'Handoff notes',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notes,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Notes for the next technician',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const NexInfo(
            'Work history stays with the device. Ravi must accept the handoff.',
          ),
        ],
      ),
    );
  }
}
