import 'package:flutter/foundation.dart';

import '../../../core/session/session_view_model.dart';
import '../model/login_state.dart';

class LoginViewModel extends ChangeNotifier {
  LoginViewModel(this._session);

  final SessionViewModel _session;
  final state = LoginState();

  void setEmail(String value) {
    state.email = value;
    state.error = null;
    notifyListeners();
  }

  void setPassword(String value) {
    state.password = value;
    state.error = null;
    notifyListeners();
  }

  void toggleObscure() {
    state.obscure = !state.obscure;
    notifyListeners();
  }

  String? _validate() {
    final email = state.email.trim();
    if (email.isEmpty) return 'Email is required.';
    if (!email.contains('@') || !email.contains('.')) return 'Enter a valid email.';
    if (state.password.isEmpty) return 'Password is required.';
    return null;
  }

  Future<void> submit() async {
    final validation = _validate();
    if (validation != null) {
      state.error = validation;
      notifyListeners();
      return;
    }
    state.submitting = true;
    state.error = null;
    notifyListeners();
    final failure = await _session.signIn(state.email, state.password);
    state.submitting = false;
    state.error = failure;
    notifyListeners();
  }
}
