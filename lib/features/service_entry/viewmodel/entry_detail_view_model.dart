import '../../../core/model/details.dart';
import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class EntryDetailViewModel extends AppViewModel {
  EntryDetailViewModel(this.repo, this.entryId) {
    repo.changes.addListener(_onStore);
  }

  final ErpRepository repo;
  final String entryId;
  EntryDetail? detail;
  StickerConfig? sticker;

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
      final value = await repo.resolveEntry(id: entryId);
      final stickers = await repo.sticker();
      if (isStale(generation)) return;
      detail = value;
      sticker = stickers;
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

  Future<String?> cancel(String reason) async {
    try {
      await repo.cancelEntry(entryId, reason);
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
