import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/app_theme.dart';

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final ShapeBorder? shape;

  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.shape,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey.shade800 : Colors.grey.shade200;
    final highlightColor = isDark ? Colors.grey.shade700 : Colors.grey.shade50;

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      period: const Duration(milliseconds: 1200),
      child: Container(
        width: width,
        height: height,
        decoration: shape != null
            ? ShapeDecoration(color: baseColor, shape: shape!)
            : BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(borderRadius),
              ),
      ),
    );
  }
}

/// Shimmer Skeleton khusus untuk layar Pembaca Dokumen
class DocumentReaderSkeleton extends StatelessWidget {
  const DocumentReaderSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header Badges Skeleton
          Row(
            children: const [
              SkeletonBox(width: 50, height: 20, borderRadius: 6),
              SizedBox(width: 8),
              SkeletonBox(width: 80, height: 20, borderRadius: 6),
            ],
          ),
          const SizedBox(height: 16),

          // 2. Catatan Pengajar Skeleton
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Row(
                  children: [
                    SkeletonBox(width: 20, height: 20, borderRadius: 4),
                    SizedBox(width: 8),
                    SkeletonBox(width: 120, height: 16, borderRadius: 4),
                  ],
                ),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 14, borderRadius: 4),
                SizedBox(height: 6),
                SkeletonBox(width: 220, height: 14, borderRadius: 4),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Kartu Dokumen Utama Skeleton
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor, width: 1.2),
            ),
            child: Column(
              children: [
                const SkeletonBox(width: 64, height: 64, borderRadius: 16),
                const SizedBox(height: 16),
                const SkeletonBox(width: 180, height: 18, borderRadius: 4),
                const SizedBox(height: 8),
                const SkeletonBox(width: 70, height: 14, borderRadius: 4),
                const SizedBox(height: 24),
                // Dua tombol berdampingan skeleton
                Row(
                  children: const [
                    Expanded(
                      child: SkeletonBox(height: 44, borderRadius: 12),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: SkeletonBox(height: 44, borderRadius: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmer Skeleton untuk Grid Menu Fitur Sorotan
class DashboardGridSkeleton extends StatelessWidget {
  const DashboardGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.95,
      ),
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.borderColor),
          ),
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              SkeletonBox(width: 36, height: 36, borderRadius: 18),
              SizedBox(height: 8),
              SkeletonBox(width: 50, height: 12, borderRadius: 4),
              SizedBox(height: 4),
              SkeletonBox(width: 65, height: 10, borderRadius: 3),
            ],
          ),
        );
      },
    );
  }
}
