import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'package:provider/provider.dart';

import '../core/model/details.dart';
import '../core/model/entities.dart';
import '../core/model/permissions.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_view_model.dart';
import '../core/util/format.dart';
import '../core/theme/app_theme.dart';
import 'kit.dart';
import 'service_pages.dart';

class ServiceBooking {
  ServiceBooking({
    required this.code,
    required this.customer,
    required this.phone,
    required this.device,
    required this.complaint,
    required this.schedule,
    required this.branch,
    required this.status,
    required this.priority,
    this.id = '',
    this.customerId = '',
    this.notes = '',
    this.statusCode = '',
    this.intakeId = '',
    this.branchId = '',
  });

  factory ServiceBooking.fromRecord(ServiceBookingRecord record) {
    return ServiceBooking(
      id: record.id,
      code: record.code,
      customer: record.customer,
      customerId: record.customerId,
      phone: record.phone,
      device: record.device,
      complaint: record.complaint,
      schedule: record.schedule,
      branch: record.branch,
      status: record.status,
      priority: record.priority,
      notes: record.notes,
      statusCode: record.statusCode,
      intakeId: record.intakeId,
      branchId: record.branchId,
    );
  }

  final String id;
  final String code;
  final String customer;
  final String customerId;
  final String phone;
  final String device;
  final String complaint;
  final String schedule;
  final String branch;
  final String branchId;
  String status;
  final String priority;
  final String notes;
  String statusCode;
  final String intakeId;
}

class ServiceBookingsPage extends StatefulWidget {
  const ServiceBookingsPage({super.key});

  @override
  State<ServiceBookingsPage> createState() => _ServiceBookingsPageState();
}

class _ServiceBookingsPageState extends State<ServiceBookingsPage> {
  final _items = <ServiceBooking>[];
  var _branch = 'All branches';
  var _branchOptions = const ['All branches'];
  var _status = 'All statuses';
  var _priority = 'All priorities';
  var _query = '';
  var _loading = true;
  String? _error;

  List<ServiceBooking> get _visible {
    final query = _query.trim().toLowerCase();
    return [
      for (final item in _items)
        if ((_branch == 'All branches' || item.branch == _branch) &&
            (_status == 'All statuses' || item.status == _status) &&
            (_priority == 'All priorities' || item.priority == _priority) &&
            (query.isEmpty ||
                item.code.toLowerCase().contains(query) ||
                item.customer.toLowerCase().contains(query) ||
                item.phone.toLowerCase().contains(query) ||
                item.device.toLowerCase().contains(query) ||
                item.complaint.toLowerCase().contains(query)))
          item,
    ];
  }

  int _count(String status) =>
      _items.where((item) => item.status == status).length;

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
      final rows = await repo.listBookings(query: _query);
      if (!mounted) return;
      setState(() {
        _branchOptions = [
          'All branches',
          for (final branch in branches) branch.name
        ];
        _items
          ..clear()
          ..addAll([for (final row in rows) ServiceBooking.fromRecord(row)]);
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
    final canCreate =
        context.watch<SessionViewModel>().user?.can(Perm.bookingCreate) ??
            false;
    final visible = _visible;
    return NexScaffold(
      title: 'Service bookings',
      onRefresh: _load,
      footer: canCreate
          ? NexButton(
              'New booking',
              icon: NexIcons.add,
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const NewBookingPage()),
                );
                if (mounted) await _load();
              },
            )
          : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Appointments that can be converted into a service entry.',
            style:
                TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _Stat('${_items.length}', 'Total')),
              const SizedBox(width: 8),
              Expanded(child: _Stat('${_count('Pending')}', 'Pending')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                  child: _Stat('${_count('Confirmed') + _count('In Progress')}',
                      'Confirmed')),
              const SizedBox(width: 8),
              Expanded(child: _Stat('${_count('Converted')}', 'Converted')),
            ],
          ),
          const SizedBox(height: 12),
          NexSearch(
            hint: 'Booking, customer or device',
            onChanged: (value) {
              setState(() => _query = value);
            },
          ),
          const SizedBox(height: 8),
          NexSelect(
            value: _branch,
            icon: NexIcons.storefrontOutlined,
            onTap: () => nexPick(
              context,
              title: 'Branch',
              options: _branchOptions,
              onPick: (value) => setState(() => _branch = value),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: NexSelect(
                  value: _status,
                  onTap: () => nexPick(
                    context,
                    title: 'Status',
                    options: const [
                      'All statuses',
                      'Pending',
                      'Confirmed',
                      'In Progress',
                      'Converted',
                      'Cancelled',
                      'Completed',
                    ],
                    onPick: (value) => setState(() => _status = value),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: NexSelect(
                  value: _priority,
                  onTap: () => nexPick(
                    context,
                    title: 'Priority',
                    options: const [
                      'All priorities',
                      'Low',
                      'Medium',
                      'High',
                      'Urgent'
                    ],
                    onPick: (value) => setState(() => _priority = value),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
                    if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w500))
          else ...[
            Text(
              visible.isEmpty ? 'No bookings match.' : '${visible.length} booking${visible.length == 1 ? '' : 's'}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final item in visible) ...[
              _BookingCard(
                item: item,
                onOpen: () async {
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute(
                        builder: (_) => BookingDetailPage(bookingId: item.id)),
                  );
                  if (mounted) await _load();
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return NexCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(label,
              style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.item, required this.onOpen});
  final ServiceBooking item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final tone = switch (item.status) {
      'Confirmed' || 'In Progress' => NexTone.blue,
      'Converted' || 'Completed' => NexTone.green,
      'Cancelled' => NexTone.red,
      _ => NexTone.amber,
    };
    return NexCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
                    Row(
            children: [
              Text(item.code, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const Spacer(),
              NexPill(item.status, tone: tone),
            ],
          ),
          const SizedBox(height: 6),
          Text(item.customer,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(item.phone,
              style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 6),
          Text(item.device,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(item.complaint, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 6),
          Text(item.schedule,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          Text('${item.branch} · ${item.priority}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class BookingDetailPage extends StatefulWidget {
  const BookingDetailPage({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<BookingDetailPage> createState() => _BookingDetailPageState();
}

class _BookingDetailPageState extends State<BookingDetailPage> {
  ServiceBookingRecord? _booking;
  var _loading = true;
  String? _error;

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
      final booking =
          await context.read<ErpRepository>().getBooking(widget.bookingId);
      if (!mounted) return;
      setState(() {
        _booking = booking;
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

  Future<void> _setStatus(String status) async {
    try {
      final updated = await context
          .read<ErpRepository>()
          .updateBooking(widget.bookingId, {'status': status});
      if (!mounted) return;
      setState(() => _booking = updated);
      nexToast(context, 'Status updated to ${updated.status}.');
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete booking'),
        content: const Text('Delete this appointment booking?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await context.read<ErpRepository>().deleteBooking(widget.bookingId);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    final booking = _booking;
    final canUpdate = user?.can(Perm.bookingUpdate) ?? false;
    final canDelete = user?.can(Perm.bookingDelete) ?? false;
    final canConvert = (user?.can(Perm.bookingUpdate) ?? false) &&
        (user?.can(Perm.entryCreate) ?? false);
    final converted = booking?.statusCode == 'CONVERTED_TO_INTAKE' ||
        booking?.statusCode == 'CONVERTED';
    return NexScaffold(
      title: booking?.code ?? 'Booking',
      onRefresh: _load,
      actions: [
        if (canDelete && booking?.statusCode == 'PENDING')
          IconButton(
            onPressed: _delete,
            icon: const Icon(NexIcons.deleteOutline),
          ),
      ],
      footer: booking == null
          ? null
          : converted
              ? NexButton(
                  'Open service entry',
                  onPressed: booking.intakeId.isEmpty
                      ? null
                      : () => nexOpenFull(context,
                          EntryOverviewPage(entryId: booking.intakeId)),
                )
              : canConvert &&
                      (booking.statusCode == 'PENDING' ||
                          booking.statusCode == 'CONFIRMED')
                  ? NexButton(
                      'Convert to Service Intake',
                      onPressed: () => nexOpenFull(
                        context,
                        NewEntryPage(
                          customer: booking.customer,
                          customerId: booking.customerId,
                          notes: booking.notes.isEmpty
                              ? booking.complaint
                              : booking.notes,
                          bookingId: booking.id,
                          branchId: booking.branchId,
                        ),
                      ),
                    )
                  : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Text(_error!,
                  style: const TextStyle(
                      color: AppColors.danger, fontWeight: FontWeight.w500))
              : booking == null
                  ? const Text('Booking not found.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NexCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                      child: Text(booking.customer,
                                          style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700))),
                                  NexPill(booking.status,
                                      tone: booking.status == 'Converted'
                                          ? NexTone.green
                                          : booking.status == 'Confirmed'
                                              ? NexTone.blue
                                              : NexTone.amber),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(booking.phone,
                                  style:
                                      const TextStyle(color: AppColors.muted)),
                              const Divider(),
                              _Line('Device', booking.device),
                              _Line('Complaint', booking.complaint),
                              _Line('Schedule', booking.schedule),
                              _Line('Branch', booking.branch),
                              _Line('Priority', booking.priority),
                              if (booking.notes.isNotEmpty)
                                _Line('Notes', booking.notes),
                            ],
                          ),
                        ),
                        if (canUpdate &&
                            booking.statusCode != 'CONVERTED_TO_INTAKE') ...[
                          const SizedBox(height: 10),
                          const NexLabel('Change booking status'),
                          NexSelect(
                            value: booking.status,
                            onTap: () => nexPick(
                              context,
                              title: 'Status',
                              options: const [
                                'Pending',
                                'Confirmed',
                                'In Progress',
                                'Cancelled',
                                'Completed'
                              ],
                              onPick: (value) {
                                final code = switch (value) {
                                  'Confirmed' => 'CONFIRMED',
                                  'In Progress' => 'IN_PROGRESS',
                                  'Cancelled' => 'CANCELLED',
                                  'Completed' => 'COMPLETED',
                                  _ => 'PENDING',
                                };
                                _setStatus(code);
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        const NexInfo(
                            'Converting a booking starts intake. The appointment is marked converted after the entry is saved.'),
                      ],
                    ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 92,
              child: Text(label,
                  style: const TextStyle(
                      color: AppColors.muted, fontWeight: FontWeight.w500))),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class NewBookingPage extends StatefulWidget {
  const NewBookingPage({super.key});

  @override
  State<NewBookingPage> createState() => _NewBookingPageState();
}

class _NewBookingPageState extends State<NewBookingPage> {
  final _notes = TextEditingController();
  final _complaint = TextEditingController();
  Customer? _customer;
  var _customerLabel = 'Search and select customer';
  var _deviceType = '';
  var _deviceTypeId = '';
  var _brand = '';
  var _brandId = '';
  var _model = '';
  var _modelId = '';
  final _selectedComplaints = <String>[];
  var _preferred = DateTime.now();
  var _timeSlot = '10:00 AM - 12:00 PM';
  var _branch = '';
  var _branchId = '';
  var _priority = 'Medium';
  var _saving = false;
  List<Branch> _branches = [];
  List<ServiceType> _types = [];
  List<({String id, String name})> _brands = [];
  List<DeviceModel> _models = [];
  List<({String id, String name})> _complaints = [];

  static const _slots = [
    '10:00 AM - 12:00 PM',
    '12:00 PM - 02:00 PM',
    '02:00 PM - 04:00 PM',
    '04:00 PM - 06:00 PM',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<ErpRepository>();
      final branches = await repo.branches();
      final types = await repo.serviceTypes();
      final brands = await repo.brandRecords();
      final models = await repo.models();
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _types = types;
        _brands = brands;
        _models = models;
        if (branches.isNotEmpty) {
          _branch = branches.first.name;
          _branchId = branches.first.id;
        }
        if (types.isNotEmpty) {
          _deviceType = types.first.name;
          _deviceTypeId = types.first.id;
          _complaints = [
            for (final name in types.first.complaintTemplates)
              (id: '', name: name),
          ];
        }
      });
      if (_deviceTypeId.isNotEmpty) await _loadComplaints(_deviceTypeId);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    }
  }

  Future<void> _loadComplaints(String typeId) async {
    try {
      final complaints =
          await context.read<ErpRepository>().typeComplaints(typeId);
      if (!mounted) return;
      if (complaints.isNotEmpty) {
        setState(() => _complaints = complaints);
        return;
      }
      final type = _types
          .cast<ServiceType?>()
          .firstWhere((item) => item?.id == typeId, orElse: () => null);
      setState(() {
        _complaints = [
          for (final name in type?.complaintTemplates ?? const <String>[])
            (id: '', name: name),
        ];
      });
    } catch (error) {
      if (!mounted) return;
      final type = _types
          .cast<ServiceType?>()
          .firstWhere((item) => item?.id == typeId, orElse: () => null);
      setState(() {
        _complaints = [
          for (final name in type?.complaintTemplates ?? const <String>[])
            (id: '', name: name),
        ];
      });
      if (_complaints.isEmpty) nexToast(context, '$error');
    }
  }

  Future<void> _pickCustomer() async {
    final query = TextEditingController();
    var results = <Customer>[];
    try {
      results = await context.read<ErpRepository>().searchCustomers('');
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: SizedBox(
                height: 420,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    const Text('Customer',
                        style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontWeight: FontWeight.w600, fontSize: 18)),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: query,
                        decoration:
                            const InputDecoration(hintText: 'Search customer'),
                        onChanged: (value) async {
                          try {
                            final rows = await sheetContext
                                .read<ErpRepository>()
                                .searchCustomers(value);
                            setSheet(() => results = rows);
                          } catch (_) {}
                        },
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final customer in results)
                            ListTile(
                              title: Text(customer.name),
                              subtitle: Text(customer.phone),
                              onTap: () =>
                                  Navigator.pop(sheetContext, customer),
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
      },
    );
    query.dispose();
    if (picked == null) return;
    setState(() {
      _customer = picked;
      _customerLabel = '${picked.name} · ${picked.phone}';
    });
  }

  @override
  void dispose() {
    _notes.dispose();
    _complaint.dispose();
    super.dispose();
  }

  Future<void> _onAddComplaint() async {
    if (_complaint.text.trim().isNotEmpty) {
      _addComplaint();
      return;
    }
    await _pickSavedComplaint();
  }

  Future<void> _pickSavedComplaint() async {
    if (_deviceTypeId.isEmpty) {
      nexToast(context, 'Choose a device type first.');
      return;
    }
    if (_complaints.isEmpty) await _loadComplaints(_deviceTypeId);
    if (!mounted) return;
    final options = [
      for (final item in _complaints)
        if (!_selectedComplaints
            .any((added) => added.toLowerCase() == item.name.toLowerCase()))
          item.name,
    ];
    if (options.isEmpty) {
      nexToast(context, 'No saved complaints. Type a new one.');
      return;
    }
    await nexPick(
      context,
      title: 'Complaint',
      options: options,
      onPick: (value) => _addComplaint(value),
    );
  }

  void _addComplaint([String? raw]) {
    final value = (raw ?? _complaint.text).trim();
    if (value.isEmpty) {
      nexToast(context, 'Enter a complaint.');
      return;
    }
    final exists = _selectedComplaints
        .any((item) => item.toLowerCase() == value.toLowerCase());
    setState(() {
      if (!exists) _selectedComplaints.add(value);
      _complaint.clear();
    });
  }

  List<String> get _pendingComplaints {
    final pending = _complaint.text.trim();
    return [
      ..._selectedComplaints,
      if (pending.isNotEmpty &&
          !_selectedComplaints
              .any((item) => item.toLowerCase() == pending.toLowerCase()))
        pending,
    ];
  }

  Future<void> _save() async {
    final complaints = _pendingComplaints;
    if (_customer == null ||
        _branchId.isEmpty ||
        _deviceTypeId.isEmpty ||
        _brandId.isEmpty ||
        _modelId.isEmpty ||
        complaints.isEmpty) {
      nexToast(context,
          'Customer, branch, device type, brand, model and complaint are required.');
      return;
    }
    setState(() => _saving = true);
    try {
      final created = await context.read<ErpRepository>().createBooking(
            customerId: _customer!.id,
            branchId: _branchId,
            preferredDate: _isoDate(_preferred),
            serviceTypeId: _deviceTypeId,
            brandId: _brandId,
            brand: _brand,
            modelId: _modelId,
            modelNo: _model,
            complaintIds: [
              for (final name in complaints)
                for (final saved in _complaints)
                  if (saved.name.toLowerCase() == name.toLowerCase()) saved.id,
            ],
            complaints: complaints,
            notes: _notes.text.trim(),
            priority: _priority.toUpperCase(),
            timeSlot: _timeSlot,
          );
      if (!mounted) return;
      nexToast(context, '${created.code} saved.');
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _isoDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final models = [
      for (final model in _models)
        if ((_deviceTypeId.isEmpty || model.serviceTypeId == _deviceTypeId) &&
            (_brandId.isEmpty ||
                model.brandId == _brandId ||
                model.brand == _brand))
          model,
    ];
    return NexScaffold(
      title: 'New booking',
      onRefresh: _load,
      footer: NexButton('Confirm Booking', onPressed: _saving ? null : _save),
      body: Column(
        children: [
          NexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NexLabel('Service Branch'),
                NexSelect(
                  value: _branch.isEmpty ? 'Select branch' : _branch,
                  icon: NexIcons.storefrontOutlined,
                  onTap: () => nexPick(
                    context,
                    title: 'Branch',
                    options: [for (final branch in _branches) branch.name],
                    onPick: (value) {
                      final branch = _branches.cast<Branch?>().firstWhere(
                          (item) => item?.name == value,
                          orElse: () => null);
                      setState(() {
                        _branch = value;
                        _branchId = branch?.id ?? '';
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const NexLabel('Customer *'),
                NexSelect(
                  value: _customerLabel,
                  icon: NexIcons.personOutline,
                  onTap: _pickCustomer,
                ),
                const SizedBox(height: 12),
                const NexLabel('Device Type'),
                NexSelect(
                  value:
                      _deviceType.isEmpty ? 'Select device type' : _deviceType,
                  onTap: () => nexPick(
                    context,
                    title: 'Device type',
                    options: [for (final type in _types) type.name],
                    onPick: (value) async {
                      final type = _types.cast<ServiceType?>().firstWhere(
                          (item) => item?.name == value,
                          orElse: () => null);
                      setState(() {
                        _deviceType = value;
                        _deviceTypeId = type?.id ?? '';
                        _model = '';
                        _modelId = '';
                        _selectedComplaints.clear();
                        _complaint.clear();
                        _complaints = [
                          for (final name
                              in type?.complaintTemplates ?? const <String>[])
                            (id: '', name: name),
                        ];
                      });
                      if (_deviceTypeId.isNotEmpty)
                        await _loadComplaints(_deviceTypeId);
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const NexLabel('Brand *'),
                NexSelect(
                  value: _brand.isEmpty ? 'Search brand' : _brand,
                  onTap: () => nexPick(
                    context,
                    title: 'Brand',
                    options: [for (final brand in _brands) brand.name],
                    onPick: (value) {
                      final brand = _brands
                          .cast<({String id, String name})?>()
                          .firstWhere((item) => item?.name == value,
                              orElse: () => null);
                      setState(() {
                        _brand = value;
                        _brandId = brand?.id ?? '';
                        _model = '';
                        _modelId = '';
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const NexLabel('Model *'),
                NexSelect(
                  value: _model.isEmpty ? 'Select model' : _model,
                  icon: NexIcons.devicesOutlined,
                  onTap: () => nexPick(
                    context,
                    title: 'Model',
                    options: models.isEmpty
                        ? const ['No models']
                        : [for (final model in models) model.name],
                    onPick: (value) {
                      final model = models.cast<DeviceModel?>().firstWhere(
                          (item) => item?.name == value,
                          orElse: () => null);
                      setState(() {
                        _model = model?.name ?? '';
                        _modelId = model?.id ?? '';
                        if ((model?.brandId ?? '').isNotEmpty) {
                          _brandId = model!.brandId;
                          _brand = model.brand;
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const NexLabel('Complaints *'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _complaint,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (value) => _addComplaint(value),
                        decoration: const InputDecoration(
                            hintText:
                                'Pick a saved complaint or type a new one + Enter'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: _onAddComplaint,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          backgroundColor: Colors.white,
                          side: const BorderSide(
                              color: AppColors.primary, width: 1.2),
                          minimumSize: const Size(0, 52),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: AppTheme.buttonShape,
                          textStyle: const TextStyle(fontFamily: AppTheme.fontFamily,
                              fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
                if (_selectedComplaints.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final item in _selectedComplaints)
                        InputChip(
                          label: Text(item),
                          onDeleted: () =>
                              setState(() => _selectedComplaints.remove(item)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                const NexLabel('Preferred Date'),
                NexSelect(
                  value: formatDate(_preferred),
                  icon: NexIcons.calendarTodayOutlined,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _preferred,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked == null) return;
                    setState(() => _preferred = picked);
                  },
                ),
                const SizedBox(height: 12),
                const NexLabel('Time Slot (optional)'),
                NexSelect(
                  value: _timeSlot,
                  onTap: () => nexPick(
                    context,
                    title: 'Time slot',
                    options: _slots,
                    onPick: (value) => setState(() => _timeSlot = value),
                  ),
                ),
                const SizedBox(height: 12),
                const NexLabel('Priority (optional)'),
                NexSelect(
                  value: _priority,
                  onTap: () => nexPick(
                    context,
                    title: 'Priority',
                    options: const ['Low', 'Medium', 'High', 'Urgent'],
                    onPick: (value) => setState(() => _priority = value),
                  ),
                ),
                const SizedBox(height: 12),
                const NexLabel('Internal Notes (optional)'),
                TextField(
                    controller: _notes,
                    maxLines: 2,
                    decoration: const InputDecoration(
                        hintText:
                            'Any special customer requests or delivery notes...')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
