import '../../../core/model/details.dart';
import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';

class BillingViewModel extends AppViewModel {
  BillingViewModel(this.repo, this.session) {
    repo.changes.addListener(_onStore);
    session.addListener(_onStore);
  }

  final ErpRepository repo;
  final SessionViewModel session;
  List<BillDetail> bills = [];
  String query = '';

  void _onStore() {
    if (!disposed) load(silent: true);
  }

  Future<void> load({bool silent = false}) async {
    final generation = nextGeneration();
    if (!silent) {
      loading = true;
      refresh();
    }
    try {
      bills = await repo.listBills(query: query, branchId: session.branchId);
      if (isStale(generation)) return;
      error = null;
    } catch (error) {
      if (isStale(generation)) return;
      this.error = error.toString();
    } finally {
      if (!isStale(generation)) {
        loading = false;
        refresh();
      }
    }
  }

  void search(String value) {
    query = value;
    load(silent: true);
  }

  Future<String?> collect(String billId, double amount) async {
    try {
      await repo.collectCash(
        billId: billId,
        amount: amount,
        clientRequestId: 'cash-$billId-${DateTime.now().microsecondsSinceEpoch}',
      );
      error = null;
      return null;
    } catch (error) {
      this.error = error.toString();
      refresh();
      return error.toString();
    }
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    session.removeListener(_onStore);
    super.dispose();
  }
}

class BillPreviewViewModel extends AppViewModel {
  BillPreviewViewModel(this.repo, this.entryId);

  final ErpRepository repo;
  final String entryId;
  BillPreview? preview;
  final Set<String> selected = {};
  double discount = 0;

  Future<void> load() async {
    loading = true;
    refresh();
    try {
      preview = await repo.previewBill(entryId, discount);
      selected
        ..clear()
        ..addAll(preview!.devices.where((device) => device.eligible).map((device) => device.deviceId));
      error = null;
    } catch (error) {
      this.error = error.toString();
    } finally {
      loading = false;
      refresh();
    }
  }

  Future<ServiceBill?> generate() async {
    busy = true;
    refresh();
    try {
      return await repo.generateBill(entryId, selected.toList(), discount);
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

class BillDetailViewModel extends AppViewModel {
  BillDetailViewModel(this.repo, this.billId, {this.code = ''}) {
    repo.changes.addListener(_onStore);
  }

  final ErpRepository repo;
  final String billId;
  final String code;
  BillDetail? detail;

  void _onStore() {
    if (!disposed) load(silent: true);
  }

  Future<void> load({bool silent = false}) async {
    final generation = nextGeneration();
    if (!silent) {
      loading = true;
      refresh();
    }
    try {
      final id = billId.trim();
      final needle = code.trim();
      BillDetail? loaded;
      if (id.isNotEmpty) {
        try {
          loaded = await repo.getBill(id);
        } catch (_) {
          loaded = null;
        }
      }
      if ((loaded == null || loaded.bill.id.isEmpty) && needle.isNotEmpty) {
        loaded = await repo.findBill(needle);
      }
      detail = loaded;
      if (loaded == null || loaded.bill.id.isEmpty) {
        error = 'This bill could not be found.';
        return;
      }
      if (loaded.bill.payments.isEmpty && loaded.bill.id.isNotEmpty) {
        try {
          loaded.bill.payments.addAll(await repo.billSettlements(loaded.bill.id));
        } catch (_) {}
      }
      if (isStale(generation)) return;
      error = null;
    } catch (error) {
      if (isStale(generation)) return;
      this.error = error.toString();
    } finally {
      if (!isStale(generation)) {
        loading = false;
        refresh();
      }
    }
  }

  Future<String?> collect(double amount) async {
    try {
      final id = (detail?.bill.id ?? billId).trim();
      await repo.collectCash(
        billId: id,
        amount: amount,
        clientRequestId: 'cash-$id-${DateTime.now().microsecondsSinceEpoch}',
      );
      return null;
    } catch (error) {
      this.error = error.toString();
      refresh();
      return error.toString();
    }
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    super.dispose();
  }
}
