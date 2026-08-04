import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/food.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'calories.db');
    return await openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE foods(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        calories REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL,
        sugar REAL NOT NULL,
        sodium REAL NOT NULL,
        health_score INTEGER NOT NULL,
        health_benefits TEXT,
        health_warnings TEXT,
        serving_size TEXT,
        image_path TEXT,
        analyzed_at TEXT NOT NULL
      )
    ''');
  }

  // Insert a new food item
  Future<int> insertFood(Food food) async {
    final db = await database;
    final result = await db.insert('foods', {
      'id': food.id,
      'name': food.name,
      'description': food.description,
      'calories': food.calories,
      'protein': food.protein,
      'carbs': food.carbs,
      'fat': food.fat,
      'fiber': food.fiber,
      'sugar': food.sugar,
      'sodium': food.sodium,
      'health_score': food.healthScore,
      'health_benefits': food.healthBenefits.join('|'),
      'health_warnings': food.healthWarnings.join('|'),
      'serving_size': food.servingSize,
      'image_path': food.imagePath,
      'analyzed_at': food.analyzedAt.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    return result;
  }

  // Get all foods
  Future<List<Food>> getAllFoods() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'foods',
      orderBy: 'analyzed_at DESC',
    );

    return List.generate(maps.length, (i) {
      return Food(
        id: maps[i]['id'],
        name: maps[i]['name'],
        description: maps[i]['description'] ?? '',
        calories: maps[i]['calories'],
        protein: maps[i]['protein'],
        carbs: maps[i]['carbs'],
        fat: maps[i]['fat'],
        fiber: maps[i]['fiber'],
        sugar: maps[i]['sugar'],
        sodium: maps[i]['sodium'],
        healthScore: maps[i]['health_score'],
        healthBenefits:
            (maps[i]['health_benefits'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        healthWarnings:
            (maps[i]['health_warnings'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        servingSize: _cleanServingSize(maps[i]['serving_size']),
        imagePath: maps[i]['image_path'] ?? '',
        analyzedAt: DateTime.parse(maps[i]['analyzed_at']),
      );
    });
  }

  static String _cleanServingSize(dynamic value) {
    if (value == null) return '100g';
    final str = value.toString().trim();
    if (str.isEmpty) return '100g';
    final lower = str.toLowerCase();
    if (lower.contains('cup') ||
        lower.contains('serving') ||
        lower.contains('bowl') ||
        lower.contains('plate')) {
      return '100g';
    }
    return str;
  }

  // Get foods for a specific date
  Future<List<Food>> getFoodsForDate(DateTime date) async {
    final db = await database;
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(Duration(days: 1));

    final List<Map<String, dynamic>> maps = await db.query(
      'foods',
      where: 'analyzed_at >= ? AND analyzed_at < ?',
      whereArgs: [startOfDay.toIso8601String(), endOfDay.toIso8601String()],
      orderBy: 'analyzed_at DESC',
    );

    return List.generate(maps.length, (i) {
      return Food(
        id: maps[i]['id'],
        name: maps[i]['name'],
        description: maps[i]['description'] ?? '',
        calories: maps[i]['calories'],
        protein: maps[i]['protein'],
        carbs: maps[i]['carbs'],
        fat: maps[i]['fat'],
        fiber: maps[i]['fiber'],
        sugar: maps[i]['sugar'],
        sodium: maps[i]['sodium'],
        healthScore: maps[i]['health_score'],
        healthBenefits:
            (maps[i]['health_benefits'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        healthWarnings:
            (maps[i]['health_warnings'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        servingSize: _cleanServingSize(maps[i]['serving_size']),
        imagePath: maps[i]['image_path'] ?? '',
        analyzedAt: DateTime.parse(maps[i]['analyzed_at']),
      );
    });
  }

  // Delete a food item
  Future<int> deleteFood(String id) async {
    final db = await database;
    return await db.delete('foods', where: 'id = ?', whereArgs: [id]);
  }

  // Delete all foods
  Future<int> deleteAllFoods() async {
    final db = await database;
    return await db.delete('foods');
  }

  // Helper method to get date range for query
  List<String> _getDateRange(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return [startOfDay.toIso8601String(), endOfDay.toIso8601String()];
  }

  // Helper method to execute sum query for a specific column
  Future<double> _getSumForDate(String column, DateTime date) async {
    final db = await database;
    final dateRange = _getDateRange(date);
    final result = await db.rawQuery('''
      SELECT SUM($column) as total_$column
      FROM foods
      WHERE analyzed_at >= ? AND analyzed_at < ?
    ''', dateRange);
    return (result.first['total_$column'] as num?)?.toDouble() ?? 0.0;
  }

  // Get total calories for a specific date
  Future<double> getTotalCaloriesForDate(DateTime date) async {
    return _getSumForDate('calories', date);
  }

  // Get total protein for a specific date
  Future<double> getTotalProteinForDate(DateTime date) async {
    return _getSumForDate('protein', date);
  }

  // Get total carbs for a specific date
  Future<double> getTotalCarbsForDate(DateTime date) async {
    return _getSumForDate('carbs', date);
  }

  // Get total fat for a specific date
  Future<double> getTotalFatForDate(DateTime date) async {
    return _getSumForDate('fat', date);
  }

  // Get total fiber for a specific date
  Future<double> getTotalFiberForDate(DateTime date) async {
    return _getSumForDate('fiber', date);
  }

  // Get total sugar for a specific date
  Future<double> getTotalSugarForDate(DateTime date) async {
    return _getSumForDate('sugar', date);
  }

  // Get average health score for a specific date
  Future<double> getAverageHealthScoreForDate(DateTime date) async {
    final db = await database;
    final dateRange = _getDateRange(date);
    final result = await db.rawQuery('''
      SELECT AVG(health_score) as avg_health_score
      FROM foods
      WHERE analyzed_at >= ? AND analyzed_at < ?
    ''', dateRange);
    return (result.first['avg_health_score'] as num?)?.toDouble() ?? 0.0;
  }

  // Get foods for last 7 days
  Future<List<Food>> getFoodsForLastWeek() async {
    final db = await database;
    final now = DateTime.now();
    final startOfWeek = now.subtract(const Duration(days: 7));

    final List<Map<String, dynamic>> maps = await db.query(
      'foods',
      where: 'analyzed_at >= ?',
      whereArgs: [startOfWeek.toIso8601String()],
      orderBy: 'analyzed_at DESC',
    );

    return List.generate(maps.length, (i) {
      return Food(
        id: maps[i]['id'],
        name: maps[i]['name'],
        description: maps[i]['description'] ?? '',
        calories: maps[i]['calories'],
        protein: maps[i]['protein'],
        carbs: maps[i]['carbs'],
        fat: maps[i]['fat'],
        fiber: maps[i]['fiber'],
        sugar: maps[i]['sugar'],
        sodium: maps[i]['sodium'],
        healthScore: maps[i]['health_score'],
        healthBenefits:
            (maps[i]['health_benefits'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        healthWarnings:
            (maps[i]['health_warnings'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        servingSize: _cleanServingSize(maps[i]['serving_size']),
        imagePath: maps[i]['image_path'] ?? '',
        analyzedAt: DateTime.parse(maps[i]['analyzed_at']),
      );
    });
  }

  // Get foods for a specific month
  Future<List<Food>> getFoodsForMonth(int month, int year) async {
    final db = await database;
    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(
      month == 12 ? year + 1 : year,
      month == 12 ? 1 : month + 1,
      1,
    );

    final List<Map<String, dynamic>> maps = await db.query(
      'foods',
      where: 'analyzed_at >= ? AND analyzed_at < ?',
      whereArgs: [startDate.toIso8601String(), endDate.toIso8601String()],
      orderBy: 'analyzed_at DESC',
    );

    return List.generate(maps.length, (i) {
      return Food(
        id: maps[i]['id'],
        name: maps[i]['name'],
        description: maps[i]['description'] ?? '',
        calories: maps[i]['calories'],
        protein: maps[i]['protein'],
        carbs: maps[i]['carbs'],
        fat: maps[i]['fat'],
        fiber: maps[i]['fiber'],
        sugar: maps[i]['sugar'],
        sodium: maps[i]['sodium'],
        healthScore: maps[i]['health_score'],
        healthBenefits:
            (maps[i]['health_benefits'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        healthWarnings:
            (maps[i]['health_warnings'] as String?)
                ?.split('|')
                .where((s) => s.isNotEmpty)
                .toList() ??
            [],
        servingSize: _cleanServingSize(maps[i]['serving_size']),
        imagePath: maps[i]['image_path'] ?? '',
        analyzedAt: DateTime.parse(maps[i]['analyzed_at']),
      );
    });
  }

  /// Returns average daily nutrition (protein, carbs, fat, fiber, calories) and
  /// total meal count for the last [days] days. Used to suggest diet style for meal plan.
  Future<Map<String, dynamic>> getNutritionSummaryForLastDays(int days) async {
    final db = await database;
    final start = DateTime.now().subtract(Duration(days: days));

    final result = await db.rawQuery(
      '''
      SELECT
        COUNT(*) as total_meals,
        SUM(calories) as total_calories,
        SUM(protein) as total_protein,
        SUM(carbs) as total_carbs,
        SUM(fat) as total_fat,
        SUM(fiber) as total_fiber
      FROM foods
      WHERE analyzed_at >= ?
    ''',
      [start.toIso8601String()],
    );

    final row = result.isNotEmpty ? result.first : null;
    final totalMeals = (row?['total_meals'] as num?)?.toInt() ?? 0;
    if (totalMeals == 0) {
      return {
        'total_meals': 0,
        'days_with_data': 0,
        'avg_calories_per_day': 0.0,
        'avg_protein_per_day': 0.0,
        'avg_carbs_per_day': 0.0,
        'avg_fat_per_day': 0.0,
        'avg_fiber_per_day': 0.0,
      };
    }

    final totalCalories = (row?['total_calories'] as num?)?.toDouble() ?? 0.0;
    final totalProtein = (row?['total_protein'] as num?)?.toDouble() ?? 0.0;
    final totalCarbs = (row?['total_carbs'] as num?)?.toDouble() ?? 0.0;
    final totalFat = (row?['total_fat'] as num?)?.toDouble() ?? 0.0;
    final totalFiber = (row?['total_fiber'] as num?)?.toDouble() ?? 0.0;

    final daysResult = await db.rawQuery(
      '''
      SELECT COUNT(DISTINCT date(analyzed_at)) as days_with_food
      FROM foods
      WHERE analyzed_at >= ?
    ''',
      [start.toIso8601String()],
    );
    final daysWithData =
        (daysResult.first['days_with_food'] as num?)?.toInt() ?? 1;
    final effectiveDays = daysWithData > 0 ? daysWithData : 1;

    return {
      'total_meals': totalMeals,
      'days_with_data': daysWithData,
      'avg_calories_per_day': totalCalories / effectiveDays,
      'avg_protein_per_day': totalProtein / effectiveDays,
      'avg_carbs_per_day': totalCarbs / effectiveDays,
      'avg_fat_per_day': totalFat / effectiveDays,
      'avg_fiber_per_day': totalFiber / effectiveDays,
    };
  }

  // Get weekly summary data (last 7 days)
  Future<Map<String, dynamic>> getWeeklySummary() async {
    final db = await database;
    final now = DateTime.now();
    final startOfWeek = now.subtract(const Duration(days: 7));

    // Get total foods and calories
    final result = await db.rawQuery(
      '''
      SELECT 
        COUNT(*) as total_foods,
        SUM(calories) as total_calories
      FROM foods
      WHERE analyzed_at >= ?
    ''',
      [startOfWeek.toIso8601String()],
    );

    final totalFoods = (result.first['total_foods'] as num?)?.toInt() ?? 0;
    final totalCalories =
        (result.first['total_calories'] as num?)?.toDouble() ?? 0.0;

    // Get count of distinct days with food data
    final daysResult = await db.rawQuery(
      '''
      SELECT COUNT(DISTINCT date(analyzed_at)) as days_with_food
      FROM foods
      WHERE analyzed_at >= ?
    ''',
      [startOfWeek.toIso8601String()],
    );

    final daysWithFood =
        (daysResult.first['days_with_food'] as num?)?.toInt() ?? 0;

    // Calculate average calories per day based on actual days with food
    // If no food data, return 0. Otherwise divide by actual days with food.
    final avgCaloriesPerDay = daysWithFood > 0
        ? totalCalories / daysWithFood
        : 0.0;

    return {
      'total_foods': totalFoods,
      'avg_calories_per_day': avgCaloriesPerDay,
      'total_calories': totalCalories,
      'days_with_food': daysWithFood,
    };
  }

  // Get monthly summary data (previous month)
  Future<Map<String, dynamic>> getMonthlySummary() async {
    final db = await database;
    final now = DateTime.now();

    // Get previous month's start and end dates
    final startOfPreviousMonth = DateTime(
      now.month == 1 ? now.year - 1 : now.year,
      now.month == 1 ? 12 : now.month - 1,
      1,
    );
    final endOfPreviousMonth = DateTime(now.year, now.month, 1);

    // Get total foods for previous month
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as total_foods
      FROM foods
      WHERE analyzed_at >= ? AND analyzed_at < ?
    ''',
      [
        startOfPreviousMonth.toIso8601String(),
        endOfPreviousMonth.toIso8601String(),
      ],
    );

    final totalFoods = (result.first['total_foods'] as num?)?.toInt() ?? 0;

    return {
      'total_foods': totalFoods,
      'month_number': startOfPreviousMonth.month,
      'year': startOfPreviousMonth.year,
    };
  }

  // Get current month summary for notification (current month's data)
  Future<Map<String, dynamic>> getCurrentMonthSummary() async {
    final db = await database;
    final now = DateTime.now();

    // Get current month's start and end dates
    final startOfCurrentMonth = DateTime(now.year, now.month, 1);
    final endOfCurrentMonth = DateTime(
      now.month == 12 ? now.year + 1 : now.year,
      now.month == 12 ? 1 : now.month + 1,
      1,
    );

    // Get total foods for current month
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as total_foods
      FROM foods
      WHERE analyzed_at >= ? AND analyzed_at < ?
    ''',
      [
        startOfCurrentMonth.toIso8601String(),
        endOfCurrentMonth.toIso8601String(),
      ],
    );

    final totalFoods = (result.first['total_foods'] as num?)?.toInt() ?? 0;

    return {
      'total_foods': totalFoods,
      'month_number': now.month,
      'year': now.year,
    };
  }

  // Close the database
  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}

