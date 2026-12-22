import '../../../core/model/details.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';

class EntriesViewModel extends AppViewModel {
  EntriesViewModel(this.repo, this.session) {
    repo.changes.addListener(_onStore);
    session.addListener(_onStore);
  }

  final ErpRepository repo;
  final SessionViewModel session;
  List<EntrySummary> entries = [];
  String status = 'all';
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
      entries = await repo.listEntries(
        query: query,
        status: status,
        branchId: session.branchId,
      );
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

  void setStatus(String value) {
    status = value;
    load();
  }

  void search(String value) {
    query = value;
    load(silent: true);
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    session.removeListener(_onStore);
    super.dispose();
  }
}
