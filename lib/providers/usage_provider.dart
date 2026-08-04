import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tracks monthly scan/plan usage and pro status.
/// Replaces the old CoinProvider, SubscriptionProvider, and trial system.
class UsageProvider with ChangeNotifier {
  // --- Usage limits ---
  static const int _freeMaxScans = 10;
  static const int _freeMaxPlans = 3;
  static const int _proMaxScans = 100;
  static const int _proMaxPlans = 25;

  // --- State ---
  bool _isPro = false;
  int _scansThisMonth = 0;
  int _plansThisMonth = 0;
  String _currentMonth = ''; // "YYYY-MM"

  // --- Getters ---
  bool get isPro => _isPro;
  int get scansThisMonth => _scansThisMonth;
  int get plansThisMonth => _plansThisMonth;

  int get maxScans => _isPro ? _proMaxScans : _freeMaxScans;
  int get maxPlans => _isPro ? _proMaxPlans : _freeMaxPlans;

  int get remainingScans => (maxScans - _scansThisMonth).clamp(0, maxScans);
  int get remainingPlans => (maxPlans - _plansThisMonth).clamp(0, maxPlans);

  bool get canScan => _scansThisMonth < maxScans;
  bool get canGeneratePlan => _plansThisMonth < maxPlans;

  UsageProvider() {
    _initialize();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _isPro = prefs.getBool('is_pro') ?? false;
    _scansThisMonth = prefs.getInt('scans_this_month') ?? 0;
    _plansThisMonth = prefs.getInt('plans_this_month') ?? 0;
    _currentMonth = prefs.getString('current_month') ?? '';

    _checkMonthReset();
    notifyListeners();
  }

  /// Auto-resets counters when a new month begins.
  void _checkMonthReset() {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    if (_currentMonth != monthKey) {
      _scansThisMonth = 0;
      _plansThisMonth = 0;
      _currentMonth = monthKey;
      _persist();
    }
  }

  /// Records a completed food scan.
  Future<void> recordScan() async {
    _checkMonthReset();
    _scansThisMonth++;
    await _persist();
    notifyListeners();
  }

  /// Records a completed meal plan generation.
  Future<void> recordPlanGeneration() async {
    _checkMonthReset();
    _plansThisMonth++;
    await _persist();
    notifyListeners();
  }

  /// Upgrades the user to Pro.
  /// In the future, call this after a successful in-app purchase.
  Future<void> upgradeToPro() async {
    _isPro = true;
    await _persist();
    notifyListeners();
  }

  /// Downgrades back to free (e.g., for testing or subscription expiry).
  Future<void> downgradeToFree() async {
    _isPro = false;
    await _persist();
    notifyListeners();
  }

  /// Persists all state to SharedPreferences.
  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_pro', _isPro);
    await prefs.setInt('scans_this_month', _scansThisMonth);
    await prefs.setInt('plans_this_month', _plansThisMonth);
    await prefs.setString('current_month', _currentMonth);
  }
}
