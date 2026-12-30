import 'dart:async';

import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/model/collect_bill.dart';
import '../core/model/details.dart';
import '../core/model/entities.dart';
import '../core/repository/erp_repository.dart';
import '../core/theme/app_theme.dart';
import '../core/util/format.dart';
import 'cash_pages.dart';
import 'kit.dart';
import 'posted_bill_widgets.dart';
import 'service_pages.dart';

/// Collect & Bill panel matching the web delivery stage.
class CollectBillView extends StatefulWidget {
  const CollectBillView({
    super.key,
    required this.deviceId,
    this.entryId = '',
    this.serviceNo = '',
    this.title = '',
    this.customer = '',
    this.branch = '',
    this.showSummary = false,
    this.onChanged,
    this.reloadToken = 0,
  });

  final String deviceId;
  final String entryId;
  final String serviceNo;
  final String title;
  final String customer;
  final String branch;
  final bool showSummary;
  final Future<void> Function()? onChanged;
  final int reloadToken;

  @override
  State<CollectBillView> createState() => _CollectBillViewState();
}

class _CollectBillViewState extends State<CollectBillView> {
  final _serviceCharge = TextEditingController();
  final _discountValue = TextEditingController();
  final _loyaltyPercent = TextEditingController();
  final _collectAmount = TextEditingController();
  final _referenceNo = TextEditingController();
  final _narration = TextEditingController();
  final _spareRates = <String, TextEditingController>{};
  final _complaintPrices = <String, TextEditingController>{};

  Timer? _previewTimer;
  var _loading = true;
  var _acting = false;
  var _previewing = false;
  String? _error;
  String? _previewError;

  EntryDetail? _entry;
  DeviceContext? _context;
  BillingWork _work = BillingWork();
  ServiceBill? _bill;
  BillPreview? _preview;
  LoyaltyOffer _loyalty = const LoyaltyOffer();
  var _loyaltyLoading = false;
  List<ServiceCoupon> _coupons = [];
  var _couponsLoading = false;
  List<ActivityEvent> _activity = [];
  var _advanceRemaining = 0.0;
  List<({String id, String name})> _methods = [];
  String _methodId = '';

  var _chargeMode = 'SINGLE';
  String? _discountType;
  var _applyLoyalty = false;
  String? _couponId;
  var _warrantyManage = false;
  var _warrantyDirty = false;
  var _warrantySaving = false;
  var _diagnosticCharge = false;
  DateTime _paymentDate = DateTime.now();
  final _claims = <String, WarrantyClaim>{};
  final _returned = <String, bool>{};

  ServiceDevice? get _device => _context?.device;
  String get _deviceId {
    final loaded = (_device?.id ?? '').trim();
    if (loaded.isNotEmpty) return loaded;
    return widget.deviceId.trim();
  }

  String get _entryId => (_entry?.entry.id ?? widget.entryId).trim();
  String get _customerId => (_entry?.customer.id ?? '').trim();
  String get _branchId {
    final fromEntry = (_entry?.entry.branchId ?? '').trim();
    if (fromEntry.isNotEmpty) return fromEntry;
    return (_entry?.branch.id ?? '').trim();
  }

  String get _customerName {
    final loaded = (_entry?.customer.name ?? '').trim();
    if (loaded.isNotEmpty) return loaded;
    return widget.customer.trim();
  }

  List<DeviceComplaint> get _resolvedComplaints => [
    for (final complaint in _device?.complaints ?? const <DeviceComplaint>[])
      if (complaint.resolved && complaint.id.isNotEmpty) complaint,
  ];

  List<BillingSpare> get _spares => _work.spares;

  bool get _billed => _bill != null && !_bill!.fullyReversed;

  var _handedOver = false;

  bool get _delivered => _handedOver || _device?.stage == DeviceStage.completed;

  bool get _allowZeroBill => _device?.inWarranty ?? false;

  double get _partsTotal => roundMoney(
    _spares.fold<double>(0, (sum, spare) {
      final rate = _parse(_spareRates[spare.id]?.text) ?? spare.unitPrice;
      return sum + spare.quantity * rate;
    }),
  );

  double get _serviceTotal {
    if (_chargeMode == 'COMPLAINT' && _resolvedComplaints.isNotEmpty) {
      return roundMoney(
        _resolvedComplaints.fold<double>(
          0,
          (sum, complaint) =>
              sum + (_parse(_complaintPrices[complaint.id]?.text) ?? 0),
        ),
      );
    }
    return roundMoney(_parse(_serviceCharge.text) ?? 0);
  }

  double get _chargeTotal => roundMoney(_partsTotal + _serviceTotal);

  String get _discountApplyMode =>
      (_preview?.discountApplyMode ?? 'BOTH').toUpperCase();

  double get _eligibleDiscount {
    switch (_discountApplyMode) {
      case 'SPARES':
        return _partsTotal;
      case 'SERVICE':
        return _serviceTotal;
      default:
        return _chargeTotal;
    }
  }

  double get _discountAmount {
    final value = _parse(_discountValue.text) ?? 0;
    if (_discountType == 'PERCENT') {
      return roundMoney(
        (_eligibleDiscount * value / 100).clamp(0, _eligibleDiscount),
      );
    }
    if (_discountType == 'FLAT') {
      return roundMoney(value.clamp(0, _eligibleDiscount));
    }
    return 0;
  }

  ServiceCoupon? get _selectedCoupon {
    final id = _couponId;
    if (id == null || id.isEmpty) return null;
    for (final coupon in _coupons) {
      if (coupon.id == id) return coupon;
    }
    return null;
  }

  double get _loyaltyOrCouponDiscount {
    final coupon = _selectedCoupon;
    if (coupon != null) return coupon.discountAmount;
    if (!_applyLoyalty || !_loyalty.qualified) return 0;
    final percent = _parse(_loyaltyPercent.text) ?? 0;
    final capped = percent.clamp(0, _loyalty.maxRedemptionPercent);
    final raw = roundMoney(_chargeTotal * capped / 100);
    var value = raw;
    if (value > _loyalty.pointValue) value = _loyalty.pointValue;
    final serviceLeft = _serviceTotal - _discountAmount;
    if (value > serviceLeft) value = serviceLeft;
    if (value < 0) value = 0;
    return roundMoney(value);
  }

  bool get _percentInvalid {
    if (_discountType != 'PERCENT') return false;
    final value = _parse(_discountValue.text);
    return value == null || value < 0 || value > 100;
  }

  bool get _flatInvalid {
    if (_discountType != 'FLAT') return false;
    final value = _parse(_discountValue.text);
    return value == null || value < 0 || value > _eligibleDiscount + 0.001;
  }

  bool get _loyaltyInvalid {
    if (!_applyLoyalty || _selectedCoupon != null) return false;
    final percent = _parse(_loyaltyPercent.text) ?? 0;
    return percent <= 0 ||
        percent > _loyalty.maxRedemptionPercent ||
        _loyaltyOrCouponDiscount <= 0;
  }

  bool get _hasCharges => _allowZeroBill || _chargeTotal > 0;

  bool get _previewReady =>
      _hasCharges && !_percentInvalid && !_flatInvalid && !_loyaltyInvalid;

  String get _totalLabel {
    if (!_previewReady) return money(_chargeTotal);
    if (_previewing) return 'Calculating…';
    if (_previewError != null) return 'Unavailable';
    if (_preview != null) return money(_preview!.total);
    return 'Calculating…';
  }

  bool get _canGenerate {
    if (_acting || _billed) return false;
    if (!_hasCharges) return false;
    if (_percentInvalid || _flatInvalid || _loyaltyInvalid) return false;
    if (_previewing) return false;
    if (_previewError != null) return false;
    if (_preview == null) return false;
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant CollectBillView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deviceId != widget.deviceId ||
        oldWidget.entryId != widget.entryId ||
        oldWidget.reloadToken != widget.reloadToken) {
      if (oldWidget.deviceId != widget.deviceId) _handedOver = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _serviceCharge.dispose();
    _discountValue.dispose();
    _loyaltyPercent.dispose();
    _collectAmount.dispose();
    _referenceNo.dispose();
    _narration.dispose();
    for (final controller in _spareRates.values) {
      controller.dispose();
    }
    for (final controller in _complaintPrices.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ErpRepository>();
      final detail = await repo.resolveEntry(
        id: widget.entryId,
        serviceNo: widget.serviceNo,
      );
      DeviceContext? match;
      for (final item in detail.devices) {
        if (item.device.id == widget.deviceId) {
          match = item;
          break;
        }
      }
      match ??= detail.devices.isEmpty ? null : detail.devices.first;
      if (match == null) {
        throw 'This device is not on the job card.';
      }
      final entryId = detail.entry.id.isNotEmpty
          ? detail.entry.id
          : widget.entryId;
      var activity = <ActivityEvent>[];
      try {
        activity = await repo.itemActivity(match.device.id);
      } catch (_) {
        activity = [...detail.activities, ...match.device.activity];
      }
      applyCantRepairActivity(match.device, activity);
      try {
        final workflow = await repo.itemWorkflow(match.device.id);
        final status = workflow.status.toUpperCase();
        if (status.contains('CANT_REPAIR') ||
            status.contains('CANNOT_REPAIR')) {
          match.device.cantRepair = true;
        }
        // Collect & Bill uses stage type DELIVERY; that is still billable.
        if (deviceStatusClosed(workflow.status)) {
          match.device.stage = DeviceStage.completed;
        }
      } catch (_) {}
      if (entryId.isNotEmpty &&
          !match.device.cantRepair &&
          match.device.stage != DeviceStage.completed) {
        try {
          await repo.ensureBill(entryId);
        } catch (_) {}
      }
      final work = await repo.itemBillingWork(match.device.id);
      ServiceBill? bill;
      if (entryId.isNotEmpty) {
        try {
          for (final row in await repo.entryBills(entryId)) {
            if (row.fullyReversed) continue;
            if (_billHasDevice(row, match.device.id)) {
              bill = row.lines.isEmpty && row.id.isNotEmpty
                  ? (await repo.getBill(row.id)).bill
                  : row;
              break;
            }
          }
        } catch (_) {}
      }
      var remaining = 0.0;
      if (entryId.isNotEmpty) {
        try {
          remaining = (await repo.entryAdvances(entryId)).remaining;
        } catch (_) {}
      }
      if (!mounted) return;
      _bindWork(work, match.device);
      setState(() {
        _entry = detail;
        _context = match;
        _work = work;
        _bill = bill;
        _advanceRemaining = remaining;
        _activity = activity;
        _handedOver =
            _handedOver || match!.device.stage == DeviceStage.completed;
        _loading = false;
        _returned
          ..clear()
          ..addEntries([
            for (final item in match!.device.collectedAccessories)
              MapEntry(item.id, item.returned),
          ]);
      });
      if (bill != null) {
        _collectAmount.text = bill.outstanding > 0.009
            ? bill.outstanding.toStringAsFixed(2)
            : '';
        await _loadPaymentMethods();
      } else {
        await _refreshPreview();
        await _loadLoyalty();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _bindWork(BillingWork work, ServiceDevice device) {
    for (final spare in work.spares) {
      final controller = _spareRates.putIfAbsent(
        spare.id,
        () => TextEditingController(),
      );
      controller.text = _plain(spare.unitPrice);
    }
    final resolved = [
      for (final complaint in device.complaints)
        if (complaint.resolved && complaint.id.isNotEmpty) complaint,
    ];
    if (resolved.isNotEmpty) {
      _chargeMode = 'COMPLAINT';
    } else {
      _chargeMode = 'SINGLE';
    }
    for (final complaint in resolved) {
      final controller = _complaintPrices.putIfAbsent(
        complaint.id,
        () => TextEditingController(),
      );
      if (controller.text.trim().isEmpty) {
        controller.text = complaint.price > 0 ? _plain(complaint.price) : '';
      }
    }
    if (_serviceCharge.text.trim().isEmpty) {
      final estimate = device.estimate;
      if (estimate > 0) _serviceCharge.text = _plain(estimate);
    }
    _seedClaims(work, device);
  }

  void _seedClaims(BillingWork work, ServiceDevice device) {
    final saved = {
      for (final claim in work.warrantyClaims) claim.sourceId: claim,
    };
    final period = device.warrantyPeriodValue ?? 1;
    final unit = device.warrantyPeriodUnit.trim().isEmpty
        ? 'MONTH'
        : device.warrantyPeriodUnit.trim().toUpperCase();
    _claims.clear();
    for (final spare in work.spares) {
      final existing = saved[spare.id];
      _claims[spare.id] = WarrantyClaim(
        sourceId: spare.id,
        isWarrantyClaim: existing?.isWarrantyClaim ?? device.inWarranty,
        warrantyPeriodValue: existing?.warrantyPeriodValue ?? period,
        warrantyPeriodUnit: existing?.warrantyPeriodUnit ?? unit,
      );
    }
    for (final complaint in device.complaints) {
      if (!complaint.resolved || complaint.id.isEmpty) continue;
      final existing = saved[complaint.id];
      final fromIntake =
          device.inWarranty ||
          complaint.warrantyStatus == 'COVERED' ||
          complaint.warrantyStatus == 'MANUAL';
      _claims[complaint.id] = WarrantyClaim(
        sourceId: complaint.id,
        isWarrantyClaim: existing?.isWarrantyClaim ?? fromIntake,
        warrantyPeriodValue: existing?.warrantyPeriodValue ?? period,
        warrantyPeriodUnit: existing?.warrantyPeriodUnit ?? unit,
      );
    }
    final anyClaim = _claims.values.any((claim) => claim.isWarrantyClaim);
    final anyStatus = device.complaints.any(
      (complaint) =>
          complaint.warrantyStatus.isNotEmpty &&
          complaint.warrantyStatus != 'NONE',
    );
    _warrantyManage = anyClaim || anyStatus || device.inWarranty;
    _warrantyDirty = false;
  }

  Future<void> _loadLoyalty() async {
    if (_customerId.isEmpty || _branchId.isEmpty) return;
    setState(() => _loyaltyLoading = true);
    try {
      final repo = context.read<ErpRepository>();
      final offer = await repo.evaluateLoyalty(
        customerId: _customerId,
        branchId: _branchId,
      );
      if (!mounted) return;
      setState(() {
        _loyalty = offer;
        _loyaltyLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loyaltyLoading = false);
    }
    await _loadCoupons();
  }

  Future<void> _loadCoupons() async {
    if (_customerId.isEmpty) return;
    setState(() => _couponsLoading = true);
    try {
      final coupons = await context.read<ErpRepository>().customerCoupons(
        customerId: _customerId,
        branchId: _branchId,
        eligibleAmount: _chargeTotal,
      );
      if (!mounted) return;
      setState(() {
        _coupons = coupons;
        _couponsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _couponsLoading = false);
    }
  }

  Future<void> _loadPaymentMethods() async {
    try {
      final methods = await context.read<ErpRepository>().paymentMethods(
        branchId: _branchId,
      );
      if (!mounted) return;
      ({String id, String name})? cash;
      for (final method in methods) {
        if (method.name.toLowerCase().contains('cash')) {
          cash = method;
          break;
        }
      }
      cash ??= methods.isEmpty ? null : methods.first;
      setState(() {
        _methods = methods;
        _methodId = cash?.id ?? '';
      });
    } catch (_) {}
  }

  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(milliseconds: 350), () {
      _refreshPreview();
      _loadCoupons();
    });
  }

  Future<void> _refreshPreview() async {
    if (!mounted || _billed || _entryId.isEmpty || _deviceId.isEmpty) return;
    if (!_previewReady) {
      setState(() {
        _preview = null;
        _previewError = null;
        _previewing = false;
      });
      return;
    }
    setState(() {
      _previewing = true;
      _previewError = null;
    });
    try {
      final preview = await context.read<ErpRepository>().previewBill(
        _entryId,
        _parse(_discountValue.text) ?? 0,
        itemIds: [_deviceId],
        discountType: _discountType,
        serviceCharge: _chargeMode == 'SINGLE' || _resolvedComplaints.isEmpty
            ? _serviceTotal
            : null,
        spareRates: _spareRatePayload(),
        complaintPrices: _complaintPricePayload(),
        warrantyClaims: _warrantyPayload(),
        loyaltyProgramId: _loyaltyProgramId,
        loyaltyDiscountAmount: _loyaltyOrCouponDiscount > 0
            ? _loyaltyOrCouponDiscount
            : null,
        loyaltyCouponId: _couponId,
      );
      if (!mounted) return;
      _applyPreviewPrices(preview);
      setState(() {
        _preview = preview;
        _previewing = false;
        _previewError = null;
        if (preview.advanceAvailable > 0) {
          _advanceRemaining = preview.advanceAvailable;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _previewing = false;
        _previewError = '$error';
      });
    }
  }

  void _applyPreviewPrices(BillPreview preview) {
    var complaintSum = 0.0;
    for (final line in preview.lines) {
      if (line.kind == ChargeKind.part) continue;
      if (line.sourceId.isNotEmpty &&
          _complaintPrices.containsKey(line.sourceId) &&
          (_complaintPrices[line.sourceId]!.text.trim().isEmpty)) {
        _complaintPrices[line.sourceId]!.text = _plain(line.unitPrice);
      }
      if (line.sourceId.isNotEmpty &&
          _resolvedComplaints.any((item) => item.id == line.sourceId)) {
        complaintSum += line.unitPrice;
      } else if (line.sourceId.isEmpty) {
        complaintSum += line.unitPrice;
      }
    }
    if (_chargeMode == 'SINGLE' &&
        (_parse(_serviceCharge.text) ?? 0) <= 0 &&
        complaintSum > 0) {
      _serviceCharge.text = _plain(complaintSum);
    }
  }

  List<Map<String, dynamic>> _spareRatePayload() => [
    for (final spare in _spares)
      {
        'sourceId': spare.id,
        'unitPrice': roundMoney(
          _parse(_spareRates[spare.id]?.text) ?? spare.unitPrice,
        ),
      },
  ];

  List<Map<String, dynamic>> _complaintPricePayload() {
    if (_chargeMode != 'COMPLAINT' || _resolvedComplaints.isEmpty) {
      return const [];
    }
    return [
      for (final complaint in _resolvedComplaints)
        {
          'sourceId': complaint.id,
          'amount': roundMoney(
            _parse(_complaintPrices[complaint.id]?.text) ?? 0,
          ),
        },
    ];
  }

  List<Map<String, dynamic>> _warrantyPayload() => [
    for (final claim in _claims.values) claim.toJson(),
  ];

  String? get _loyaltyProgramId {
    if (_selectedCoupon != null) return null;
    if (!_applyLoyalty || _loyaltyOrCouponDiscount <= 0) return null;
    return _loyalty.programId.isEmpty ? null : _loyalty.programId;
  }

  Future<void> _generate() async {
    if (!_hasCharges) {
      nexToast(
        context,
        'Enter a service charge or add a spare before generating the bill',
      );
      return;
    }
    if (_percentInvalid) {
      nexToast(context, 'Discount percentage must be between 0% and 100%.');
      return;
    }
    if (_flatInvalid) {
      nexToast(
        context,
        'Discount amount cannot exceed the eligible charge total.',
      );
      return;
    }
    final coupon = _selectedCoupon;
    if (coupon != null && !coupon.eligible) {
      nexToast(
        context,
        coupon.ineligibilityReason.isEmpty
            ? 'This coupon is not eligible for the bill'
            : coupon.ineligibilityReason,
      );
      return;
    }
    if (_loyaltyInvalid) {
      nexToast(
        context,
        'Enter a valid loyalty percentage within the allowed maximum.',
      );
      return;
    }
    if (_previewing) {
      nexToast(context, 'Wait for the final bill total to finish calculating.');
      return;
    }
    if (_previewError != null || _preview == null) {
      nexToast(context, 'Could not calculate the final bill total. Try again.');
      return;
    }
    final credit = _preview!.credit;
    if (credit.needsCollection) {
      final covered = await collectRequiredAdvance(
        context,
        entryId: _entryId,
        customerName: _customerName.isEmpty ? 'Customer' : _customerName,
        invoiceAmount: _preview!.total,
        coveredAmount: (_preview!.total - credit.unpaid).clamp(
          0,
          _preview!.total,
        ),
        minPay: credit.minPay,
        reason: credit.reason,
      );
      if (!covered || !mounted) return;
      await _refreshPreview();
      if (!mounted) return;
      if (_preview?.credit.needsCollection ?? false) return;
    }
    setState(() => _acting = true);
    try {
      final repo = context.read<ErpRepository>();
      for (final spare in _spares) {
        final next = roundMoney(
          _parse(_spareRates[spare.id]?.text) ?? spare.unitPrice,
        );
        if ((next - spare.unitPrice).abs() > 0.001) {
          await repo.updateSpareRate(spare.id, next);
        }
      }
      if (_chargeMode == 'SINGLE' || _resolvedComplaints.isEmpty) {
        await repo.setServiceCharge(_deviceId, _serviceTotal);
      }
      final bill = await repo.generateBill(
        _entryId,
        [_deviceId],
        _parse(_discountValue.text) ?? 0,
        discountType: _discountType,
        serviceCharge: _chargeMode == 'SINGLE' || _resolvedComplaints.isEmpty
            ? _serviceTotal
            : null,
        spareRates: _spareRatePayload(),
        complaintPrices: _complaintPricePayload(),
        warrantyClaims: _warrantyPayload(),
        loyaltyProgramId: _loyaltyProgramId,
        loyaltyDiscountAmount: _loyaltyOrCouponDiscount > 0
            ? _loyaltyOrCouponDiscount
            : null,
        loyaltyCouponId: _couponId,
      );
      if (!mounted) return;
      nexToast(context, 'Bill ${bill.billNo} generated.');
      await widget.onChanged?.call();
      await _load();
    } catch (error) {
      if (!mounted) return;
      if (billNeedsFullPayment(error) && _preview != null) {
        final credit = _preview!.credit;
        final covered = await collectRequiredAdvance(
          context,
          entryId: _entryId,
          customerName: _customerName.isEmpty ? 'Customer' : _customerName,
          invoiceAmount: _preview!.total,
          coveredAmount: (_preview!.total - credit.unpaid).clamp(
            0,
            _preview!.total,
          ),
          minPay: credit.minPay > 0 ? credit.minPay : _preview!.total,
          reason: credit.reason,
        );
        if (covered && mounted) {
          setState(() => _acting = false);
          await _generate();
          return;
        }
      }
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _saveWarranty({bool turningOff = false}) async {
    if (!turningOff) {
      for (final claim in _claims.values) {
        if (claim.isWarrantyClaim &&
            ((claim.warrantyPeriodValue ?? 0) < 1 ||
                (claim.warrantyPeriodUnit ?? '').isEmpty)) {
          nexToast(
            context,
            'Set the warranty period for each selected warranty item',
          );
          return;
        }
      }
    }
    setState(() => _warrantySaving = true);
    try {
      await context.read<ErpRepository>().saveWarrantyClaims(_deviceId, [
        if (turningOff)
          for (final claim in _claims.values)
            WarrantyClaim(sourceId: claim.sourceId, isWarrantyClaim: false)
        else
          ..._claims.values,
      ]);
      if (!mounted) return;
      setState(() {
        _warrantyDirty = false;
        _warrantySaving = false;
      });
      nexToast(context, 'Warranty saved');
      _schedulePreview();
    } catch (error) {
      if (!mounted) return;
      setState(() => _warrantySaving = false);
      nexToast(context, '$error');
    }
  }

  Future<void> _manageSpares() async {
    if (_spares.isEmpty) return;
    final selected = <String, bool>{
      for (final spare in _spares) spare.id: false,
    };
    final qty = <String, TextEditingController>{
      for (final spare in _spares)
        spare.id: TextEditingController(text: _qty(spare.quantity)),
    };
    final notes = <String, TextEditingController>{
      for (final spare in _spares) spare.id: TextEditingController(),
    };
    final condition = <String, String>{};
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  16 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Manage issued spares',
                        style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Good parts return to sellable stock. Damaged parts are recorded separately and charged to damage loss.',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      for (final spare in _spares) ...[
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: selected[spare.id] ?? false,
                          title: Text(spare.productName),
                          subtitle: Text('Issued ${_qty(spare.quantity)}'),
                          onChanged: (value) => setSheet(
                            () => selected[spare.id] = value ?? false,
                          ),
                        ),
                        if (selected[spare.id] == true) ...[
                          TextField(
                            controller: qty[spare.id],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Quantity',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: condition[spare.id],
                            decoration: const InputDecoration(
                              labelText: 'Condition',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'GOOD',
                                child: Text('Good — restock'),
                              ),
                              DropdownMenuItem(
                                value: 'DAMAGED',
                                child: Text('Damaged'),
                              ),
                            ],
                            onChanged: (value) => setSheet(
                              () => condition[spare.id] = value ?? '',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: notes[spare.id],
                            maxLength: 500,
                            decoration: InputDecoration(
                              labelText: condition[spare.id] == 'DAMAGED'
                                  ? 'Damage reason (required)'
                                  : 'Note (optional)',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                      NexButton(
                        'Remove selected spares',
                        onPressed: () => Navigator.pop(sheetContext, true),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    final lines = <Map<String, dynamic>>[];
    if (confirmed == true) {
      if (!selected.values.any((value) => value) && mounted) {
        nexToast(context, 'Select at least one spare to remove.');
      }
      for (final spare in _spares) {
        if (selected[spare.id] != true) continue;
        final amount = double.tryParse(qty[spare.id]!.text.trim()) ?? 0;
        final kind = (condition[spare.id] ?? '').trim();
        final note = notes[spare.id]!.text.trim();
        if (kind.isEmpty) {
          if (mounted) {
            nexToast(
              context,
              'Choose Good restock or Damaged for ${spare.productName}.',
            );
          }
          lines.clear();
          break;
        }
        if (amount <= 0 || amount > spare.quantity + 0.0001) {
          if (mounted) {
            nexToast(
              context,
              'Enter a valid quantity for ${spare.productName}.',
            );
          }
          lines.clear();
          break;
        }
        if (kind == 'DAMAGED' && note.isEmpty) {
          if (mounted) {
            nexToast(context, 'Add a damage reason for ${spare.productName}.');
          }
          lines.clear();
          break;
        }
        lines.add({
          'spareId': spare.id,
          'quantity': amount,
          'condition': kind,
          if (note.isNotEmpty) 'note': note,
        });
      }
    }
    for (final controller in [...qty.values, ...notes.values]) {
      controller.dispose();
    }
    if (confirmed != true || lines.isEmpty || !mounted) return;
    setState(() => _acting = true);
    try {
      await context.read<ErpRepository>().returnUnusedSpares(_deviceId, lines);
      if (!mounted) return;
      nexToast(context, 'Spare disposition saved');
      await widget.onChanged?.call();
      await _load();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  bool _alreadyClosed(Object error) =>
      '$error'.toLowerCase().contains('no longer being worked on');

  Future<void> _markDelivered() async {
    _device?.stage = DeviceStage.completed;
    _handedOver = true;
    await widget.onChanged?.call();
    await _load();
  }

  Future<void> _toggleReturned(CollectedAccessory item, bool value) async {
    if (_delivered) return;
    setState(() => _returned[item.id] = value);
    try {
      await context.read<ErpRepository>().setCollectedReturned(item.id, value);
    } catch (error) {
      if (!mounted) return;
      setState(() => _returned[item.id] = item.returned);
      if (_alreadyClosed(error)) {
        nexToast(context, 'Device already handed over.');
        await _markDelivered();
        return;
      }
      nexToast(context, '$error');
    }
  }

  List<CollectedAccessory> get _pendingReturns => [
    for (final item
        in _device?.collectedAccessories ?? const <CollectedAccessory>[])
      if (!(_returned[item.id] ?? item.returned)) item,
  ];

  Future<void> _completeCollection() async {
    final bill = _bill;
    if (bill == null) return;
    final due = bill.outstanding;
    final amount = _parse(_collectAmount.text) ?? due;
    if (due > 0.009) {
      if (amount <= 0) {
        nexToast(context, 'Enter the amount to collect.');
        return;
      }
      if (amount > due + 0.001) {
        nexToast(context, 'Amount cannot exceed the balance due.');
        return;
      }
    }
    var reason = '';
    if (_pendingReturns.isNotEmpty && due > 0.009) {
      final recorded = await _askReturnReason();
      if (recorded == null) return;
      reason = recorded;
    }
    if (!mounted) return;
    setState(() => _acting = true);
    try {
      final repo = context.read<ErpRepository>();
      if (due > 0.009) {
        await repo.collectCash(
          billId: bill.id,
          amount: amount,
          clientRequestId: DateTime.now().millisecondsSinceEpoch.toString(),
          paymentMethodId: _methodId,
          returnExceptionReason: reason,
          referenceNo: _referenceNo.text,
          narration: _narration.text,
          paymentDate:
              '${_paymentDate.year.toString().padLeft(4, '0')}-${_paymentDate.month.toString().padLeft(2, '0')}-${_paymentDate.day.toString().padLeft(2, '0')}',
        );
      }
      final remainingDue = due - (due > 0.009 ? amount : 0);
      if (!mounted) return;
      nexToast(
        context,
        remainingDue <= 0.009 ? 'Collection complete.' : 'Payment collected.',
      );
      await widget.onChanged?.call();
      await _load();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<String?> _askReturnReason() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Collect with pending return'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Some collected items are not marked as returned. Record the reason before collecting payment.',
              ),
              const SizedBox(height: 8),
              for (final item in _pendingReturns)
                Text(
                  '• ${item.name}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Reason for collecting before all items are returned...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) return;
                Navigator.pop(dialogContext, text);
              },
              child: const Text('Collect payment'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    return result;
  }

  Future<void> _startDiagnosticCharge() async {
    setState(() => _acting = true);
    try {
      if (_entryId.isNotEmpty) {
        try {
          await context.read<ErpRepository>().ensureBill(_entryId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _diagnosticCharge = true);
      await _refreshPreview();
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _handoverUnrepaired() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hand over unrepaired device?'),
        content: const Text(
          'This returns the device to the customer with no bill and marks it delivered. The job card closes once all its devices are done. This can’t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hand over'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _acting = true);
    try {
      await context.read<ErpRepository>().handoverUnrepaired(_deviceId);
      if (!mounted) return;
      nexToast(context, 'Device handed over.');
      await widget.onChanged?.call();
      await _load();
    } catch (error) {
      if (!mounted) return;
      nexToast(context, '$error');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _chooseCoupon() async {
    await _loadCoupons();
    if (!mounted) return;
    final available = [
      for (final coupon in _coupons)
        if (coupon.status.toUpperCase() == 'AVAILABLE') coupon,
    ];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose a service coupon',
                  style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                if (_couponsLoading)
                  const Text('Loading coupons…')
                else if (available.isEmpty)
                  const Text(
                    'This customer has no claimed service coupons.',
                    style: TextStyle(color: AppColors.muted),
                  )
                else
                  for (final coupon in available)
                    ListTile(
                      enabled: coupon.eligible,
                      title: Text(coupon.name),
                      subtitle: Text(
                        coupon.eligible
                            ? 'Minimum bill ${money(coupon.minimumBillAmount)}'
                            : (coupon.ineligibilityReason.isEmpty
                                  ? 'Not eligible for this bill'
                                  : coupon.ineligibilityReason),
                      ),
                      trailing: Text(
                        '−${money(coupon.discountAmount)}',
                        style: const TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: coupon.eligible
                          ? () => Navigator.pop(sheetContext, coupon.id)
                          : null,
                    ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _couponId = chosen;
      _applyLoyalty = false;
    });
    _schedulePreview();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return NexCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _error!,
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            NexButton('Retry', outline: true, onPressed: _load),
          ],
        ),
      );
    }

    final cantRepair = _device?.cantRepair ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 8),
        if (cantRepair && !_delivered && !_diagnosticCharge && !_billed) ...[
          _cantRepairCard(),
        ] else if (_delivered && !_billed) ...[
          _handedOverNoBill(),
        ] else if (_billed) ...[
          PostedBillCard(bill: _bill!),
          const SizedBox(height: 10),
          WarrantyDetailsCard(bill: _bill!),
          const SizedBox(height: 10),
          _collectedItemsCard(),
          const SizedBox(height: 10),
          _paymentCard(),
        ] else ...[
          if (cantRepair && _diagnosticCharge) ...[
            NexInfo(
              'Enter the diagnostic/inspection charge below, then generate the bill.',
              tone: NexTone.amber,
            ),
            const SizedBox(height: 8),
            NexButton(
              'Cancel diagnostic charge',
              outline: true,
              onPressed: () => setState(() => _diagnosticCharge = false),
            ),
            const SizedBox(height: 10),
          ],
          _generateCard(),
          const SizedBox(height: 8),
          _partsCard(),
          const SizedBox(height: 8),
          _serviceCard(),
          const SizedBox(height: 8),
          _totalsCard(),
          const SizedBox(height: 8),
          _warrantyCard(),
          const SizedBox(height: 8),
          _generateBar(),
        ],
        if (widget.showSummary) ...[
          const SizedBox(height: 10),
          _summaryCard(),
          const SizedBox(height: 10),
          _activityCard(),
        ],
      ],
    );
  }

  Widget _header() {
    return const NexCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexIconBadge(NexIcons.paymentsOutlined, tone: NexTone.amber),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collect & Bill',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 2),
                Text(
                  'Prepare handover, collect payment and close this device\'s billing.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cantRepairCard() {
    return NexCard(
      flow: true,
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Could not be repaired',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Return the device to the customer. No bill is needed — hand it over to finish the job and close the card.',
            style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 12),
          NexButton(
            'Hand over to customer',
            onPressed: _acting ? null : _handoverUnrepaired,
          ),
          const SizedBox(height: 8),
          NexButton(
            'Charge a diagnostic fee instead',
            outline: true,
            onPressed: _acting ? null : _startDiagnosticCharge,
          ),
        ],
      ),
    );
  }

  Widget _handedOverNoBill() {
    return Column(
      children: [
        NexCard(
          flow: true,
          shadow: true,
          child: Row(
            children: [
              const Icon(
                NexIcons.checkCircleOutline,
                size: 18,
                color: AppColors.success,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Handed over to the customer — no bill.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const NexCard(
          flow: true,
          shadow: true,
          child: Column(
            children: [
              Icon(
                NexIcons.inventory2Outlined,
                size: 28,
                color: AppColors.muted,
              ),
              SizedBox(height: 8),
              Text(
                'No bill',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'This device has no bill yet.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _generateCard() {
    final estimate = (_device?.estimate ?? 0) + (_device?.spareEstimate ?? 0);
    return NexCard(
      flow: true,
      shadow: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Generate bill',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'Set the parts and service charges, apply any warranty, then generate the customer\'s bill.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (estimate > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Estimate ${money(estimate)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _partsCard() {
    return NexCard(flow: true, child: _partsSection());
  }

  Widget _serviceCard() {
    return NexCard(flow: true, child: _serviceSection());
  }

  Widget _totalsCard() {
    return NexCard(flow: true, child: _totalsSection());
  }

  Widget _partsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Parts ',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    TextSpan(
                      text: '(spare charges)',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_spares.isNotEmpty)
              TextButton(
                onPressed: _acting ? null : _manageSpares,
                child: const Text('Manage spares'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: const Row(
                  children: [
                    Expanded(flex: 4, child: Text('ITEM', style: _head)),
                    Expanded(
                      child: Text(
                        'QTY',
                        textAlign: TextAlign.right,
                        style: _head,
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'RATE',
                        textAlign: TextAlign.right,
                        style: _head,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'TOTAL',
                        textAlign: TextAlign.right,
                        style: _head,
                      ),
                    ),
                  ],
                ),
              ),
              if (_spares.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No parts for this device.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ),
                )
              else
                for (final spare in _spares) _spareRow(spare),
            ],
          ),
        ),
      ],
    );
  }

  Widget _spareRow(BillingSpare spare) {
    final rate = _parse(_spareRates[spare.id]?.text) ?? spare.unitPrice;
    final total = roundMoney(spare.quantity * rate);
    final tax = _spareTax(spare, total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  spare.productName,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              Expanded(
                child: Text(_qty(spare.quantity), textAlign: TextAlign.right),
              ),
              Expanded(
                flex: 3,
                child: _moneyField(
                  _spareRates.putIfAbsent(spare.id, TextEditingController.new),
                  onChanged: (_) {
                    setState(() {});
                    _schedulePreview();
                  },
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  money(total),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (tax > 0.0001)
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Tax ${money(tax)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  double _spareTax(BillingSpare spare, double lineTotal) {
    final preview = _preview;
    if (preview == null) return 0;
    for (final line in preview.lines) {
      if (line.kind == ChargeKind.part && line.sourceId == spare.id) {
        if (line.taxableAmount > 0.0001) {
          return roundMoney(line.taxAmount * (lineTotal / line.taxableAmount));
        }
        return line.taxAmount;
      }
    }
    return 0;
  }

  Widget _serviceSection() {
    final showToggle = _resolvedComplaints.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 360;
            final title = const Text(
              'Service charge',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            );
            final toggle = showToggle
                ? Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _modeChip('By complaint', 'COMPLAINT'),
                      _modeChip('Single charge', 'SINGLE'),
                    ],
                  )
                : const Text(
                    'Single charge',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  );
            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 8),
                  toggle,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: title),
                toggle,
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              if (_chargeMode == 'COMPLAINT' && _resolvedComplaints.isNotEmpty)
                for (final complaint in _resolvedComplaints)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(complaint.title)),
                        SizedBox(
                          width: 120,
                          child: _moneyField(
                            _complaintPrices.putIfAbsent(
                              complaint.id,
                              TextEditingController.new,
                            ),
                            onChanged: (_) {
                              setState(() {});
                              _schedulePreview();
                            },
                          ),
                        ),
                      ],
                    ),
                  )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          (_device?.estimate ?? 0) > 0
                              ? 'One charge for the whole device (estimate ${money(_device!.estimate)})'
                              : 'One charge for the whole device',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: _moneyField(
                          _serviceCharge,
                          onChanged: (_) {
                            setState(() {});
                            _schedulePreview();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              if (_chargeMode == 'COMPLAINT' && _resolvedComplaints.isNotEmpty)
                Container(
                  width: double.infinity,
                  color: AppColors.bg,
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Service total',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        money(_serviceTotal),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _modeChip(String label, String value) {
    final on = _chargeMode == value;
    return InkWell(
      onTap: () {
        setState(() => _chargeMode = value);
        _schedulePreview();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: on ? AppColors.soft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? AppColors.primary : AppColors.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: on ? AppColors.primary : AppColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _totalsSection() {
    final applyLabel = switch (_discountApplyMode) {
      'SPARES' => 'spare parts',
      'SERVICE' => 'service charges',
      _ => 'spare parts and service charges',
    };
    final eligibleCoupons = [
      for (final coupon in _coupons)
        if (coupon.status.toUpperCase() == 'AVAILABLE' && coupon.eligible)
          coupon,
    ];
    final tax = _preview?.taxAmount ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bill totals',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 8),
          _pair('Parts', money(_partsTotal)),
          _pair('Service', money(_serviceTotal)),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Discount applies to $applyLabel (${money(_eligibleDiscount)} eligible)',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Discount',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
              DropdownButton<String?>(
                value: _discountType,
                hint: const Text('None'),
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: null, child: Text('None')),
                  DropdownMenuItem(value: 'FLAT', child: Text('Flat ₹')),
                  DropdownMenuItem(value: 'PERCENT', child: Text('Percent %')),
                ],
                onChanged: (value) {
                  setState(() {
                    _discountType = value;
                    if (value == null) _discountValue.clear();
                  });
                  _schedulePreview();
                },
              ),
              if (_discountType != null)
                SizedBox(
                  width: 80,
                  child: _moneyField(
                    _discountValue,
                    prefix: _discountType == 'PERCENT' ? '%' : '₹',
                    onChanged: (_) {
                      setState(() {});
                      _schedulePreview();
                    },
                  ),
                ),
            ],
          ),
          if (_percentInvalid || _flatInvalid)
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _percentInvalid
                    ? 'Discount percentage must be between 0% and 100%.'
                    : 'Discount amount cannot exceed the eligible charge total.',
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ),
          if (_loyaltyLoading)
            const Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Checking loyalty…',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            )
          else if (_loyalty.qualified && _loyalty.programId.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Loyalty · ${money(_loyalty.pointValue)} available · max ${_loyalty.maxRedemptionPercent.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Checkbox(
                        value: _applyLoyalty,
                        onChanged: (value) {
                          setState(() {
                            _applyLoyalty = value ?? false;
                            if (_applyLoyalty) {
                              _couponId = null;
                              if ((_parse(_loyaltyPercent.text) ?? 0) <= 0) {
                                _loyaltyPercent.text = _plain(
                                  _loyalty.maxRedemptionPercent,
                                );
                              }
                            }
                          });
                          _schedulePreview();
                        },
                      ),
                      const Text('Apply'),
                    ],
                  ),
                  if (_applyLoyalty)
                    Row(
                      children: [
                        const Spacer(),
                        SizedBox(
                          width: 90,
                          child: _moneyField(
                            _loyaltyPercent,
                            prefix: '%',
                            onChanged: (_) {
                              setState(() {});
                              _schedulePreview();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '− ${money(_loyaltyOrCouponDiscount)}',
                          style: const TextStyle(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          if (eligibleCoupons.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.violetSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Coupons · ${eligibleCoupons.length} available',
                          style: const TextStyle(
                            color: AppColors.violet,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _chooseCoupon,
                        child: Text(
                          _selectedCoupon == null
                              ? 'Choose coupon'
                              : 'Change coupon',
                        ),
                      ),
                    ],
                  ),
                  if (_selectedCoupon != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_selectedCoupon!.name} · −${money(_selectedCoupon!.discountAmount)}',
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() => _couponId = null);
                            _schedulePreview();
                          },
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          if (tax > 0.0001) _pair('Tax', money(tax)),
          if (_discountAmount > 0)
            _pair('Discount applied', '− ${money(_discountAmount)}'),
          if (_loyaltyOrCouponDiscount > 0)
            _pair(
              _selectedCoupon != null ? 'Coupon discount' : 'Loyalty discount',
              '− ${money(_loyaltyOrCouponDiscount)}',
            ),
          const Divider(),
          _pair('Total', _totalLabel, strong: true),
          if (_advanceRemaining > 0.009)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Advance available',
                      style: TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    money(_advanceRemaining),
                    style: const TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          if (tax > 0.0001)
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Final tax is confirmed on the posted bill.',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _toggleWarrantyManage(bool on) async {
    setState(() => _warrantyManage = on);
    if (!on) {
      for (final claim in _claims.values) {
        claim.isWarrantyClaim = false;
      }
      await _saveWarranty(turningOff: true);
    } else {
      setState(() => _warrantyDirty = true);
    }
  }

  Widget _warrantyCard() {
    return NexCard(
      flow: true,
      shadow: true,
      color: AppColors.soft,
      borderColor: AppColors.primaryLine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.soft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  NexIcons.verifiedOutlined,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Warranty / return coverage',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Cover a product or complaint on this bill',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _warrantyManage ? AppColors.soft : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(
                    color: _warrantyManage
                        ? AppColors.primaryLine
                        : AppColors.line,
                  ),
                ),
                child: InkWell(
                  onTap: _warrantySaving
                      ? null
                      : () => _toggleWarrantyManage(!_warrantyManage),
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 10, 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IgnorePointer(
                          child: Checkbox(
                            value: _warrantyManage,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: _warrantySaving ? null : (_) {},
                          ),
                        ),
                        Text(
                          'Manage',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: _warrantyManage
                                ? AppColors.primary
                                : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!_warrantyManage) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primaryLine),
              ),
              child: const Text.rich(
                TextSpan(
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                  children: [
                    TextSpan(text: 'No warranty on this bill. Tick '),
                    TextSpan(
                      text: 'Manage',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: ' to cover a product or complaint.'),
                  ],
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            for (final spare in _spares)
              _warrantyRow(
                kind: 'Product',
                title: spare.productName,
                sourceId: spare.id,
              ),
            for (final complaint in _resolvedComplaints)
              _warrantyRow(
                kind: 'Complaint',
                title: complaint.title,
                sourceId: complaint.id,
                status: complaint.warrantyStatus,
              ),
            if (_spares.isEmpty && _resolvedComplaints.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primaryLine),
                ),
                child: const Text(
                  'No products or resolved complaints to cover.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: !_warrantyDirty || _warrantySaving
                    ? null
                    : () => _saveWarranty(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: _warrantyDirty
                      ? AppColors.primary
                      : AppColors.successSoft,
                  foregroundColor: _warrantyDirty
                      ? Colors.white
                      : AppColors.success,
                  disabledBackgroundColor: _warrantyDirty
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : AppColors.successSoft,
                  disabledForegroundColor: _warrantyDirty
                      ? Colors.white
                      : AppColors.success,
                  shape: AppTheme.buttonShape,
                  textStyle: const TextStyle(fontFamily: AppTheme.fontFamily,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                child: Text(
                  _warrantyDirty ? 'Save warranty' : 'Warranty saved',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _warrantyRow({
    required String kind,
    required String title,
    required String sourceId,
    String status = '',
  }) {
    final claim = _claims[sourceId];
    final on = claim?.isWarrantyClaim ?? false;
    final value = claim?.warrantyPeriodValue ?? 1;
    final unit = (claim?.warrantyPeriodUnit ?? 'MONTH').toUpperCase();
    final until = warrantyUntil(DateTime.now(), value, unit);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: on ? AppColors.primaryLine : AppColors.line,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NexPill(
                  kind,
                  tone: kind == 'Product' ? NexTone.blue : NexTone.amber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                Checkbox(
                  value: on,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (checked) {
                    setState(() {
                      _claims[sourceId] = WarrantyClaim(
                        sourceId: sourceId,
                        isWarrantyClaim: checked ?? false,
                        warrantyPeriodValue: value,
                        warrantyPeriodUnit: unit,
                      );
                      _warrantyDirty = true;
                    });
                  },
                ),
              ],
            ),
            if (status.isNotEmpty && status != 'NONE')
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 6),
                child: Text(
                  status == 'COVERED' || status == 'MANUAL'
                      ? 'From intake'
                      : status.replaceAll('_', ' '),
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              )
            else
              const SizedBox(height: 6),
            Opacity(
              opacity: on ? 1 : 0.55,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: TextFormField(
                        key: ValueKey('warranty-$sourceId-$on'),
                        enabled: on,
                        initialValue: '$value',
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.field,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.line),
                          ),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.line),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.4,
                            ),
                          ),
                        ),
                        onChanged: (text) {
                          final next = int.tryParse(text) ?? 1;
                          setState(() {
                            _claims[sourceId] = WarrantyClaim(
                              sourceId: sourceId,
                              isWarrantyClaim: true,
                              warrantyPeriodValue: next < 1 ? 1 : next,
                              warrantyPeriodUnit: unit,
                            );
                            _warrantyDirty = true;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.only(left: 10, right: 4),
                      decoration: BoxDecoration(
                        color: AppColors.field,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.field),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: ['DAY', 'WEEK', 'MONTH', 'YEAR'].contains(unit)
                              ? unit
                              : 'MONTH',
                          isDense: true,
                          borderRadius: BorderRadius.circular(14),
                          style: TextStyle(
                            color: on ? AppColors.ink : AppColors.muted,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          onChanged: !on
                              ? null
                              : (next) {
                                  if (next == null) return;
                                  setState(() {
                                    _claims[sourceId] = WarrantyClaim(
                                      sourceId: sourceId,
                                      isWarrantyClaim: true,
                                      warrantyPeriodValue: value,
                                      warrantyPeriodUnit: next,
                                    );
                                    _warrantyDirty = true;
                                  });
                                },
                          items: const [
                            DropdownMenuItem(value: 'DAY', child: Text('Day')),
                            DropdownMenuItem(
                              value: 'WEEK',
                              child: Text('Week'),
                            ),
                            DropdownMenuItem(
                              value: 'MONTH',
                              child: Text('Month'),
                            ),
                            DropdownMenuItem(
                              value: 'YEAR',
                              child: Text('Year'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Until',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          formatDate(until),
                          style: TextStyle(
                            color: on ? AppColors.ink : AppColors.muted,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _generateBar() {
    return NexCard(
      flow: true,
      shadow: true,
      child: Column(
        children: [
          Row(
            children: [
              const Text('Total', style: TextStyle(color: AppColors.muted)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _totalLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          NexButton(
            _acting || _previewing ? 'Working…' : 'Generate bill',
            onPressed: _canGenerate ? _generate : null,
          ),
        ],
      ),
    );
  }

  Widget _collectedItemsCard() {
    final items = _device?.collectedAccessories ?? const <CollectedAccessory>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return NexCard(
      flow: true,
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Collected items to return',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              NexPill(
                '${items.where((item) => _returned[item.id] ?? item.returned).length}/${items.length} returned',
                tone:
                    items.isNotEmpty &&
                        items.every(
                          (item) => _returned[item.id] ?? item.returned,
                        )
                    ? NexTone.green
                    : NexTone.amber,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _delivered
                ? 'Accessories recorded for this handover'
                : 'Confirm accessories handed back to customer',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Text(
              'No accessories were collected with this device.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            )
          else
            for (final item in items)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _returned[item.id] ?? item.returned,
                title: Text(
                  item.note.isEmpty ? item.name : '${item.name} (${item.note})',
                ),
                subtitle: const Text('Returned'),
                onChanged: _delivered
                    ? null
                    : (value) => _toggleReturned(item, value ?? false),
              ),
        ],
      ),
    );
  }

  Widget _paymentCard() {
    final bill = _bill!;
    final due = bill.outstanding;
    return NexCard(
      flow: true,
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Collect payment',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _pair('Invoice total', money(bill.total)),
          if (bill.refundTotal > 0) ...[
            _pair('Refund', '− ${money(bill.refundTotal)}'),
          ],
          if (bill.advanceApplied > 0)
            _pair('Paid in advance applied', '− ${money(bill.advanceApplied)}'),
          if ((bill.apiPaid ?? 0) > 0)
            _pair('Paid', '− ${money(bill.apiPaid!)}'),
          _pair('Balance due', money(due), strong: true),
          if (due > 0.009) ...[
            const SizedBox(height: 10),
            if (_methods.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(_methodId),
                initialValue: _methodId.isEmpty ? null : _methodId,
                decoration: const InputDecoration(
                  labelText: 'Payment method',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final method in _methods)
                    DropdownMenuItem(
                      value: method.id,
                      child: Text(method.name),
                    ),
                ],
                onChanged: (value) => setState(() => _methodId = value ?? ''),
              ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Billing and payment date'),
              subtitle: Text(formatDate(_paymentDate)),
              trailing: const Icon(NexIcons.calendarTodayOutlined, size: 18),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _paymentDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked == null || !mounted) return;
                setState(() => _paymentDate = picked);
              },
            ),
            TextField(
              controller: _referenceNo,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Reference number',
                hintText: 'Cheque / UPI / transaction reference',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _narration,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Narration',
                hintText: 'Narration (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            _moneyField(_collectAmount, onChanged: (_) => setState(() {})),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(
                  () => _collectAmount.text = due.toStringAsFixed(2),
                ),
                child: const Text('Full'),
              ),
            ),
            NexButton(
              _acting
                  ? 'Working…'
                  : ((_parse(_collectAmount.text) ?? due) + 0.001 < due
                        ? 'Collect ${money(_parse(_collectAmount.text) ?? 0)}'
                        : 'Complete collection'),
              onPressed: _acting ? null : _completeCollection,
            ),
            const SizedBox(height: 8),
            NexButton(
              'Print bill',
              outline: true,
              onPressed: () => nexOpenFull(
                context,
                EntryPrintPage(entryId: _entryId, code: widget.serviceNo),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            const NexInfo(
              'Collected',
              tone: NexTone.green,
              icon: NexIcons.checkCircleOutline,
            ),
            const SizedBox(height: 8),
            NexButton(
              'Print bill',
              outline: true,
              onPressed: () => nexOpenFull(
                context,
                EntryPrintPage(entryId: _entryId, code: widget.serviceNo),
              ),
            ),
            const SizedBox(height: 8),
            if (_delivered)
              const NexInfo(
                'Device handed over.',
                tone: NexTone.green,
                icon: NexIcons.checkCircleOutline,
              )
            else
              NexButton(
                'Hand over device',
                onPressed: _acting
                    ? null
                    : () async {
                        setState(() => _acting = true);
                        try {
                          await context.read<ErpRepository>().completeHandover(
                            _deviceId,
                          );
                          if (!mounted) return;
                          nexToast(context, 'Device handed over.');
                          await _markDelivered();
                        } catch (error) {
                          if (!mounted) return;
                          if (_alreadyClosed(error)) {
                            nexToast(context, 'Device already handed over.');
                            await _markDelivered();
                            return;
                          }
                          nexToast(context, '$error');
                        } finally {
                          if (mounted) setState(() => _acting = false);
                        }
                      },
              ),
          ],
        ],
      ),
    );
  }

  Widget _summaryCard() {
    final summary =
        _context?.jobSummary ??
        JobSummary(
          deviceLabel: widget.title,
          technicianName: _context?.technicianName ?? '',
          serviceEstimate: _device?.estimate ?? 0,
          partsEstimate: _device?.spareEstimate ?? 0,
          rackName: _context?.rackName ?? '',
          warrantyService: _device?.inWarranty ?? false,
        );
    return NexCard(
      flow: true,
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Job summary',
            style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontWeight: FontWeight.w600, fontSize: 18),
          ),
          const SizedBox(height: 8),
          _pair('Device', summary.deviceName),
          _pair('Technician', summary.technicianLabel),
          if (summary.hasEstimates) ...[
            _pair('Service estimate', money(summary.serviceEstimate)),
            _pair('Parts estimate', money(summary.partsEstimate)),
            _pair(
              'Device estimate',
              money(summary.deviceEstimate),
              strong: true,
            ),
          ],
          if (summary.rackName.trim().isNotEmpty)
            _pair('Rack', summary.rackName.trim()),
          if (summary.warrantyService) _pair('Warranty service', 'Yes'),
        ],
      ),
    );
  }

  Widget _activityCard() {
    final events = [..._activity]..sort((a, b) => b.at.compareTo(a.at));
    return SizedBox(
      width: double.infinity,
      child: NexCard(
        flow: true,
        shadow: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Activity',
              style: TextStyle(fontFamily: AppTheme.displayFont, fontFeatures: AppTheme.lining, fontWeight: FontWeight.w600, fontSize: 18),
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              const Text(
                'No activity recorded.',
                style: TextStyle(color: AppColors.muted),
              )
            else
              for (final event in events) ...[
                Text(
                  event.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${event.actor} · ${formatDate(event.at)}${event.detail.isEmpty ? '' : '\n${event.detail}'}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  Widget _pair(String label, String value, {bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: strong ? AppColors.ink : AppColors.muted,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _moneyField(
    TextEditingController controller, {
    required ValueChanged<String> onChanged,
    String prefix = '₹',
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      textAlign: TextAlign.right,
      decoration: InputDecoration(
        isDense: true,
        prefixText: prefix == '%' ? null : prefix,
        suffixText: prefix == '%' ? '%' : null,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      onChanged: onChanged,
    );
  }

  bool _billHasDevice(ServiceBill bill, String deviceId) {
    if (bill.lines.any((line) => line.itemId == deviceId)) return true;
    if (bill.deviceIds.contains(deviceId)) return true;
    final unlabeled =
        bill.deviceIds.isEmpty &&
        bill.lines.every((line) => line.itemId.isEmpty);
    return unlabeled;
  }

  double? _parse(String? text) {
    final value = (text ?? '').trim();
    if (value.isEmpty) return null;
    return double.tryParse(value);
  }

  String _plain(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
  }

  String _qty(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
  }
}

const _head = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  color: AppColors.muted,
  letterSpacing: 0.3,
);
