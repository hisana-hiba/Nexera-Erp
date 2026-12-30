import '../../../core/model/details.dart';
import '../../../core/model/entities.dart';
import '../../../core/mvvm/app_view_model.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';

class DeviceWorkViewModel extends AppViewModel {
  DeviceWorkViewModel(this.repo, this.session, this.deviceId) {
    repo.changes.addListener(_onStore);
  }

  final ErpRepository repo;
  final SessionViewModel session;
  final String deviceId;
  DeviceDetail? detail;
  List<AppUser> technicians = [];

  AppUser? get user => session.user;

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
      final value = await repo.getDevice(deviceId);
      final people = await repo.eligibleTechnicians(deviceId);
      if (value.device.stage == DeviceStage.qualityCheck) {
        try {
          final qc = await repo.qcChecklistData(deviceId);
          value.device.qcDraft
            ..clear()
            ..addAll(qc.checks);
        } catch (_) {}
      }
      if (isStale(generation)) return;
      detail = value;
      technicians = people;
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

  Future<bool> run(Future<void> Function() body) async {
    busy = true;
    error = null;
    refresh();
    try {
      await body();
      return true;
    } catch (error) {
      this.error = error.toString();
      return false;
    } finally {
      busy = false;
      if (!disposed) refresh();
    }
  }

  @override
  void dispose() {
    repo.changes.removeListener(_onStore);
    super.dispose();
  }
}
