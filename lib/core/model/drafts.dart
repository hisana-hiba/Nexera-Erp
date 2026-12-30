class CustomerDraft {
  String name = '';
  String phone = '';
  String email = '';
  String address = '';
  String gstin = '';
  String? customerTypeId;
  String? branchId;
  String creditType = 'CASH';
}

class PlannedSpareDraft {
  PlannedSpareDraft({
    required this.productId,
    required this.productName,
    this.quantity = 1,
    this.estimatedUnitPrice = 0,
  });

  final String productId;
  final String productName;
  int quantity;
  double estimatedUnitPrice;
}

class DeviceDraft {
  String? serviceTypeId;
  String? modelId;
  String description = '';
  final List<String> complaints = [];
  final List<String> accessories = [];
  final List<PlannedSpareDraft> plannedSpares = [];
  final Map<String, String> customFields = {};
  double estimate = 0;
  double? serviceAmount;
  double? spareAmount;
  bool inWarranty = false;
  String warrantyNote = '';
  String? technicianId;
  String? securityType;
  String securityValue = '';
}

class EntryDraft {
  String? customerId;
  String? branchId;
  String? bookingId;
  DateTime received = DateTime.now();
  DateTime? estimatedReady;
  String notes = '';
  final List<DeviceDraft> devices = [];
}

class ReturnComplaintDraft {
  ReturnComplaintDraft({
    required this.text,
    required this.warrantyStatus,
    this.originalComplaintId = '',
    this.complaintId = '',
  });

  final String text;
  final String warrantyStatus;
  final String originalComplaintId;
  final String complaintId;
}

class ReturnDraft {
  String? deviceId;
  String reason = '';
  final List<String> complaints = [];
  final List<ReturnComplaintDraft> complaintDrafts = [];
  bool underWarranty = false;
  String warrantyNote = '';
  String partName = '';
  int partQty = 0;
  String partCondition = 'Reusable';
  double? refund;
}
