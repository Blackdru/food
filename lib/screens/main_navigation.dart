import 'package:flutter/material.dart';
import '../config/app_icons.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../providers/language_provider.dart';
import '../config/app_colors.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'analysis_screen.dart';
import 'settings_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    const HomeScreen(),
    const HistoryScreen(),
    const AnalysisScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, LanguageProvider>(
      builder: (context, themeProvider, languageProvider, child) {
            final isDarkMode = themeProvider.isDarkMode;

            return Scaffold(
              body: _pages[_currentIndex],
              bottomNavigationBar: BottomNavigationBar(
                currentIndex: _currentIndex,
                onTap: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                selectedItemColor: AppColors.primary,
                unselectedItemColor: isDarkMode
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
                backgroundColor: isDarkMode
                    ? AppColors.surfaceDark
                    : AppColors.surfaceLight,
                elevation: isDarkMode ? 8 : 0,
                type: BottomNavigationBarType.fixed,
                selectedLabelStyle: themeProvider.getFontForCurrentLanguage(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                unselectedLabelStyle: themeProvider.getFontForCurrentLanguage(
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
                items: [
                  const BottomNavigationBarItem(
                    icon: Icon(IconlyLight.home),
                    activeIcon: Icon(IconlyBold.home),
                    label: 'Home',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(IconlyLight.time_circle),
                    activeIcon: Icon(IconlyBold.time_circle),
                    label: 'History',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(IconlyLight.chart),
                    activeIcon: Icon(IconlyBold.chart),
                    label: 'Stats',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(IconlyLight.setting),
                    activeIcon: Icon(IconlyBold.setting),
                    label: 'Settings',
                  ),
                ],
              ),
            );
          },
    );
  }
}
