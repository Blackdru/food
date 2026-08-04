import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_icons.dart';
import '../config/app_colors.dart';
import '../config/app_config.dart';
import '../config/app_localizations.dart';
import '../providers/theme_provider.dart';
import '../providers/language_provider.dart';
import '../providers/food_provider.dart';
import '../providers/usage_provider.dart';
import '../widgets/settings_card.dart';
import '../widgets/section_header.dart';
import '../widgets/language_dropdown.dart';
import '../widgets/adaptive_banner_ad.dart';
import 'meal_plan_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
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
              AppLocalizations.getString('settings', currentLanguage),
              style: themeProvider.getFontForCurrentLanguage(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
            backgroundColor: Theme.of(context).primaryColor,
            elevation: 0,
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // App Settings
                      _buildAppSettings(),
                      const SizedBox(height: 24),

                      // Pro Upgrade Section
                      _buildProUpgradeSection(),
                      const SizedBox(height: 24),

                      // Data Section
                      _buildDataSection(),
                      const SizedBox(height: 24),

                      // About Section
                      _buildAboutSection(),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
              const AdaptiveBannerAd(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAppSettings() {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;
    final currentLanguage = languageProvider.currentLanguage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: AppLocalizations.getString('app_settings', currentLanguage),
          icon: Icons.settings,
        ),
        SettingsCard(
          icon: Icons.dark_mode,
          title: AppLocalizations.getString('dark_mode', currentLanguage),
          subtitle: AppLocalizations.getString(
            'dark_mode_subtitle',
            currentLanguage,
          ),
          color: Colors.purple,
          trailing: Switch(
            value: isDarkMode,
            onChanged: (value) {
              themeProvider.toggleTheme();
            },
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
          ),
          onTap: null,
        ),
        const SizedBox(height: 12),
        SettingsCard(
          icon: Icons.language,
          title: AppLocalizations.getString('language', currentLanguage),
          subtitle: AppLocalizations.getString(
            'language_subtitle',
            currentLanguage,
          ),
          color: Colors.blue,
          trailing: const LanguageDropdown(),
          onTap: null,
        ),
        const SizedBox(height: 12),
        SettingsCard(
          icon: Icons.auto_awesome,
          title: AppLocalizations.getString(
            'meal_plan_settings_title',
            currentLanguage,
          ),
          subtitle: AppLocalizations.getString(
            'meal_plan_settings_subtitle',
            currentLanguage,
          ),
          color: Colors.teal,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const MealPlanPreferencesScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildProUpgradeSection() {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final languageProvider = Provider.of<LanguageProvider>(context);
    final currentLanguage = languageProvider.currentLanguage;

    return Consumer<UsageProvider>(
      builder: (context, usageProvider, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: usageProvider.isPro
                  ? AppLocalizations.getString('pro_status', currentLanguage)
                  : AppLocalizations.getString('upgrade_to_pro', currentLanguage),
              icon: Icons.star,
            ),

            // Usage Stats Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: usageProvider.isPro
                      ? [Colors.amber[700]!, Colors.amber[500]!]
                      : [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: (usageProvider.isPro ? Colors.amber : AppColors.primary)
                        .withValues(alpha: 0.3),
                    spreadRadius: 1,
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Status Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            usageProvider.isPro
                                ? AppLocalizations.getString('pro_user', currentLanguage)
                                : AppLocalizations.getString('free_user', currentLanguage),
                            style: themeProvider.getFontForCurrentLanguage(
                              fontSize: 14,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                usageProvider.isPro ? Icons.verified : Icons.star_border,
                                color: Colors.amber[300],
                                size: 32,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                usageProvider.isPro ? 'PRO' : 'FREE',
                                style: themeProvider.getFontForCurrentLanguage(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          usageProvider.isPro ? IconlyBold.shield_done : IconlyBold.scan,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Usage Stats Row
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.getString(
                                'scans_remaining',
                                currentLanguage,
                              ),
                              style: themeProvider.getFontForCurrentLanguage(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                            Text(
                              '${usageProvider.remainingScans}/${usageProvider.maxScans}',
                              style: themeProvider.getFontForCurrentLanguage(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.getString(
                                'plans_remaining',
                                currentLanguage,
                              ),
                              style: themeProvider.getFontForCurrentLanguage(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                            Text(
                              '${usageProvider.remainingPlans}/${usageProvider.maxPlans}',
                              style: themeProvider.getFontForCurrentLanguage(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (!usageProvider.isPro) ...[
              const SizedBox(height: 12),
              SettingsCard(
                icon: Icons.star,
                title: AppLocalizations.getString(
                  'upgrade_to_pro',
                  currentLanguage,
                ),
                subtitle: AppLocalizations.getString(
                  'remove_ads_unlock_features',
                  currentLanguage,
                ),
                color: AppColors.primary,
                onTap: () {
                  // Placeholder — will be replaced with in-app purchase
                  usageProvider.upgradeToPro();
                },
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildDataSection() {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final currentLanguage = languageProvider.currentLanguage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: AppLocalizations.getString('data_privacy', currentLanguage),
          icon: Icons.security,
        ),
        SettingsCard(
          icon: Icons.delete_forever,
          title: AppLocalizations.getString('clear_all_data', currentLanguage),
          subtitle: AppLocalizations.getString(
            'clear_all_data_subtitle',
            currentLanguage,
          ),
          color: Colors.red,
          onTap: () => _showClearDataDialog(),
        ),
      ],
    );
  }

  Widget _buildAboutSection() {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final currentLanguage = languageProvider.currentLanguage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: AppLocalizations.getString('about', currentLanguage),
          icon: Icons.info,
        ),
        SettingsCard(
          icon: Icons.info,
          leadingWidget: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 42,
                height: 42,
                fit: BoxFit.cover,
              ),
            ),
          ),
          title: AppLocalizations.getString('app_version', currentLanguage),
          subtitle: '${AppConfig.appName} v${AppConfig.appVersion} (${AppConfig.buildNumber})',
          color: AppColors.primary,
          onTap: null,
        ),
      ],
    );
  }

  void _showClearDataDialog() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final isDarkMode = themeProvider.isDarkMode;
    final currentLanguage = languageProvider.currentLanguage;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? AppColors.surfaceDark
                  : AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: isDarkMode
                      ? Colors.black.withValues(alpha: 0.5)
                      : Colors.black.withValues(alpha: 0.1),
                  spreadRadius: 1,
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Warning Icon
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Icon(
                    Icons.delete_forever,
                    size: 48,
                    color: Colors.red[600],
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                Text(
                  AppLocalizations.getString('clear_all_data', currentLanguage),
                  style: themeProvider.getFontForCurrentLanguage(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),

                // Description
                Text(
                  AppLocalizations.getString(
                    'clear_all_data_description',
                    currentLanguage,
                  ),
                  style: themeProvider.getFontForCurrentLanguage(
                    fontSize: 15,
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Action Buttons
                Row(
                  children: [
                    // Cancel Button
                    Expanded(
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? AppColors.grey800
                              : AppColors.grey100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            AppLocalizations.getString(
                              'cancel',
                              currentLanguage,
                            ),
                            style: themeProvider.getFontForCurrentLanguage(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDarkMode
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Clear Button
                    Expanded(
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.red[500],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextButton(
                          onPressed: () async {
                            // Clear food data using FoodProvider
                            final foodProvider = context.read<FoodProvider>();
                            await foodProvider.clearAllFoods();

                            // Clear preferences but preserve pro status
                            final prefs = await SharedPreferences.getInstance();
                            final isPro = prefs.getBool('is_pro') ?? false;

                            await prefs.clear();

                            // Restore pro status
                            if (isPro) {
                              await prefs.setBool('is_pro', true);
                            }

                            if (!mounted) return;
                            // ignore: use_build_context_synchronously
                            Navigator.of(context).pop();
                          },
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            AppLocalizations.getString(
                              'clear_all',
                              currentLanguage,
                            ),
                            style: themeProvider.getFontForCurrentLanguage(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
