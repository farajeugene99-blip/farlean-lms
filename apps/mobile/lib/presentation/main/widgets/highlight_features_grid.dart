import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/config/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../services/class_provider.dart';
import '../../common/skeleton_box.dart';
import '../../common/taptic_card.dart';

class HighlightFeaturesGrid extends StatelessWidget {
  const HighlightFeaturesGrid({super.key});

  void _handleFeatureTapped(BuildContext context, int featureIndex) {
    final classProvider = context.read<ClassProvider>();
    final targetClassId = classProvider.selectedClassId ??
        (classProvider.availableActiveClasses.length == 1
            ? classProvider.availableActiveClasses.first.id
            : null);

    // Semua 6 Fitur Pembelajaran terikat kelas aktif
    if (targetClassId == null || targetClassId.isEmpty || targetClassId == 'default_class') {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.dashboardHighlightSelectClassPrompt),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    switch (featureIndex) {
      case 0: // Pretest
        classProvider.setActiveModuleFilter('pretest');
        context.go('${AppConstants.materiRoute}?classId=$targetClassId');
        break;
      case 1: // Materi
        classProvider.setActiveModuleFilter('all');
        context.go('${AppConstants.materiRoute}?classId=$targetClassId');
        break;
      case 2: // Video
        classProvider.setActiveModuleFilter('video');
        context.go('${AppConstants.materiRoute}?classId=$targetClassId');
        break;
      case 3: // Tugas
        classProvider.setActiveModuleFilter('assignment');
        context.go('${AppConstants.materiRoute}?classId=$targetClassId');
        break;
      case 4: // Posttest
        classProvider.setActiveModuleFilter('posttest');
        context.go('${AppConstants.materiRoute}?classId=$targetClassId');
        break;
      case 5: // Diskusi
        context.go('${AppConstants.diskusiRoute}?classId=$targetClassId');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final features = [
      _FeatureItem(
        title: l10n.highlightFeaturePretestTitle,
        subtitle: l10n.highlightFeaturePretestSubtitle,
        icon: Icons.quiz_outlined,
        color: AppTheme.secondary,
      ),
      _FeatureItem(
        title: l10n.highlightFeatureMaterialsTitle,
        subtitle: l10n.highlightFeatureMaterialsSubtitle,
        icon: Icons.menu_book_rounded,
        color: AppTheme.primary,
      ),
      _FeatureItem(
        title: l10n.highlightFeatureVideoTitle,
        subtitle: l10n.highlightFeatureVideoSubtitle,
        icon: Icons.play_circle_outline_rounded,
        color: const Color(0xFFEF4444),
      ),
      _FeatureItem(
        title: l10n.highlightFeatureAssignmentTitle,
        subtitle: l10n.highlightFeatureAssignmentSubtitle,
        icon: Icons.task_alt_rounded,
        color: const Color(0xFF0284C7),
      ),
      _FeatureItem(
        title: l10n.highlightFeaturePosttestTitle,
        subtitle: l10n.highlightFeaturePosttestSubtitle,
        icon: Icons.assignment_turned_in_rounded,
        color: const Color(0xFF7C3AED),
      ),
      _FeatureItem(
        title: l10n.highlightFeatureDiscussionTitle,
        subtitle: l10n.highlightFeatureDiscussionSubtitle,
        icon: Icons.forum_rounded,
        color: const Color(0xFF0D9488),
      ),
    ];

    final classProvider = context.watch<ClassProvider>();
    final showSkeleton = classProvider.isLoading && classProvider.availableActiveClasses.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.stars_rounded, color: AppTheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              l10n.dashboardHighlightFeaturesTitle,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (showSkeleton)
          const DashboardGridSkeleton()
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: features.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (ctx, index) {
              final f = features[index];
              return _buildFeatureCard(context, f, index);
            },
          ),
      ],
    );
  }

  Widget _buildFeatureCard(BuildContext context, _FeatureItem item, int index) {
    return TapticCard(
      key: Key('highlight_feature_$index'),
      onTap: () => _handleFeatureTapped(context, index),
      scaleDown: 0.95,
      glowColor: item.color.withAlpha(36),
      borderRadius: BorderRadius.circular(14),
      backgroundColor: context.surfaceColor,
      border: Border.all(color: context.borderColor),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: item.color.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: Icon(
              item.icon,
              size: 20,
              color: item.color,
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.subtitle,
              style: TextStyle(
                fontSize: 9.5,
                color: context.textSecondaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _FeatureItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}
