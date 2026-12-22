import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class NotificationsViewModel extends AppViewModel {
  NotificationsViewModel(this.repo) {
    repo.changes.addListener(_onStore);
  }

  final ErpRepository repo;
  List<AppNotification> items = [];

  int get unread => items.where((item) => item.unread).length;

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
      final rows = await repo.notifications();
      if (isStale(generation)) return;
      items = rows;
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

  Future<void> markAll() async {
    await repo.markAllRead();
  }

  Future<void> open(AppNotification note) async {
    if (note.unread) await repo.markRead(note.id);
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    super.dispose();
  }
}
