import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../models/product.dart';
import '../providers/warranty_provider.dart';
import '../widgets/warranty_widgets.dart';
import 'warranty_detail_screen.dart';

class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({
    super.key,
    this.initialStatusFilter,
    required this.onOpenScan,
  });

  final WarrantyStatus? initialStatusFilter;
  final VoidCallback onOpenScan;

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  final _searchController = TextEditingController();
  WarrantyStatus? _statusFilter;
  String? _categoryFilter;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter;
  }

  @override
  void didUpdateWidget(covariant DevicesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatusFilter != oldWidget.initialStatusFilter) {
      _statusFilter = widget.initialStatusFilter;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final warningDays =
        ref.watch(reminderSettingsProvider).value?.daysBeforeExpiry ?? 30;

    return Scaffold(
      appBar: AppBar(title: const Text('Danh sách thiết bị')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên, serial, cửa hàng...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChipItem(
                  label: 'Tất cả TT',
                  selected: _statusFilter == null,
                  onTap: () => setState(() => _statusFilter = null),
                ),
                const SizedBox(width: 8),
                ...WarrantyStatus.values.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChipItem(
                      label: s.label,
                      selected: _statusFilter == s,
                      onTap: () => setState(() => _statusFilter = s),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChipItem(
                  label: 'Mọi loại',
                  selected: _categoryFilter == null,
                  onTap: () => setState(() => _categoryFilter = null),
                ),
                const SizedBox(width: 8),
                ...ProductCategories.all.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChipItem(
                      label: c,
                      selected: _categoryFilter == c,
                      onTap: () => setState(() => _categoryFilter = c),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: productsAsync.when(
              loading: () => const AppLoadingView(),
              error: (e, _) => AppErrorView(
                title: 'Không thể tải danh sách thiết bị',
                message: e.toString(),
                onRetry: () => ref.read(productsProvider.notifier).reload(),
              ),
              data: (items) {
                final filtered = items.where((p) {
                  if (_statusFilter != null &&
                      p.status(warningDays: warningDays) != _statusFilter) {
                    return false;
                  }
                  if (_categoryFilter != null && p.category != _categoryFilter) {
                    return false;
                  }
                  if (_query.isNotEmpty) {
                    final hay =
                        '${p.name} ${p.serialNumber} ${p.seller} ${p.category}'
                            .toLowerCase();
                    if (!hay.contains(_query)) return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return AppEmptyView(
                    title: 'Không tìm thấy thiết bị',
                    subtitle: 'Thử thay đổi bộ lọc hoặc quét thêm hóa đơn mới.',
                    icon: Icons.devices_other_outlined,
                    actionLabel: 'Quét hóa đơn',
                    onAction: widget.onOpenScan,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => ref.read(productsProvider.notifier).reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) {
                      final p = filtered[idx];
                      return ProductCard(
                        product: p,
                        warningDays: warningDays,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => WarrantyDetailScreen(productId: p.id),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      selectedColor: AppColors.primarySoft,
      labelStyle: TextStyle(
        color: selected ? AppColors.primaryDark : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
