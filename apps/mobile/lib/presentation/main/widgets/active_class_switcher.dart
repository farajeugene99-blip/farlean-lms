import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/config/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/classroom.dart';
import '../../../services/class_provider.dart';
import '../../widgets/app_liquid_glass.dart';
import '../../widgets/responsive_container.dart';
import '../main_shell.dart';

class ActiveClassSwitcher extends StatelessWidget {
  final VoidCallback? onCreateClassPressed;
  final EdgeInsetsGeometry? margin;

  const ActiveClassSwitcher({
    super.key,
    this.onCreateClassPressed,
    this.margin,
  });

  /// Membuka pemilih kelas aktif dari widget lain (mis. Desktop Hero Banner).
  static void showPicker(BuildContext context) {
    final classProvider = context.read<ClassProvider>();
    final activeClasses = classProvider.availableActiveClasses;
    if (activeClasses.length <= 1) return;
    const ActiveClassSwitcher()._showClassPickerDialog(context, classProvider, activeClasses);
  }

  void _showClassPickerDialog(BuildContext context, ClassProvider classProvider, List<Classroom> classes) {
    final selectedId = classProvider.selectedClassId;
    final isDesktop = ResponsiveContainer.isDesktop(context);

    if (isDesktop) {
      showDialog<void>(
        context: context,
        builder: (ctx) {
          final l10n = AppLocalizations.of(ctx);
          final isDark = ctx.isDarkMode;
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spaceXl,
              vertical: AppTheme.spaceXxl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
              child: AppLiquidGlassPanel(
                opaqueDialog: true,
                enableGlow: true,
                borderRadius: AppTheme.radiusGlass,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppTheme.surfaceVariantDark
                                  : AppTheme.primarySoft,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusMd),
                            ),
                            child: Icon(
                              Icons.swap_horiz_rounded,
                              color: ctx.primaryAccent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.activeClassPickerTitle,
                              style: Theme.of(ctx).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: ctx.textPrimaryColor,
                                  ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: ctx.textSecondaryColor,
                            ),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: ctx.borderColor.withValues(alpha: 0.65),
                    ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(14),
                        itemCount: classes.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppTheme.spaceSm),
                        itemBuilder: (ctx, index) {
                          final c = classes[index];
                          final isSelected = c.id == selectedId;
                          final isOwner = classProvider.ownedClasses.any(
                            (oc) => oc.id == c.id,
                          );
                          final roleLabel = isOwner
                              ? l10n.activeClassRoleTeacher
                              : l10n.activeClassRoleStudent;

                          return _DesktopClassPickerRow(
                            classroom: c,
                            roleLabel: roleLabel,
                            isOwner: isOwner,
                            isSelected: isSelected,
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
            ),
          );
        },
      );
      return;
    }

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
                      Icon(Icons.swap_horiz_rounded, color: ctx.primaryAccent, size: 22),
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
                                ? ctx.primaryAccent.withAlpha(25)
                                : ctx.surfaceColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? ctx.primaryAccent : ctx.borderColor,
                            ),
                          ),
                          child: Icon(
                            isOwner ? Icons.workspace_premium_rounded : Icons.school_outlined,
                            size: 18,
                            color: isSelected ? ctx.primaryAccent : ctx.textSecondaryColor,
                          ),
                        ),
                        title: Text(
                          c.name,
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? ctx.primaryAccent : ctx.textPrimaryColor,
                          ),
                        ),
                        subtitle: Text(
                          c.code.isNotEmpty
                              ? l10n.activeClassCodeSubtitle(c.code, roleLabel)
                              : roleLabel,
                          style: TextStyle(fontSize: 11, color: ctx.textSecondaryColor),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: ctx.primaryAccent, size: 20)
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
          margin: margin ?? const EdgeInsets.only(bottom: 16),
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
        margin: margin ?? const EdgeInsets.only(bottom: 16),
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

    // 2. Tampilan Switcher Kelas Aktif (Liquid Glass Chrome di Desktop, Solid di Mobile)
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final switcherInner = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: context.isDarkMode
                ? AppTheme.surfaceVariantDark
                : AppTheme.primarySoft,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          ),
          child: Icon(
            isOwner ? Icons.workspace_premium_rounded : Icons.school_rounded,
            size: 18,
            color: context.primaryAccent,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.isDarkMode
                          ? AppTheme.surfaceVariantDark
                          : AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    ),
                    child: Text(
                      l10n.activeClassHeader,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: context.primaryAccent,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  if (currentClass.code.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        currentClass.code,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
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
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor,
                ),
              ),
            ],
          ),
        ),
        if (isMultiClass) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primary, AppTheme.primaryStrong],
              ),
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.activeClassSwitchBtn,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.unfold_more_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ],
      ],
    );

    if (isDesktop) {
      return AppLiquidGlassPanel(
        margin: margin ?? const EdgeInsets.only(bottom: 16),
        borderRadius: AppTheme.radiusGlass,
        isSelected: isMultiClass,
        interactive: isMultiClass,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: isMultiClass
            ? () => _showClassPickerDialog(context, classProvider, activeClasses)
            : null,
        child: switcherInner,
      );
    }

    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(
          color: isMultiClass ? context.strongBorderColor : context.borderColor,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          onTap: isMultiClass
              ? () => _showClassPickerDialog(
                    context,
                    classProvider,
                    activeClasses,
                  )
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: switcherInner,
          ),
        ),
      ),
    );
  }
}

class _DesktopClassPickerRow extends StatefulWidget {
  final Classroom classroom;
  final String roleLabel;
  final bool isOwner;
  final bool isSelected;
  final VoidCallback onTap;

  const _DesktopClassPickerRow({
    required this.classroom,
    required this.roleLabel,
    required this.isOwner,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_DesktopClassPickerRow> createState() => _DesktopClassPickerRowState();
}

class _DesktopClassPickerRowState extends State<_DesktopClassPickerRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final isDark = context.isDarkMode;
    final accent = context.primaryAccent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? (isDark ? AppTheme.surfaceVariantDark : AppTheme.surfaceSky)
                : context.solidContentColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: widget.isSelected
                  ? AppTheme.primary
                  : (_hovered ? AppTheme.primary : context.borderColor),
              width: widget.isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: widget.isSelected
                      ? accent.withAlpha(isDark ? 40 : 22)
                      : context.surfaceColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.isSelected ? accent.withAlpha(110) : context.borderColor,
                  ),
                ),
                child: Icon(
                  widget.isOwner ? Icons.workspace_premium_rounded : Icons.school_outlined,
                  size: 18,
                  color: widget.isSelected ? accent : context.textSecondaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.classroom.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: widget.isSelected ? FontWeight.w700 : FontWeight.w600,
                        color: widget.isSelected ? accent : context.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.classroom.code.isNotEmpty
                          ? l10n.activeClassCodeSubtitle(widget.classroom.code, widget.roleLabel)
                          : widget.roleLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.isSelected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, color: accent, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
