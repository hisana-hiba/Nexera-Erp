import 'package:flutter/foundation.dart';

class AppViewModel extends ChangeNotifier {
  bool disposed = false;
  bool loading = true;
  bool busy = false;
  String? error;

  int _generation = 0;

  int nextGeneration() => ++_generation;

  bool isStale(int generation) => disposed || generation != _generation;

  void refresh() {
    if (!disposed) notifyListeners();
  }

  void clearError() {
    error = null;
    refresh();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
