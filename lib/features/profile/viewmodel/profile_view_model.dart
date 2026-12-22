import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class ProfileViewModel extends AppViewModel {
  ProfileViewModel(this.repo);

  final ErpRepository repo;
  AppUser? profile;
  List<Branch> branches = [];

  Future<void> load() async {
    final generation = nextGeneration();
    loading = true;
    refresh();
    try {
      final user = await repo.me();
      final rows = await repo.branches();
      if (isStale(generation)) return;
      profile = user;
      branches = rows.where((branch) => user.branchIds.contains(branch.id)).toList();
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
}
