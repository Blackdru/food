import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'providers/food_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/language_provider.dart';
import 'providers/admob_provider.dart';
import 'providers/usage_provider.dart';
import 'providers/meal_plan_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/main_navigation.dart';
import 'config/app_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize AdMob
    await MobileAds.instance.initialize();
  } catch (e) {
    // Continue app startup even if AdMob fails
  }

  // Initialize providers
  final themeProvider = ThemeProvider();
  final foodProvider = FoodProvider();
  final languageProvider = LanguageProvider();
  final admobProvider = AdMobProvider();
  final usageProvider = UsageProvider();
  final mealPlanProvider = MealPlanProvider();

  // Initialize data
  foodProvider.initialize();

  // Connect theme provider with language provider
  themeProvider.setLanguageProvider(languageProvider);

  // Connect providers
  foodProvider.setAdMobProvider(admobProvider);
  foodProvider.setUsageProvider(usageProvider);
  admobProvider.setUsageProvider(usageProvider);

  runApp(
    MyApp(
      themeProvider: themeProvider,
      foodProvider: foodProvider,
      languageProvider: languageProvider,
      admobProvider: admobProvider,
      usageProvider: usageProvider,
      mealPlanProvider: mealPlanProvider,
    ),
  );
}

class MyApp extends StatelessWidget {
  final ThemeProvider themeProvider;
  final FoodProvider foodProvider;
  final LanguageProvider languageProvider;
  final AdMobProvider admobProvider;
  final UsageProvider usageProvider;
  final MealPlanProvider mealPlanProvider;

  const MyApp({
    super.key,
    required this.themeProvider,
    required this.foodProvider,
    required this.languageProvider,
    required this.admobProvider,
    required this.usageProvider,
    required this.mealPlanProvider,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: foodProvider),
        ChangeNotifierProvider.value(value: languageProvider),
        ChangeNotifierProvider.value(value: admobProvider),
        ChangeNotifierProvider.value(value: usageProvider),
        ChangeNotifierProvider.value(value: mealPlanProvider),
      ],
      child: Consumer2<ThemeProvider, LanguageProvider>(
        builder: (context, themeProvider, languageProvider, child) {
          return MaterialApp(
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            theme: themeProvider.lightTheme,
            darkTheme: themeProvider.darkTheme,
            themeMode: themeProvider.isDarkMode
                ? ThemeMode.dark
                : ThemeMode.light,
            routes: {
              '/main': (context) => const MainNavigation(),
            },
            builder: (context, child) {
              // Determine text direction based on language (RTL for Arabic, Urdu, Hebrew)
              final isRTL =
                  languageProvider.currentLanguage == 'ar' ||
                  languageProvider.currentLanguage == 'ur' ||
                  languageProvider.currentLanguage == 'he';

              // Apply font to all text widgets in the app
              return Directionality(
                textDirection: isRTL ? TextDirection.rtl : TextDirection.ltr,
                child: MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: MediaQuery.of(context).textScaler),
                  child: Builder(
                    builder: (context) {
                      return Theme(
                        data: Theme.of(context).copyWith(
                          textTheme: Theme.of(context).textTheme.apply(
                            fontFamily: languageProvider.currentFontFamily,
                          ),
                          primaryTextTheme: Theme.of(context).primaryTextTheme
                              .apply(
                                fontFamily:
                                    languageProvider.currentFontFamily,
                              ),
                        ),
                        child: child!,
                      );
                    },
                  ),
                ),
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
