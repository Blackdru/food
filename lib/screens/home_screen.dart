import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_icons.dart';
import '../providers/food_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/language_provider.dart';
import '../providers/usage_provider.dart';
import '../config/app_colors.dart';
import '../config/app_config.dart';
import '../config/app_localizations.dart';
import '../services/image_picker_service.dart';
import '../widgets/nutrition_summary_card.dart';
import '../widgets/food_list.dart';
import '../widgets/image_source_button.dart';
import '../widgets/confirmation_dialog.dart';
import '../widgets/adaptive_banner_ad.dart';
import '../providers/meal_plan_provider.dart';
import 'meal_plan_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final ImagePickerService _imagePickerService = ImagePickerService();
  bool _isInitialLoading = true;
  late AnimationController _loadingController;
  late Animation<double> _loadingRotation;

  // Helper method to get styled text with current language font
  TextStyle _getStyledText(
    ThemeProvider themeProvider, {
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
  }) {
    return themeProvider.getFontForCurrentLanguage(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
  }

  @override
  void initState() {
    super.initState();

    // Initialize loading animation controller
    _loadingController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _loadingRotation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _loadingController, curve: Curves.linear),
    );

    // Start loading animation
    _loadingController.repeat();

    // Reduce initial delay and make loading smoother
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeData();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupErrorListener();
    });
  }

  @override
  void dispose() {
    _loadingController.dispose();

    try {
      final foodProvider = context.read<FoodProvider>();
      foodProvider.removeListener(_setupErrorListener);
    } catch (e) {
      // Ignore if context is not available
    }

    super.dispose();
  }

  Future<void> _initializeData() async {
    try {
      final foodProvider = context.read<FoodProvider>();
      // Load foods with a 1 second delay to show loading animation
      await Future.delayed(const Duration(seconds: 1));
      await foodProvider.loadFoods();
      if (mounted) {
        setState(() {
          _isInitialLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitialLoading = false;
        });
      }
    }
  }

  void _setupErrorListener() {
    final foodProvider = context.read<FoodProvider>();

    // Listen to error changes
    foodProvider.addListener(() {
      if (mounted && foodProvider.error == 'NOT_FOOD_IMAGE') {
        // Clear error first
        foodProvider.clearError();

        // Show dialog in next frame
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _showNonFoodImageDialog();
          }
        });
      }
    });
  }

  Future<void> _showImageSourceDialog() async {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final isDarkMode = themeProvider.isDarkMode;
    final currentLanguage = languageProvider.currentLanguage;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      enableDrag: true,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDarkMode ? AppColors.surfaceDark : AppColors.surfaceLight,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDarkMode ? AppColors.grey600 : AppColors.grey300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),

              Text(
                AppLocalizations.getString('choose_method', currentLanguage),
                style: themeProvider.getFontForCurrentLanguage(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.getString(
                  'select_scan_method',
                  currentLanguage,
                ),
                style: themeProvider.getFontForCurrentLanguage(
                  fontSize: 15,
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildImageSourceButton(
                    icon: IconlyBold.camera,
                    label: AppLocalizations.getString(
                      'camera',
                      currentLanguage,
                    ),
                    subtitle: AppLocalizations.getString(
                      'take_photo',
                      currentLanguage,
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await _takePhotoFromCamera();
                    },
                  ),
                  _buildImageSourceButton(
                    icon: IconlyBold.image,
                    label: AppLocalizations.getString(
                      'gallery',
                      currentLanguage,
                    ),
                    subtitle: AppLocalizations.getString(
                      'choose_existing',
                      currentLanguage,
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await _pickImageFromGallery();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImageSourceButton({
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ImageSourceButton(
      icon: icon,
      label: label,
      subtitle: subtitle,
      onTap: onTap,
    );
  }

  Future<void> _takePhotoFromCamera() async {
    try {
      final usageProvider = context.read<UsageProvider>();

      // Check usage limit
      if (!usageProvider.canScan) {
        _showUsageLimitDialog();
        return;
      }

      File? imageFile = await _imagePickerService.takePhotoFromCamera();
      if (imageFile != null && mounted) {
        final currentLanguage = context
            .read<LanguageProvider>()
            .currentLanguage;

        if (mounted) {
          await context.read<FoodProvider>().analyzeFoodImage(
            imageFile,
            language: currentLanguage,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        // Camera error - no snackbar shown
      }
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final usageProvider = context.read<UsageProvider>();

      // Check usage limit
      if (!usageProvider.canScan) {
        _showUsageLimitDialog();
        return;
      }

      File? imageFile = await _imagePickerService.pickImageFromGallery();
      if (imageFile != null && mounted) {
        final currentLanguage = context
            .read<LanguageProvider>()
            .currentLanguage;

        if (mounted) {
          await context.read<FoodProvider>().analyzeFoodImage(
            imageFile,
            language: currentLanguage,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        // Gallery error - no snackbar shown
      }
    }
  }

  void _showClearAllDialog() {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final currentLanguage = languageProvider.currentLanguage;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return ConfirmationDialog(
          title: AppLocalizations.getString(
            'clear_todays_data',
            currentLanguage,
          ),
          description: AppLocalizations.getString(
            'clear_todays_data_description',
            currentLanguage,
          ),
          confirmText: AppLocalizations.getString('clear', currentLanguage),
          cancelText: AppLocalizations.getString('cancel', currentLanguage),
          icon: IconlyBold.delete,
          iconColor: Colors.red[600]!,
          iconBackgroundColor: Colors.red[50]!,
          onConfirm: () {
            context.read<FoodProvider>().clearAllFoods();
          },
        );
      },
    );
  }

  void _showNonFoodImageDialog() {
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
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Icon(
                    IconlyBold.danger,
                    size: 48,
                    color: Colors.orange[600],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  AppLocalizations.getString(
                    'oops_something_went_wrong',
                    currentLanguage,
                  ),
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
                Text(
                  AppLocalizations.getString(
                    'please_take_a_photo_of_food',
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
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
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
                      AppLocalizations.getString('ok', currentLanguage),
                      style: themeProvider.getFontForCurrentLanguage(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showUsageLimitDialog() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final usageProvider = context.read<UsageProvider>();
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
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Icon(
                    IconlyBold.scan,
                    size: 48,
                    color: Colors.orange[600],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  AppLocalizations.getString(
                    'scan_limit_reached',
                    currentLanguage,
                  ),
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
                Text(
                  '${usageProvider.scansThisMonth}/${usageProvider.maxScans} ${AppLocalizations.getString('scans_used_this_month', currentLanguage)}',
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
                Row(
                  children: [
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
                    Expanded(
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              spreadRadius: 1,
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            // Upgrade to pro (placeholder)
                            usageProvider.upgradeToPro();
                          },
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            AppLocalizations.getString(
                              'upgrade_to_pro',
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

  void _showInfoDialog() {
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
                // App Icon
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.2),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                Text(
                  AppLocalizations.getString(
                    'app_information',
                    currentLanguage,
                  ),
                  style: themeProvider.getFontForCurrentLanguage(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // App Version
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${AppConfig.appName} v${AppConfig.appVersion}',
                    style: themeProvider.getFontForCurrentLanguage(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Description
                Text(
                  AppLocalizations.getString(
                    'app_description',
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
                const SizedBox(height: 24),

                // Features Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDarkMode ? AppColors.grey900 : AppColors.grey50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDarkMode ? AppColors.grey700 : AppColors.grey200,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.getString('features', currentLanguage),
                        style: themeProvider.getFontForCurrentLanguage(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: isDarkMode
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureItem(
                        AppLocalizations.getString(
                          'camera_gallery_support',
                          currentLanguage,
                        ),
                      ),
                      _buildFeatureItem(
                        AppLocalizations.getString(
                          'ai_nutrition_analysis',
                          currentLanguage,
                        ),
                      ),
                      _buildFeatureItem(
                        AppLocalizations.getString(
                          'daily_nutrition_tracking',
                          currentLanguage,
                        ),
                      ),
                      _buildFeatureItem(
                        AppLocalizations.getString(
                          'food_history_management',
                          currentLanguage,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Close Button
                Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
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
                      AppLocalizations.getString('close', currentLanguage),
                      style: themeProvider.getFontForCurrentLanguage(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFeatureItem(String text) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(IconlyBold.tick_square, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: themeProvider.getFontForCurrentLanguage(
                fontSize: 14,
                color: isDarkMode
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(FoodProvider foodProvider) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;
    final currentLanguage = languageProvider.currentLanguage;

    if (foodProvider.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Error Icon with Background
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: Colors.red[200]!, width: 2),
                ),
                child: Icon(
                  IconlyBold.danger,
                  size: 60,
                  color: Colors.red[400],
                ),
              ),
              const SizedBox(height: 24),

              // Error Title
              Text(
                AppLocalizations.getString(
                  'oops_something_went_wrong',
                  currentLanguage,
                ),
                style: themeProvider.getFontForCurrentLanguage(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: isDarkMode
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Error Message
              Text(
                '${AppLocalizations.getString('loading_error_title', currentLanguage)}\n• ${AppLocalizations.getString('internet_connection_problem', currentLanguage)}\n• ${AppLocalizations.getString('server_unavailable', currentLanguage)}\n• ${AppLocalizations.getString('app_configuration_issue', currentLanguage)}',
                style: themeProvider.getFontForCurrentLanguage(
                  fontSize: 14,
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Try Again Button
              Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      spreadRadius: 1,
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () {
                    // Clear error and reload data
                    foodProvider.clearError();
                    foodProvider.loadFoods();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.refresh, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        AppLocalizations.getString(
                          'try_again',
                          currentLanguage,
                        ),
                        style: themeProvider.getFontForCurrentLanguage(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Additional Help Text
              Text(
                AppLocalizations.getString('internet_check', currentLanguage),
                style: themeProvider.getFontForCurrentLanguage(
                  fontSize: 12,
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (foodProvider.foods.isNotEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Today's Summary
            NutritionSummaryCard(
              totalCalories: foodProvider.getTodayCaloriesSync(),
              totalProtein: foodProvider.getTodayProteinSync(),
              totalCarbs: foodProvider.getTodayCarbsSync(),
              totalFat: foodProvider.getTodayFatSync(),
              title: AppLocalizations.getString(
                'todays_nutrition',
                currentLanguage,
              ),
            ),
            const SizedBox(height: 16),

            // AI Meal Planner Card
            _buildMealPlannerHomeCard(themeProvider, languageProvider, isDarkMode),
            const SizedBox(height: 24),

            // Today's Food List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.getString('todays_food', currentLanguage),
                  style: themeProvider.getFontForCurrentLanguage(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
                Text(
                  '${AppLocalizations.getString('total', currentLanguage)}: ${foodProvider.getTodayFoodsSync().length}',
                  style: themeProvider.getFontForCurrentLanguage(
                    color: isDarkMode
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FoodList(foods: foodProvider.getTodayFoodsSync()),
          ],
        ),
      );
    } else {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      AppLocalizations.getString(
                        'no_food_today',
                        currentLanguage,
                      ),
                      style: themeProvider.getFontForCurrentLanguage(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppLocalizations.getString(
                        'start_with_photo',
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
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: _buildMealPlannerHomeCard(themeProvider, languageProvider, isDarkMode),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  Widget _buildMealPlannerHomeCard(
    ThemeProvider themeProvider,
    LanguageProvider languageProvider,
    bool isDarkMode,
  ) {
    final mealPlanProvider = context.watch<MealPlanProvider>();
    final hasPlan = mealPlanProvider.currentPlan != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDarkMode
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [const Color(0xFFEEF2FF), const Color(0xFFE0E7FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.2),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  IconlyBold.paper,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Meal Planner',
                      style: themeProvider.getFontForCurrentLanguage(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDarkMode
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasPlan
                          ? '${mealPlanProvider.currentPlan!.meals.length} meals planned for today'
                          : 'Customized nutrition plan in seconds',
                      style: themeProvider.getFontForCurrentLanguage(
                        fontSize: 13,
                        color: isDarkMode
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => hasPlan
                            ? const MealPlanResultScreen()
                            : const MealPlanPreferencesScreen(),
                      ),
                    );
                  },
                  icon: Icon(
                    hasPlan ? IconlyBold.calendar : Icons.add,
                    size: 18,
                  ),
                  label: Text(
                    hasPlan ? 'View Meal Plan' : 'Create Meal Plan',
                    style: themeProvider.getFontForCurrentLanguage(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<ThemeProvider, LanguageProvider, FoodProvider>(
      builder: (context, themeProvider, languageProvider, foodProvider, child) {
        final isDarkMode = themeProvider.isDarkMode;
        final currentLanguage = languageProvider.currentLanguage;

        return Scaffold(
          backgroundColor: isDarkMode
              ? AppColors.backgroundDark
              : AppColors.backgroundLight,
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'FoodieScan',
                  style: _getStyledText(
                    themeProvider,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.primary,
            elevation: 0,
            actions: [
              IconButton(
                icon: const Icon(IconlyBold.delete, color: Colors.white),
                onPressed: () => _showClearAllDialog(),
                tooltip: AppLocalizations.getString(
                  'clear_todays_data_tooltip',
                  currentLanguage,
                ),
              ),
              IconButton(
                icon: const Icon(IconlyBold.info_circle, color: Colors.white),
                onPressed: () => _showInfoDialog(),
                tooltip: AppLocalizations.getString(
                  'app_info_tooltip',
                  currentLanguage,
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _showImageSourceDialog,
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(IconlyBold.scan, size: 28),
          ),
          body: Column(
            children: [
              Expanded(
                child: _isInitialLoading
                    ? _buildLoadingView(
                        themeProvider,
                        languageProvider,
                        isDarkMode,
                      )
                    : _buildMainContentWithLoading(
                        foodProvider,
                        themeProvider,
                        languageProvider,
                        isDarkMode,
                      ),
              ),
              const AdaptiveBannerAd(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoadingView(
    ThemeProvider themeProvider,
    LanguageProvider languageProvider,
    bool isDarkMode,
  ) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Rotating Loading Circle
          AnimatedBuilder(
            animation: _loadingController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _loadingRotation.value * 2 * 3.14159,
                // Convert to radians
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDarkMode
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                    strokeWidth: 3,
                    backgroundColor: isDarkMode
                        ? AppColors.grey800
                        : AppColors.grey200,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),

          // Loading Text
          Text(
            AppLocalizations.getString(
              'loading',
              languageProvider.currentLanguage,
            ),
            style: themeProvider.getFontForCurrentLanguage(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: isDarkMode
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
              letterSpacing: 0.5,
            ),
          ),

          const SizedBox(height: 8),

          // Loading Subtitle
          Text(
            AppLocalizations.getString(
              'preparing_food_data',
              languageProvider.currentLanguage,
            ),
            style: themeProvider.getFontForCurrentLanguage(
              fontSize: 14,
              color: isDarkMode
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContentWithLoading(
    FoodProvider foodProvider,
    ThemeProvider themeProvider,
    LanguageProvider languageProvider,
    bool isDarkMode,
  ) {
    // Show loading when analyzing image
    if (foodProvider.isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Rotating Loading Circle
            AnimatedBuilder(
              animation: _loadingController,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _loadingRotation.value * 2 * 3.14159,
                  // Convert to radians
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isDarkMode
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                      strokeWidth: 3,
                      backgroundColor: isDarkMode
                          ? AppColors.grey800
                          : AppColors.grey200,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),

            // Loading Text
            Text(
              AppLocalizations.getString(
                'scanning',
                languageProvider.currentLanguage,
              ),
              style: themeProvider.getFontForCurrentLanguage(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
                letterSpacing: 0.5,
              ),
            ),

            const SizedBox(height: 8),

            // Loading Subtitle
            Text(
              AppLocalizations.getString(
                'scanning_food_image',
                languageProvider.currentLanguage,
              ),
              style: themeProvider.getFontForCurrentLanguage(
                fontSize: 14,
                color: isDarkMode
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      );
    }

    return _buildMainContent(foodProvider);
  }
}
