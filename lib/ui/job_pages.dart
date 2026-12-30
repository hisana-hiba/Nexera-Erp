import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'package:provider/provider.dart';

import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'kit.dart';
import 'photos.dart';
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
      title: widget.rejected ? 'Reassign technician' : 'Assign technician',
      onRefresh: _load,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 12),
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
            backgroundColor: AppColors.deep,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 38),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: AppTheme.buttonShape,
            textStyle: const TextStyle(fontFamily: AppTheme.fontFamily,
              fontWeight: FontWeight.w600,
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
              icon: NexIcons.assignmentReturnOutlined,
            ),
            if (widget.reason.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: AppColors.field,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.field),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rejection reason',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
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
              color: AppColors.field,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.field),
            ),
            child: const Row(
              children: [
                Icon(NexIcons.laptopMac, color: AppColors.primary, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Select an eligible technician',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Device',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          if (widget.devices.isEmpty)
            const Text(
              'No devices are ready to assign.',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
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
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const TextField(
            decoration: InputDecoration(
              hintText: 'Find technician',
              prefixIcon: Icon(NexIcons.search, size: 18, color: AppColors.muted),
              isDense: true,
              filled: true,
              fillColor: AppColors.field,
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
                fontWeight: FontWeight.w500,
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
            icon: NexIcons.checkCircleOutline,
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
        color: selected ? AppColors.soft : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.line,
              ),
            ),
            child: Row(
              children: [
                Text(
                  index,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(NexIcons.laptopMacOutlined, size: 15),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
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
                      ? NexIcons.radioButtonChecked
                      : NexIcons.radioButtonOff,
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
        color: selected ? AppColors.soft : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.line,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: selected
                      ? AppColors.soft
                      : AppColors.soft,
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: selected ? AppColors.primary : AppColors.info,
                      fontWeight: FontWeight.w700,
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
                          fontWeight: FontWeight.w700,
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
                      ? NexIcons.radioButtonChecked
                      : NexIcons.radioButtonOff,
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
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TechJobCard(job: job, onTap: () => _open(job)),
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
            NexIcons.tune,
            color: _filter == 'All' ? Colors.white : AppColors.sage,
          ),
        ),
      ],
      body: Column(
        children: [
          NexSelect(
            value: _branch.isEmpty ? 'All branches' : _branch,
            icon: NexIcons.storefrontOutlined,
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
          const SizedBox(height: 10),
          NexSearch(
            hint: 'Service no., customer or device',
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 14),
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
                  color: AppColors.danger,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          else if (jobs.isEmpty)
            const NexEmpty('No jobs match.')
          else
            ...jobs,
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
    return NexTabs(
      tabs: [...labels, moreLabel],
      index: index,
      menuIndex: labels.length,
      onChanged: (value) =>
          value == labels.length ? onMore() : onChanged(value),
    );
  }
}

/// One assigned device, used by every job list.
class TechJobCard extends StatelessWidget {
  const TechJobCard({super.key, required this.job, this.onTap});

  final TechJob job;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final overdue = job.buckets.contains('Overdue');
    final dueColor = overdue ? AppColors.danger : AppColors.inkSoft;
    return NexCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DeviceImage(job.device, width: 64, height: 72),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              job.code,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          NexPill(job.stage, tone: _toneFor(job.stage)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        job.device,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          job.customer,
                          job.complaint,
                        ].where((part) => part.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: overdue
                ? AppColors.dangerSoft.withValues(alpha: 0.55)
                : AppColors.fill.withValues(alpha: 0.7),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(NexIcons.schedule, size: 16, color: dueColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    job.ready,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: dueColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  job.incoming ? 'Review assignment' : 'Open device',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  NexIcons.arrowForward,
                  size: 14,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
          icon: NexIcons.schedule,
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
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                job?.branch ?? '',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  DeviceImage(job?.device ?? '', width: 64, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job?.device ?? 'Device',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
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
                  fontWeight: FontWeight.w700,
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
                        fontWeight: FontWeight.w700,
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
                  const Icon(NexIcons.laptopMac, color: AppColors.info),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job?.device ?? 'Device',
                        style: const TextStyle(fontWeight: FontWeight.w700),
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
                style: TextStyle(fontWeight: FontWeight.w700),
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
                      style: TextStyle(fontWeight: FontWeight.w700),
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
                style: TextStyle(fontWeight: FontWeight.w700),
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
          icon: const Icon(NexIcons.moreHoriz),
        ),
      ],
      footer: NexButton(
        'Update status',
        icon: NexIcons.keyboardArrowDown,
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
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    NexPill(
                      widget.waiting || _tab == 2
                          ? 'Waiting for spare'
                          : 'In progress',
                      tone: widget.waiting || _tab == 2
                          ? NexTone.amber
                          : NexTone.blue,
                      icon: NexIcons.circle,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    DeviceImage(job?.device ?? '', width: 64, height: 64),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job?.device ?? 'Device',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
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
                    const Icon(NexIcons.personOutline),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        job?.customer ?? 'Customer',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    CircleAvatar(
                      backgroundColor: AppColors.soft,
                      child: IconButton(
                        onPressed: () => nexToast(
                          context,
                          'No phone number is on this job.',
                        ),
                        icon: const Icon(NexIcons.phone, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Reported issue',
                  style: TextStyle(fontWeight: FontWeight.w700),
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
                          style: TextStyle(fontWeight: FontWeight.w700),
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
                        icon: const Icon(NexIcons.editOutlined, size: 18),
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
                        NexIcons.schedule,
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
                  Icon(NexIcons.inventory2Outlined, color: AppColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Check spare parts',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(NexIcons.chevronRight, color: AppColors.primary, size: 16),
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
                leading: Icon(NexIcons.inventory2Outlined),
                title: Text(
                  'Spare requests',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('Open the spare list for this device'),
                trailing: Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
              ),
            ),
          if (_tab == 2)
            NexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Job timeline',
                    style: TextStyle(fontWeight: FontWeight.w700),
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
              active ? NexIcons.circle : NexIcons.circleOutlined,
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
                  style: const TextStyle(fontWeight: FontWeight.w700),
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
                NexIconBadge(NexIcons.smartphoneOutlined),
                SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No job selected',
                      style: TextStyle(fontWeight: FontWeight.w700),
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
                Icon(NexIcons.receiptLongOutlined, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'View activity log',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(NexIcons.chevronRight, size: 16, color: AppColors.muted),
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
        ? AppColors.success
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
                  ? AppColors.success
                  : current
                  ? AppColors.primary
                  : AppColors.line,
              child: Text(
                n,
                style: TextStyle(
                  color: done || current ? Colors.white : AppColors.muted,
                  fontWeight: FontWeight.w700,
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
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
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
              selected ? NexIcons.radioButtonChecked : NexIcons.radioButtonOff,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
                DeviceImage(widget.title, width: 48, height: 48, radius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title.isEmpty ? 'Device' : widget.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
                  style: TextStyle(fontWeight: FontWeight.w700),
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
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                NexSelect(
                  value: _next.isEmpty ? 'Select technician' : _next,
                  icon: NexIcons.search,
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
                  style: TextStyle(fontWeight: FontWeight.w700),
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
