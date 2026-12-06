import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/config/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../services/class_provider.dart';
import '../../common/skeleton_box.dart';
import '../../common/taptic_card.dart';
import '../../widgets/responsive_container.dart';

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
        color: context.secondaryAccent,
      ),
      _FeatureItem(
        title: l10n.highlightFeatureMaterialsTitle,
        subtitle: l10n.highlightFeatureMaterialsSubtitle,
        icon: Icons.menu_book_rounded,
        color: context.primaryAccent,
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
        color: const Color(0xFF8B5CF6),
      ),
      _FeatureItem(
        title: l10n.highlightFeatureDiscussionTitle,
        subtitle: l10n.highlightFeatureDiscussionSubtitle,
        icon: Icons.forum_rounded,
        color: context.secondaryAccent,
      ),
    ];

    final classProvider = context.watch<ClassProvider>();
    final showSkeleton = classProvider.isLoading && classProvider.availableActiveClasses.isEmpty;
    final isDesktop = ResponsiveContainer.isDesktop(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.stars_rounded, color: context.primaryAccent, size: 20),
            const SizedBox(width: 8),
            Text(
              l10n.dashboardHighlightFeaturesTitle,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
        SizedBox(height: isDesktop ? 12 : 10),
        if (showSkeleton)
          const DashboardGridSkeleton()
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: features.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: isDesktop ? 14 : 10,
              crossAxisSpacing: isDesktop ? 14 : 10,
              mainAxisExtent: isDesktop ? 108 : null,
              childAspectRatio: isDesktop ? 1.0 : 0.95,
            ),
            itemBuilder: (ctx, index) {
              final f = features[index];
              return _buildFeatureCard(context, f, index, isDesktop: isDesktop);
            },
          ),
      ],
    );
  }

  Widget _buildFeatureCard(
    BuildContext context,
    _FeatureItem item,
    int index, {
    required bool isDesktop,
  }) {
    if (isDesktop) {
      return _DesktopFeatureCard(
        key: Key('highlight_feature_$index'),
        item: item,
        onTap: () => _handleFeatureTapped(context, index),
      );
    }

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

class _DesktopFeatureCard extends StatefulWidget {
  final _FeatureItem item;
  final VoidCallback onTap;

  const _DesktopFeatureCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  State<_DesktopFeatureCard> createState() => _DesktopFeatureCardState();
}

class _DesktopFeatureCardState extends State<_DesktopFeatureCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final item = widget.item;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _isHovered && !disableAnimations ? -3 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isHovered ? item.color.withAlpha(130) : context.borderColor,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withAlpha(
                  context.isDarkMode ? (_isHovered ? 60 : 35) : (_isHovered ? 18 : 10),
                ),
                blurRadius: _isHovered ? 20 : 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.color.withAlpha(22),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.icon,
                  size: 22,
                  color: item.color,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondaryColor,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: _isHovered ? item.color : context.textSecondaryColor.withAlpha(160),
              ),
            ],
          ),
        ),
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
