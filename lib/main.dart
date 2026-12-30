import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/nexera_app.dart';
import 'core/session/session_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final sessionStore = await SecureSessionStore.open(preferences: preferences);
  runApp(buildApp(sessionStore: sessionStore));
}
