import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class ApprovalsViewModel extends AppViewModel {
  ApprovalsViewModel(this.repo) {
    repo.changes.addListener(_onStore);
  }

  final ErpRepository repo;
  List<SpareRequest> spares = [];
  List<ComplaintRequest> complaints = [];
  List<PurchaseRequest> purchases = [];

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
      spares = await repo.spareRequests();
      complaints = await repo.complaintRequests();
      purchases = await repo.purchaseRequests();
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

  Future<String?> act(Future<void> Function() body) async {
    try {
      await body();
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
