import 'package:flutter/foundation.dart';
import 'package:mediapp/ui/navigation/page_index.dart';

class BottomNavBarProvider with ChangeNotifier {
  PageIndex _currentIndex = PageIndex.inicio;
  bool _showRegister = false;

  PageIndex get currentIndex => _currentIndex;
  bool get showRegister => _showRegister;

  set currentIndex(PageIndex index) {
    _currentIndex = index;
    notifyListeners();
  }

  void showLoginScreen() {
    _showRegister = false;
    notifyListeners();
  }

  void showRegisterScreen() {
    _showRegister = true;
    notifyListeners();
  }
}