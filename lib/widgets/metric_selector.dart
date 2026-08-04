import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_colors.dart';
import '../providers/theme_provider.dart';
import '../providers/language_provider.dart';
import '../config/app_localizations.dart';

class MetricSelector extends StatelessWidget {
  final String selectedMetric;
  final Function(String) onMetricChanged;
  final List<String> metrics;

  const MetricSelector({
    super.key,
    required this.selectedMetric,
    required this.onMetricChanged,
    this.metrics = const ['calories', 'protein', 'carbs', 'fat'],
  });

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, LanguageProvider>(
      builder: (context, themeProvider, languageProvider, child) {
        final isDarkMode = themeProvider.isDarkMode;
        final metricLabels = [
          {
            'value': 'calories',
            'label': AppLocalizations.getString(
              'calories',
              languageProvider.currentLanguage,
            ),
          },
          {
            'value': 'protein',
            'label': AppLocalizations.getString(
              'protein',
              languageProvider.currentLanguage,
            ),
          },
          {
            'value': 'carbs',
            'label': AppLocalizations.getString(
              'carbs',
              languageProvider.currentLanguage,
            ),
          },
          {
            'value': 'fat',
            'label': AppLocalizations.getString(
              'fat',
              languageProvider.currentLanguage,
            ),
          },
        ];

        return Container(
          height: 50,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: metricLabels.length,
            itemBuilder: (context, index) {
              final metric = metricLabels[index];
              final isSelected = selectedMetric == metric['value'];
              return GestureDetector(
                onTap: () => onMetricChanged(metric['value']!),
                child: Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : (isDarkMode
                                ? AppColors.grey600
                                : AppColors.grey300),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    metric['label']!,
                    style: themeProvider.getFontForCurrentLanguage(
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      fontSize: 14,
                      color: isSelected
                          ? Colors.white
                          : (isDarkMode
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
