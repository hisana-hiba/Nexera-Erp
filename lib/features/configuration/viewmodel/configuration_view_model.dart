import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';

class ConfigurationViewModel extends AppViewModel {
  ConfigurationViewModel(this.repo);

  final ErpRepository repo;
  List<DeviceModel> models = [];
  List<ServiceType> types = [];
  List<ServicePrice> prices = [];
  List<StorageRack> racks = [];
  List<Branch> branches = [];
  NumberConfig? numbering;
  StickerConfig? sticker;
  LedgerConfig? ledgers;

  Future<void> load() async {
    loading = true;
    refresh();
    try {
      models = await repo.models();
      types = await repo.serviceTypes();
      prices = await repo.prices();
      racks = await repo.racks();
      branches = await repo.branches();
      numbering = await repo.numbering();
      sticker = await repo.sticker();
      ledgers = await repo.ledgers();
      error = null;
    } catch (error) {
      this.error = error.toString();
    } finally {
      loading = false;
      refresh();
    }
  }

  Future<bool> save(Future<void> Function() body) async {
    try {
      await body();
      await load();
      return true;
    } catch (error) {
      this.error = error.toString();
      refresh();
      return false;
    }
  }

  String modelName(String id) {
    for (final model in models) {
      if (model.id == id) return model.name;
    }
    return 'Model';
  }

  String typeName(String id) {
    for (final type in types) {
      if (type.id == id) return type.name;
    }
    return 'Type';
  }

  String branchName(String id) {
    for (final branch in branches) {
      if (branch.id == id) return branch.name;
    }
    return 'Branch';
  }
}
