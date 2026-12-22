import '../../../core/model/drafts.dart';
import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class CustomersViewModel extends AppViewModel {
  CustomersViewModel(this.repo);

  final ErpRepository repo;
  List<Customer> customers = [];
  String query = '';

  Future<void> load() async {
    final generation = nextGeneration();
    loading = true;
    refresh();
    try {
      customers = await repo.searchCustomers(query);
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

  Future<void> search(String value) async {
    query = value;
    await load();
  }

  Future<Customer?> create(CustomerDraft draft) async {
    busy = true;
    error = null;
    refresh();
    try {
      final customer = await repo.createCustomer(draft);
      await load();
      return customer;
    } catch (error) {
      this.error = error.toString();
      return null;
    } finally {
      busy = false;
      refresh();
    }
  }
}
