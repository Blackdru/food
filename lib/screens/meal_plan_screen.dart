import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_icons.dart';

import '../config/app_colors.dart';
import '../config/app_localizations.dart';
import '../providers/language_provider.dart';
import '../providers/meal_plan_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/adaptive_banner_ad.dart';
import '../widgets/meal_plan_generator.dart';

class MealPlanPreferencesScreen extends StatelessWidget {
  const MealPlanPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, LanguageProvider>(
      builder: (context, themeProvider, languageProvider, child) {
        final isDarkMode = themeProvider.isDarkMode;
        final currentLanguage = languageProvider.currentLanguage;

        return Scaffold(
          backgroundColor: isDarkMode
              ? AppColors.backgroundDark
              : AppColors.backgroundLight,
          appBar: AppBar(
            title: Text(
              AppLocalizations.getString(
                'meal_plan_settings_title',
                currentLanguage,
              ),
              style: themeProvider.getFontForCurrentLanguage(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
            backgroundColor: AppColors.primary,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(IconlyLight.arrow_left, color: Colors.white),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: MealPlanGenerator(
                  showPreferences: true,
                  showResults: false,
                  onPlanGenerated: () {
                    if (!context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MealPlanResultScreen(),
                      ),
                    );
                  },
                ),
              ),
              const AdaptiveBannerAd(),
            ],
          ),
        );
      },
    );
  }
}

class MealPlanResultScreen extends StatelessWidget {
  const MealPlanResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer3<ThemeProvider, LanguageProvider, MealPlanProvider>(
      builder:
          (context, themeProvider, languageProvider, mealPlanProvider, child) {
            final isDarkMode = themeProvider.isDarkMode;
            final currentLanguage = languageProvider.currentLanguage;

            return Scaffold(
              backgroundColor: isDarkMode
                  ? AppColors.backgroundDark
                  : AppColors.backgroundLight,
              appBar: AppBar(
                title: Text(
                  AppLocalizations.getString(
                    'meal_plan_result_title',
                    currentLanguage,
                  ),
                  style: themeProvider.getFontForCurrentLanguage(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.white,
                  ),
                ),
                backgroundColor: AppColors.primary,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(IconlyLight.arrow_left, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    onPressed: mealPlanProvider.isLoading
                        ? null
                        : () async {
                            await mealPlanProvider.generateMealPlan(
                              languageCode: currentLanguage,
                            );
                          },
                    tooltip: AppLocalizations.getString(
                      'refresh',
                      currentLanguage,
                    ),
                  ),
                ],
              ),
              body: Column(
                children: const [
                  Expanded(
                    child: MealPlanGenerator(
                      showPreferences: false,
                      showResults: true,
                    ),
                  ),
                  AdaptiveBannerAd(),
                ],
              ),
            );
          },
    );
  }
}
