import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/config/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/classroom.dart';
import '../../../services/class_provider.dart';
import '../main_shell.dart';

class ActiveClassSwitcher extends StatelessWidget {
  final VoidCallback? onCreateClassPressed;

  const ActiveClassSwitcher({
    super.key,
    this.onCreateClassPressed,
  });

  void _showClassPickerDialog(BuildContext context, ClassProvider classProvider, List<Classroom> classes) {
    final selectedId = classProvider.selectedClassId;

    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.swap_horiz_rounded, color: AppTheme.primary, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        l10n.activeClassPickerTitle,
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: classes.length,
                    itemBuilder: (ctx, index) {
                      final c = classes[index];
                      final isSelected = c.id == selectedId;
                      final isOwner = classProvider.ownedClasses.any((oc) => oc.id == c.id);
                      final roleLabel = isOwner ? l10n.activeClassRoleTeacher : l10n.activeClassRoleStudent;

                      return ListTile(
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppTheme.primary.withAlpha(25)
                                : ctx.surfaceColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? AppTheme.primary : ctx.borderColor,
                            ),
                          ),
                          child: Icon(
                            isOwner ? Icons.workspace_premium_rounded : Icons.school_outlined,
                            size: 18,
                            color: isSelected ? AppTheme.primary : ctx.textSecondaryColor,
                          ),
                        ),
                        title: Text(
                          c.name,
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? AppTheme.primary : ctx.textPrimaryColor,
                          ),
                        ),
                        subtitle: Text(
                          c.code.isNotEmpty
                              ? l10n.activeClassCodeSubtitle(c.code, roleLabel)
                              : roleLabel,
                          style: TextStyle(fontSize: 11, color: ctx.textSecondaryColor),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 20)
                            : null,
                        onTap: () {
                          classProvider.selectClass(c.id);
                          MainShell.activeClassId = c.id;
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final classProvider = context.watch<ClassProvider>();
    final activeClasses = classProvider.availableActiveClasses;

    // 1. Tidak ada kelas yang dapat diakses aktif
    if (activeClasses.isEmpty) {
      if (classProvider.pendingJoinedClasses.isNotEmpty) {
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.warning.withAlpha(20),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.warning.withAlpha(80)),
          ),
          child: Row(
            children: [
              const Icon(Icons.pending_actions_rounded, color: AppTheme.warning, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.activeClassPendingBanner,
                  style: TextStyle(fontSize: 12, color: context.textPrimaryColor),
                ),
              ),
            ],
          ),
        );
      }

      // Empty classes state
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withAlpha(15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.class_outlined, size: 20, color: AppTheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.activeClassEmptyTitle,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.activeClassEmptyDesc,
                    style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => context.push(AppConstants.joinClassRoute),
              icon: const Icon(Icons.key_rounded, size: 14),
              label: Text(l10n.activeClassJoinBtn, style: const TextStyle(fontSize: 11)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(60, 32),
              ),
            ),
          ],
        ),
      );
    }

    // Ambil kelas aktif yang sedang dipilih, atau kelas pertama jika belum dipilih
    Classroom? currentClass;
    if (classProvider.selectedClassId != null) {
      try {
        currentClass = activeClasses.firstWhere((c) => c.id == classProvider.selectedClassId);
      } catch (_) {
        currentClass = activeClasses.first;
      }
    } else {
      currentClass = activeClasses.first;
    }

    final isOwner = classProvider.ownedClasses.any((oc) => oc.id == currentClass?.id);
    final isMultiClass = activeClasses.length > 1;

    // 2. Tampilan Switcher Kelas Aktif
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isMultiClass ? AppTheme.primary.withAlpha(70) : context.borderColor),
        boxShadow: [
          BoxShadow(
            color: context.isDarkMode ? Colors.black26 : const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: isMultiClass
              ? () => _showClassPickerDialog(context, classProvider, activeClasses)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isOwner ? Icons.workspace_premium_rounded : Icons.school_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withAlpha(20),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              l10n.activeClassHeader,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          if (currentClass.code.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                currentClass.code,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: context.textSecondaryColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        currentClass.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isMultiClass) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withAlpha(15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.activeClassSwitchBtn,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: context.primaryColor,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 14,
                          color: context.primaryColor,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
