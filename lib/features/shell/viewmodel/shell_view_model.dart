import 'package:flutter/foundation.dart';

import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../model/shell_tab.dart';

class ShellViewModel extends ChangeNotifier {
  ShellViewModel(this._repository, SessionViewModel _) {
    _repository.changes.addListener(notifyListeners);
    refreshUnread();
  }

  final ErpRepository _repository;

  ShellTab tab = ShellTab.home;
  int unread = 0;

  Future<void> refreshUnread() async {
    unread = await _repository.unreadCount();
    notifyListeners();
  }

  void select(ShellTab value) {
    if (tab == value) return;
    tab = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _repository.changes.removeListener(notifyListeners);
    super.dispose();
  }
}
