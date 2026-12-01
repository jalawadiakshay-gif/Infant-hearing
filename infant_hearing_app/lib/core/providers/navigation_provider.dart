import 'package:flutter/material.dart';

class NavigationProvider extends ChangeNotifier {
  int _currentIndex = 0;

  int get currentIndex => _currentIndex;

  void setIndex(int index) {
    _currentIndex = index;
    notifyListeners();
  }

  /// Silent reset (no rebuild) used when a new session starts.
  void reset() {
    _currentIndex = 0;
  }
}
