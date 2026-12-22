import '../../../core/model/details.dart';
import '../../../core/model/drafts.dart';
import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class ReturnsViewModel extends AppViewModel {
  ReturnsViewModel(this.repo) {
    repo.changes.addListener(_onStore);
  }

  final ErpRepository repo;
  List<ServiceReturn> returns = [];
  List<ReturnEligibility> eligible = [];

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
      returns = await repo.listReturns();
      eligible = await repo.eligibleReturns();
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

  Future<ServiceReturn?> create(ReturnDraft draft) async {
    try {
      return await repo.createReturn(draft);
    } catch (error) {
      this.error = error.toString();
      refresh();
      return null;
    }
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    super.dispose();
  }
}
