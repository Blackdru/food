import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../config/app_colors.dart';
import '../config/app_icons.dart';
import '../providers/food_provider.dart';
import '../providers/theme_provider.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isFlashOn = false;

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );

      if (photo != null && mounted) {
        final foodProvider = context.read<FoodProvider>();
        Navigator.pop(context); // Close full screen scanner if opened
        await foodProvider.analyzeFoodImage(File(photo.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick image: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Top Header: Branding text matching Screen 1
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Scan Food.\nGet Nutrition.\n',
                          style: themeProvider.getFontForCurrentLanguage(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            height: 1.15,
                          ),
                        ),
                        TextSpan(
                          text: 'Eat Better.',
                          style: themeProvider.getFontForCurrentLanguage(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Brand Tag line
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          IconlyBold.scan,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FoodieScan',
                            style: themeProvider.getFontForCurrentLanguage(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'AI Food Scanner & Nutrition Finder',
                            style: themeProvider.getFontForCurrentLanguage(
                              fontSize: 12,
                              color: Colors.grey[400],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Viewfinder Camera Container with orange gradient framing & scanning reticle
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: AppColors.primary, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Camera background sample dish / live camera preview placeholder
                      Positioned.fill(
                        child: Image.asset(
                          'assets/images/placeholder_dish.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: const Color(0xFF1E1E1E),
                            child: const Center(
                              child: Icon(
                                IconlyLight.camera,
                                size: 64,
                                color: Colors.white54,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Scanning Frame overlay reticle
                      Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),

                      // Action bar at bottom inside camera box
                      Positioned(
                        bottom: 24,
                        left: 30,
                        right: 30,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Gallery button
                            IconButton(
                              onPressed: () => _takePhoto(ImageSource.gallery),
                              icon: const Icon(
                                IconlyLight.image,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),

                            // Large Orange Capture Shutter Button
                            GestureDetector(
                              onTap: () => _takePhoto(ImageSource.camera),
                              child: Container(
                                width: 68,
                                height: 68,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                ),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),

                            // Flash toggle button
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _isFlashOn = !_isFlashOn;
                                });
                              },
                              icon: Icon(
                                _isFlashOn ? IconlyBold.discount : IconlyLight.category,
                                color: _isFlashOn ? AppColors.primary : Colors.white,
                                size: 28,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Bottom 3 Feature Highlights (AI Powered, Instant Results, Healthy You)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildFeatureBadge(
                    themeProvider,
                    icon: IconlyLight.show,
                    label: 'AI Powered',
                  ),
                  _buildFeatureBadge(
                    themeProvider,
                    icon: IconlyLight.time_circle,
                    label: 'Instant Results',
                  ),
                  _buildFeatureBadge(
                    themeProvider,
                    icon: IconlyLight.heart,
                    label: 'Healthy You',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureBadge(
    ThemeProvider themeProvider, {
    required IconData icon,
    required String label,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 22,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: themeProvider.getFontForCurrentLanguage(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}
