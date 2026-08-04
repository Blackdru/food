import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../models/food.dart';
import '../services/ai_service.dart';
import '../services/database_helper.dart';
import 'admob_provider.dart';
import 'usage_provider.dart';

class FoodProvider with ChangeNotifier {
  List<Food> _foods = [];
  bool _isLoading = false;
  String? _error;
  final AIService _aiService = AIService();
  final DatabaseHelper _databaseHelper = DatabaseHelper();
  AdMobProvider? _admobProvider;
  UsageProvider? _usageProvider;

  List<Food> get foods => _foods;

  bool get isLoading => _isLoading;

  String? get error => _error;

  // Set AdMob provider reference
  void setAdMobProvider(AdMobProvider admobProvider) {
    _admobProvider = admobProvider;
  }

  // Set Usage provider reference
  void setUsageProvider(UsageProvider usageProvider) {
    _usageProvider = usageProvider;
  }

  // Copy image to app's local directory
  Future<String> _copyImageToLocalStorage(File imageFile, String foodId) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final imagesDir = Directory(path.join(appDir.path, 'food_images'));

      // Create images directory if it doesn't exist
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }

      // Generate unique filename
      final fileName =
          '${foodId}_${DateTime.now().millisecondsSinceEpoch}${path.extension(imageFile.path)}';
      final localPath = path.join(imagesDir.path, fileName);

      // Copy file to local storage
      await imageFile.copy(localPath);

      return localPath;
    } catch (e) {
      // If copy fails, return original path
      return imageFile.path;
    }
  }

  // Initialize storage
  Future<void> initialize() async {
    try {
      await loadFoods();
    } catch (e) {
      // Handle error silently - loadFoods will set error if needed
    }
  }

  // Load foods from SQLite database
  Future<void> loadFoods() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _foods = await _databaseHelper.getAllFoods();
      _error = null;
    } catch (e) {
      _error = 'Failed to load foods: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Analyze food image
  Future<void> analyzeFoodImage(
    File imageFile, {
    String language = 'en',
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Analyze image using AI API directly in one request
      Map<String, dynamic> analysisResult = await _aiService
          .analyzeFoodImage(imageFile, language: language)
          .timeout(const Duration(seconds: 30));

      // Check if image is identified as food
      bool isFood = analysisResult['is_food'] ?? true;
      if (!isFood) {
        _error = 'NOT_FOOD_IMAGE';
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Validate the response
      if (analysisResult['food_name'] == null ||
          analysisResult['food_name'].toString().trim().isEmpty) {
        final errorMessage = _aiService.getLocalizedErrorMessage(
          'invalid_request',
          language,
        );
        throw Exception(errorMessage);
      }

      // Store image locally
      String imagePath = await _copyImageToLocalStorage(
        imageFile,
        analysisResult['id'] ??
            DateTime.now().millisecondsSinceEpoch.toString(),
      );

      // Create Food object
      Food newFood = Food.fromJson({
        ...analysisResult,
        'image_path': imagePath,
      });

      // Save to SQLite database
      await _databaseHelper.insertFood(newFood);

      _foods.insert(0, newFood);

      // Record scan in usage tracking
      await _usageProvider?.recordScan();

      // If food detected and user is not pro, show interstitial ad before showing food data
      if (_admobProvider != null && _admobProvider!.shouldShowAds) {
        final Completer<void> adCompleter = Completer<void>();
        _admobProvider!.showFoodResultInterstitial(onComplete: () {
          if (!adCompleter.isCompleted) adCompleter.complete();
        });
        await adCompleter.future;
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (e is TimeoutException) {
        _error = _aiService.getLocalizedErrorMessage(
          'connection_timeout',
          language,
        );
      } else {
        _error = _aiService.getLocalizedErrorMessage(
          'network_error_generic',
          language,
          {'message': e.toString()},
        );
      }
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Delete food
  Future<void> deleteFood(String foodId) async {
    try {
      await _databaseHelper.deleteFood(foodId);
      _foods.removeWhere((food) => food.id == foodId);
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  // Clear all foods
  Future<void> clearAllFoods() async {
    try {
      await _databaseHelper.deleteAllFoods();
      _foods.clear();
      notifyListeners();
    } catch (e) {
      // Handle error silently
    }
  }

  // Helper method to get today's date
  DateTime get _today => DateTime.now();

  // Helper method to check if food is from today
  bool _isToday(Food food) {
    return food.analyzedAt.day == _today.day &&
        food.analyzedAt.month == _today.month &&
        food.analyzedAt.year == _today.year;
  }

  // Helper method to get today's foods
  List<Food> get _todayFoods => _foods.where(_isToday).toList();

  // Get total calories for today
  Future<double> getTodayCalories() async {
    try {
      return await _databaseHelper.getTotalCaloriesForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get total protein for today
  Future<double> getTodayProtein() async {
    try {
      return await _databaseHelper.getTotalProteinForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get total carbs for today
  Future<double> getTodayCarbs() async {
    try {
      return await _databaseHelper.getTotalCarbsForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get total fat for today
  Future<double> getTodayFat() async {
    try {
      return await _databaseHelper.getTotalFatForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get total fiber for today
  Future<double> getTodayFiber() async {
    try {
      return await _databaseHelper.getTotalFiberForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get total sugar for today
  Future<double> getTodaySugar() async {
    try {
      return await _databaseHelper.getTotalSugarForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get average health score for today
  Future<double> getTodayHealthScore() async {
    try {
      return await _databaseHelper.getAverageHealthScoreForDate(_today);
    } catch (e) {
      return 0.0;
    }
  }

  // Get today's foods only
  Future<List<Food>> getTodayFoods() async {
    try {
      return await _databaseHelper.getFoodsForDate(_today);
    } catch (e) {
      return [];
    }
  }

  // Generic method to get today's nutrition value
  double _getTodayNutritionValue(double Function(Food) getter) {
    return _todayFoods.fold(0.0, (sum, food) => sum + getter(food));
  }

  // Get total calories for today (synchronous)
  double getTodayCaloriesSync() =>
      _getTodayNutritionValue((food) => food.calories);

  // Get total protein for today (synchronous)
  double getTodayProteinSync() =>
      _getTodayNutritionValue((food) => food.protein);

  // Get total carbs for today (synchronous)
  double getTodayCarbsSync() => _getTodayNutritionValue((food) => food.carbs);

  // Get total fat for today (synchronous)
  double getTodayFatSync() => _getTodayNutritionValue((food) => food.fat);

  // Get total fiber for today (synchronous)
  double getTodayFiberSync() => _getTodayNutritionValue((food) => food.fiber);

  // Get total sugar for today (synchronous)
  double getTodaySugarSync() => _getTodayNutritionValue((food) => food.sugar);

  // Get average health score for today (synchronous)
  double getTodayHealthScoreSync() {
    if (_todayFoods.isEmpty) return 0.0;
    double totalScore = _todayFoods.fold(
      0.0,
      (sum, food) => sum + food.healthScore,
    );
    return totalScore / _todayFoods.length;
  }

  // Get today's foods only (synchronous)
  List<Food> getTodayFoodsSync() => _todayFoods;

  // Clear error manually
  void clearError() {
    _error = null;
    notifyListeners();
  }

  // Reset to initial state
  void reset() {
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  // Dispose method to close database
  @override
  void dispose() {
    _databaseHelper.close();
    super.dispose();
  }
}
