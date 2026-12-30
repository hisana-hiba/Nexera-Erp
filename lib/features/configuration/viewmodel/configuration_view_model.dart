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
      branches = await repo.branches();
      try {
        models = await repo.models(includeInactive: true);
      } catch (_) {
        models = [];
      }
      try {
        types = await repo.serviceTypes();
      } catch (_) {
        types = [];
      }
      try {
        prices = await repo.prices();
      } catch (_) {
        prices = [];
      }
      try {
        racks = await repo.racks();
      } catch (_) {
        racks = [];
      }
      try {
        numbering = await repo.numbering();
      } catch (_) {
        numbering = null;
      }
      try {
        sticker = await repo.sticker();
      } catch (_) {
        sticker = null;
      }
      try {
        ledgers = await repo.ledgers(
          branchId: branches.isEmpty ? null : branches.first.id,
        );
      } catch (_) {
        ledgers = null;
      }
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
