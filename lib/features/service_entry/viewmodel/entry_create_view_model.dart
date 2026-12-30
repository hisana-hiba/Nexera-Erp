import '../../../core/model/drafts.dart';
import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class EntryCreateViewModel extends AppViewModel {
  EntryCreateViewModel(this.repo);

  final ErpRepository repo;
  final draft = EntryDraft();
  int step = 0;
  List<Branch> branches = [];
  List<ServiceType> types = [];
  List<DeviceModel> models = [];
  List<AppUser> technicians = [];
  Customer? customer;

  Future<void> load() async {
    loading = true;
    refresh();
    try {
      branches = await repo.branches();
      types = await repo.serviceTypes();
      models = await repo.models();
      technicians = await repo.technicians();
      if (branches.length == 1) draft.branchId = branches.first.id;
      error = null;
    } catch (error) {
      this.error = error.toString();
    } finally {
      loading = false;
      refresh();
    }
  }

  void selectCustomer(Customer value) {
    customer = value;
    draft.customerId = value.id;
    refresh();
  }

  void setBranch(String? id) {
    draft.branchId = id;
    refresh();
  }

  void setReceived(DateTime value) {
    draft.received = value;
    refresh();
  }

  void setReady(DateTime? value) {
    draft.estimatedReady = value;
    refresh();
  }

  void setNotes(String value) => draft.notes = value;

  void addDevice() {
    draft.devices.add(DeviceDraft());
    refresh();
  }

  void removeDevice(int index) {
    draft.devices.removeAt(index);
    refresh();
  }

  List<DeviceModel> modelsFor(String? typeId) {
    return models.where((model) => model.serviceTypeId == typeId).toList();
  }

  ServiceType? typeById(String? id) {
    for (final type in types) {
      if (type.id == id) return type;
    }
    return null;
  }

  String? validateStep() {
    if (step == 0 && customer == null) return 'Select a customer.';
    if (step == 1 && (draft.branchId ?? '').isEmpty) return 'Select a branch.';
    if (step == 2) {
      if (draft.devices.isEmpty) return 'Add at least one device.';
      for (final device in draft.devices) {
        if ((device.serviceTypeId ?? '').isEmpty || (device.modelId ?? '').isEmpty) {
          return 'Choose a type and model for every device.';
        }
        if (device.complaints.isEmpty) return 'Add a complaint for every device.';
        final type = typeById(device.serviceTypeId);
        for (final field in type?.customFields ?? const <CustomFieldDef>[]) {
          if (field.required && (device.customFields[field.key] ?? '').trim().isEmpty) {
            return '${field.label} is required.';
          }
        }
      }
    }
    return null;
  }

  List<AppUser> techniciansFor(String? typeId) {
    if ((typeId ?? '').isEmpty || (draft.branchId ?? '').isEmpty) return [];
    return technicians
        .where(
          (user) =>
              user.serviceTypeIds.contains(typeId) &&
              user.branchIds.contains(draft.branchId),
        )
        .toList();
  }

  Future<String?> save() async {
    busy = true;
    error = null;
    refresh();
    try {
      final entry = await repo.createEntry(draft);
      return entry.id;
    } catch (error) {
      this.error = error.toString();
      refresh();
      return null;
    } finally {
      busy = false;
      refresh();
    }
  }
}
