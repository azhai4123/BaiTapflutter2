import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../models/product.dart';
import '../providers/warranty_provider.dart';
import '../widgets/warranty_widgets.dart';
import 'warranty_detail_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.onOpenScan,
    required this.onOpenDevicesFilter,
    required this.onOpenClaims,
  });

  final VoidCallback onOpenScan;
  final void Function(WarrantyStatus? status) onOpenDevicesFilter;
  final VoidCallback onOpenClaims;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final stats = ref.watch(warrantyStatsProvider);
    final warningDays =
        ref.watch(reminderSettingsProvider).value?.daysBeforeExpiry ?? 30;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Text('WarrantyBox'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Yêu cầu bảo hành & nhắc hạn',
            onPressed: onOpenClaims,
            icon: Badge(
              isLabelVisible: stats.expiringSoonCount > 0,
              label: Text('${stats.expiringSoonCount}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: productsAsync.when(
        loading: () => const AppLoadingView(message: 'Đang tải ví bảo hành...'),
        error: (err, _) => AppErrorView(
          title: 'Không thể tải dữ liệu',
          message: err.toString(),
          onRetry: () => ref.read(productsProvider.notifier).reload(),
        ),
        data: (items) {
          return RefreshIndicator(
            onRefresh: () => ref.read(productsProvider.notifier).reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                _HeroCard(
                  icon: Icons.devices_other_rounded,
                  iconColor: AppColors.primary,
                  bgColor: AppColors.primarySoft,
                  title: 'Thiết bị của tôi',
                  subtitle: '${stats.totalCount} thiết bị • ${stats.activeCount} đang còn hạn',
                  count: stats.totalCount,
                  onTap: () => onOpenDevicesFilter(null),
                ),
                const SizedBox(height: 10),
                _HeroCard(
                  icon: Icons.warning_amber_rounded,
                  iconColor: AppColors.warning,
                  bgColor: AppColors.warningBg,
                  title: 'Sắp hết bảo hành',
                  subtitle: 'Còn dưới $warningDays ngày bảo hành',
                  count: stats.expiringSoonCount,
                  onTap: () => onOpenDevicesFilter(WarrantyStatus.expiringSoon),
                ),
                const SizedBox(height: 14),

                // Camera-first Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Số hóa hóa đơn trong 1 chạm',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Chụp hóa đơn/phiếu BH để tự trích xuất serial, ngày mua và hạn.',
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: onOpenScan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryDark,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('Quét'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Thiết bị gần đây',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => onOpenDevicesFilter(null),
                      child: const Text('Xem tất cả'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                if (items.isEmpty)
                  AppEmptyView(
                    title: 'Chưa có thiết bị nào',
                    subtitle: 'Chụp hóa đơn hoặc phiếu bảo hành đầu tiên của bạn.',
                    actionLabel: 'Quét hóa đơn',
                    onAction: onOpenScan,
                  )
                else
                  ...items.take(5).map(
                        (product) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ProductCard(
                            product: product,
                            warningDays: warningDays,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => WarrantyDetailScreen(productId: product.id),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String title;
  final String subtitle;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: iconColor.withValues(alpha: 0.18)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                '$count',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: iconColor),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
