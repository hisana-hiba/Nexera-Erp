import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../model/work_bucket.dart';

class DashboardViewModel extends AppViewModel {
  DashboardViewModel(this.repo, this.session) {
    repo.changes.addListener(_onStore);
    session.addListener(_onStore);
  }

  final ErpRepository repo;
  final SessionViewModel session;
  WorkBucket bucket = WorkBucket.incoming;
  Map<String, int> counts = {};
  List<WorkItem> items = [];
  int unassigned = 0;
  String query = '';
  bool _choseBucket = false;

  List<WorkItem> get visible {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return items;
    return items.where((item) => item.searchText.contains(needle)).toList();
  }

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
      final snapshot = await repo.workQueue(
        bucket: bucket.apiValue,
        branchId: session.branchId,
      );
      if (isStale(generation)) return;
      counts = snapshot.counts;
      items = snapshot.items;
      unassigned = snapshot.unassigned;
      error = null;
      if (!_choseBucket &&
          bucket == WorkBucket.incoming &&
          items.isEmpty &&
          (counts[WorkBucket.active.apiValue] ?? 0) > 0) {
        _choseBucket = true;
        bucket = WorkBucket.active;
        await load(silent: true);
        return;
      }
      _choseBucket = true;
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

  void select(WorkBucket value) {
    _choseBucket = true;
    bucket = value;
    query = '';
    load();
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    session.removeListener(_onStore);
    super.dispose();
  }
}
