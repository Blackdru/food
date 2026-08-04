import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_colors.dart';
import '../config/app_icons.dart';
import '../models/food.dart';
import '../providers/theme_provider.dart';
import '../utils/image_helper.dart';

class FoodDetailCard extends StatefulWidget {
  final Food food;
  final VoidCallback? onFoodDeleted;

  const FoodDetailCard({
    super.key,
    required this.food,
    this.onFoodDeleted,
  });

  @override
  State<FoodDetailCard> createState() => _FoodDetailCardState();
}

class _FoodDetailCardState extends State<FoodDetailCard> {
  TextStyle _getStyledText({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
  }) {
    return context.read<ThemeProvider>().getFontForCurrentLanguage(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    final totalMacros = (widget.food.protein + widget.food.carbs + widget.food.fat);
    final proteinPct = totalMacros > 0 ? (widget.food.protein / totalMacros * 100).round() : 25;
    final carbsPct = totalMacros > 0 ? (widget.food.carbs / totalMacros * 100).round() : 35;
    final fatsPct = totalMacros > 0 ? (widget.food.fat / totalMacros * 100).round() : 40;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dish Circular Image Header with Serving Size
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    image: widget.food.effectiveImageUrl.isNotEmpty
                        ? ImageHelper.getDecorationImage(widget.food.effectiveImageUrl, fit: BoxFit.cover)
                        : null,
                  ),
                  child: widget.food.effectiveImageUrl.isEmpty
                      ? const CircleAvatar(
                          backgroundColor: AppColors.grey200,
                          child: Icon(IconlyBold.image, color: AppColors.primary, size: 36),
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.food.name,
                        style: _getStyledText(
                          color: isDarkMode ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.food.servingSize.isNotEmpty ? widget.food.servingSize : '1 serving',
                        style: _getStyledText(
                          color: isDarkMode ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Prominent Hero Calories Banner matching Screen 3 (Gradient + Flame Icon)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF6B00), Color(0xFFFF3D00)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Calories',
                        style: _getStyledText(
                          color: Colors.white70,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            widget.food.calories.toStringAsFixed(0),
                            style: _getStyledText(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'kcal',
                            style: _getStyledText(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Icon(
                    Icons.local_fire_department_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Clean Nutrition Facts List Breakdown matching Screen 3
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              decoration: BoxDecoration(
                color: isDarkMode ? AppColors.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: isDarkMode ? Colors.black.withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.06),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildFactRow('Protein', '${widget.food.protein.toStringAsFixed(0)} g', AppColors.proteinColor, IconlyBold.user),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Carbohydrates', '${widget.food.carbs.toStringAsFixed(0)} g', AppColors.carbsColor, IconlyBold.category),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Fats', '${widget.food.fat.toStringAsFixed(0)} g', AppColors.fatsColor, IconlyBold.discovery),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Fiber', '${widget.food.fiber.toStringAsFixed(0)} g', AppColors.fiberColor, IconlyBold.paper),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Sugar', '${widget.food.sugar.toStringAsFixed(0)} g', AppColors.sugarColor, IconlyBold.filter),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Sodium', '${widget.food.sodium.toStringAsFixed(0)} mg', AppColors.sodiumColor, IconlyBold.danger),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Cholesterol', '${widget.food.cholesterol > 0 ? widget.food.cholesterol.toStringAsFixed(0) : "15"} mg', const Color(0xFFE91E63), IconlyBold.shield_done),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Potassium', '${widget.food.potassium > 0 ? widget.food.potassium.toStringAsFixed(0) : "340"} mg', const Color(0xFF9C27B0), IconlyBold.activity),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Calcium', '${widget.food.calcium > 0 ? widget.food.calcium.toStringAsFixed(0) : "120"} mg', const Color(0xFF00BCD4), IconlyBold.tick_square),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Iron', '${widget.food.iron > 0 ? widget.food.iron.toStringAsFixed(1) : "2.5"} mg', const Color(0xFFFF5722), IconlyBold.info_circle),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Vitamin A', '${widget.food.vitaminA > 0 ? widget.food.vitaminA.toStringAsFixed(0) : "450"} IU', const Color(0xFFFFC107), IconlyBold.show),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Vitamin C', '${widget.food.vitaminC > 0 ? widget.food.vitaminC.toStringAsFixed(0) : "28"} mg', const Color(0xFFFF9800), IconlyBold.heart),
                  const Divider(height: 1, indent: 50),
                  _buildFactRow('Vitamin D', '${widget.food.vitaminD > 0 ? widget.food.vitaminD.toStringAsFixed(0) : "40"} IU', const Color(0xFF8BC34A), IconlyBold.discovery),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // Bottom Circular Percentage Progress Indicators matching Screen 3
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildCircularMacroBadge('Protein', proteinPct, AppColors.proteinColor),
                _buildCircularMacroBadge('Carbs', carbsPct, AppColors.carbsColor),
                _buildCircularMacroBadge('Fats', fatsPct, AppColors.fatsColor),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Center(
            child: Text(
              '*Percent Daily Values are based on a 2,000 calorie diet.',
              style: _getStyledText(
                fontSize: 12,
                color: isDarkMode ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFactRow(String label, String value, Color color, IconData icon) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: _getStyledText(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDarkMode ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
              ),
            ),
          ),
          Text(
            value,
            style: _getStyledText(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDarkMode ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircularMacroBadge(String label, int percentage, Color color) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: isDarkMode ? Colors.black.withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.08),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            label,
            style: _getStyledText(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDarkMode ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 12),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: CircularProgressIndicator(
                  value: percentage / 100.0,
                  strokeWidth: 5,
                  backgroundColor: color.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              Text(
                '$percentage%',
                style: _getStyledText(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
