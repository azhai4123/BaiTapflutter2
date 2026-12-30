import 'dart:io' show File;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';
import '../models/document.dart';
import '../models/ocr_result.dart';
import '../models/product.dart';
import '../providers/warranty_provider.dart';
import '../widgets/warranty_widgets.dart';
import 'claims_screen.dart';
import 'ocr_confirm_product_screen.dart';

class WarrantyDetailScreen extends ConsumerWidget {
  const WarrantyDetailScreen({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider).value ?? [];
    final docs = (ref.watch(documentsProvider).value ?? [])
        .where((d) => d.productId == productId)
        .toList();
    final warningDays =
        ref.watch(reminderSettingsProvider).value?.daysBeforeExpiry ?? 30;

    final idx = products.indexWhere((e) => e.id == productId);
    if (idx < 0) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết bảo hành')),
        body: const Center(child: Text('Thiết bị không còn tồn tại.')),
      );
    }

    final product = products[idx];
    final status = product.status(warningDays: warningDays);
    final dateFmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết bảo hành'),
        actions: [
          IconButton(
            tooltip: 'Chỉnh sửa',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OcrConfirmProductScreen(
                    ocrResult: WarrantyOcrResult(
                      rawText: '',
                      confidence: product.ocrConfidence,
                    ),
                    existingProduct: product,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Xóa thiết bị',
            onPressed: () => _confirmDelete(context, ref, product),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.warning),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Center(
                      child: Text(product.emoji, style: const TextStyle(fontSize: 36)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        WarrantyStatusBadge(
                          status: status,
                          customText: '${status.label} • ${product.remainingLabel()}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.calendar_today_rounded,
                    label: 'Ngày mua',
                    value: dateFmt.format(product.purchaseDate),
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    icon: Icons.verified_user_outlined,
                    label: 'Hạn bảo hành (${product.warrantyMonths} tháng)',
                    value: '${dateFmt.format(product.warrantyEndDate)} (${product.remainingLabel()})',
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      const Icon(Icons.qr_code_2_rounded, size: 20, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Số serial (S/N)',
                              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              product.serialNumber.isEmpty
                                  ? 'Chưa cập nhật'
                                  : product.serialNumber,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      if (product.serialNumber.isNotEmpty)
                        IconButton(
                          tooltip: 'Sao chép số serial',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: product.serialNumber));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Đã sao chép số serial!')),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 19),
                        ),
                    ],
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    icon: Icons.store_mall_directory_outlined,
                    label: 'Cửa hàng / Nơi bán',
                    value: product.seller,
                  ),
                  if (product.notes != null && product.notes!.isNotEmpty) ...[
                    const Divider(height: 22),
                    _InfoRow(
                      icon: Icons.notes_rounded,
                      label: 'Ghi chú',
                      value: product.notes!,
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Hóa đơn & chứng từ gốc',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                onPressed: () => _addDocumentPhoto(context, ref, product.id),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('Thêm ảnh'),
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (docs.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'Chưa có ảnh chứng từ đính kèm. Bấm "Thêm ảnh" để lưu hóa đơn/tem serial đối chiếu.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            )
          else
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: docs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (ctx, i) {
                  final d = docs[i];
                  final isLocalFile = !kIsWeb &&
                      !d.filePath.startsWith('demo://') &&
                      File(d.filePath).existsSync();
                  return Container(
                    width: 140,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: isLocalFile
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(File(d.filePath), fit: BoxFit.cover),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.receipt_long_rounded,
                                  color: AppColors.primary, size: 32),
                              const SizedBox(height: 6),
                              Text(
                                d.type.label,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              if (d.caption != null)
                                Text(
                                  d.caption!,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 10, color: AppColors.textMuted),
                                ),
                            ],
                          ),
                  );
                },
              ),
            ),

          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CreateClaimSheetPage(initialProductId: product.id),
                ),
              );
            },
            icon: const Icon(Icons.support_agent_rounded),
            label: const Text('Yêu cầu bảo hành'),
          ),
        ],
      ),
    );
  }

  Future<void> _addDocumentPhoto(
    BuildContext context,
    WidgetRef ref,
    String productId,
  ) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    await ref.read(documentsProvider.notifier).addDocument(
          productId: productId,
          type: DocumentType.invoice,
          filePath: picked.path,
          caption: 'Ảnh bổ sung ngày ${DateFormat('dd/MM').format(DateTime.now())}',
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đính kèm chứng từ gốc!')),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Product product,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa thiết bị?'),
        content: Text('Xóa "${product.name}" cùng toàn bộ chứng từ liên quan?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.warning),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(productsProvider.notifier).deleteProduct(product.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
