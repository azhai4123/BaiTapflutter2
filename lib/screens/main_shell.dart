import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../models/product.dart';
import '../providers/warranty_provider.dart';
import '../services/notification_service.dart';
import 'claims_screen.dart';
import 'dashboard_screen.dart';
import 'devices_screen.dart';
import 'scan_document_screen.dart';
import 'warranty_detail_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;
  WarrantyStatus? _deviceStatusFilter;
  bool _syncedOnce = false;

  void _openScan() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScanDocumentScreen(
          onSaved: () {
            if (!mounted) return;
            setState(() => _index = 0);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Đã lưu hồ sơ thiết bị và cập nhật nhắc hạn bảo hành!'),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openDevicesWithFilter(WarrantyStatus? filter) {
    setState(() {
      _deviceStatusFilter = filter;
      _index = 1;
    });
  }

  void _openClaims() {
    setState(() => _index = 2);
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider).value;
    final settings = ref.watch(reminderSettingsProvider).value;
    if (!_syncedOnce && products != null && settings != null) {
      _syncedOnce = true;
      Future.microtask(() {
        NotificationService.syncWarrantyReminders(
          products: products,
          settings: settings,
        );
      });
    }

    final pages = [
      DashboardScreen(
        onOpenScan: _openScan,
        onOpenDevicesFilter: _openDevicesWithFilter,
        onOpenClaims: _openClaims,
      ),
      DevicesScreen(
        initialStatusFilter: _deviceStatusFilter,
        onOpenScan: _openScan,
      ),
      const ClaimsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openScan,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.document_scanner_rounded),
        label: const Text('Quét hóa đơn', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: BottomAppBar(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: 'Trang chủ',
              selected: _index == 0,
              onTap: () => setState(() => _index = 0),
            ),
            const SizedBox(width: 120),
            _NavItem(
              icon: Icons.devices_other_outlined,
              selectedIcon: Icons.devices_other_rounded,
              label: 'Thiết bị',
              selected: _index == 1,
              onTap: () => setState(() => _index = 1),
            ),
            _NavItem(
              icon: Icons.support_agent_outlined,
              selectedIcon: Icons.support_agent_rounded,
              label: 'Bảo hành',
              selected: _index == 2,
              onTap: () => setState(() => _index = 2),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? selectedIcon : icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void openWarrantyFromNotification(String? productId) {
  if (productId == null || productId.isEmpty) return;
  rootNavigatorKey.currentState?.push(
    MaterialPageRoute(
      builder: (_) => WarrantyDetailScreen(productId: productId),
    ),
  );
}
