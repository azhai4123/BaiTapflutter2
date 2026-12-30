import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';
import '../models/claim.dart';
import '../models/product.dart';
import '../providers/warranty_provider.dart';
import '../services/notification_service.dart';
import '../widgets/warranty_widgets.dart';

class ClaimsScreen extends ConsumerWidget {
  const ClaimsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claimsAsync = ref.watch(claimsProvider);
    final products = ref.watch(productsProvider).value ?? [];
    final settings = ref.watch(reminderSettingsProvider).value ??
        const WarrantyReminderSettings();
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yêu cầu bảo hành'),
        actions: [
          IconButton(
            tooltip: 'Tạo yêu cầu bảo hành mới',
            onPressed: products.isEmpty
                ? null
                : () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CreateClaimSheetPage(),
                      ),
                    );
                  },
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // Cấu hình nhắc hạn bảo hành
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nhắc trước khi hết bảo hành',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Gửi thông báo lúc 09:00 sáng',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: settings.enabled,
                        activeThumbColor: AppColors.primary,
                        onChanged: (v) {
                          ref
                              .read(reminderSettingsProvider.notifier)
                              .updateSettings(settings.copyWith(enabled: v));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [7, 15, 30].map((d) {
                      return ChoiceChip(
                        label: Text('Trước $d ngày'),
                        selected: settings.daysBeforeExpiry == d,
                        onSelected: settings.enabled
                            ? (_) {
                                ref
                                    .read(reminderSettingsProvider.notifier)
                                    .updateSettings(
                                        settings.copyWith(daysBeforeExpiry: d));
                              }
                            : null,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: products.isEmpty
                          ? null
                          : () async {
                              final target = products.first;
                              await NotificationService.showTestReminder(target);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Nhắc hạn: ${target.emoji} ${target.name} (${target.remainingLabel()})',
                                    ),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.notifications_active_outlined, size: 18),
                      label: const Text('Gửi nhắc hạn thử nghiệm'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Hồ sơ yêu cầu bảo hành',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                onPressed: products.isEmpty
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CreateClaimSheetPage(),
                          ),
                        );
                      },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tạo mới'),
              ),
            ],
          ),
          const SizedBox(height: 6),

          claimsAsync.when(
            loading: () => const AppLoadingView(),
            error: (e, _) => AppErrorView(
              title: 'Lỗi tải yêu cầu bảo hành',
              message: e.toString(),
            ),
            data: (claims) {
              if (claims.isEmpty) {
                return const AppEmptyView(
                  title: 'Chưa có yêu cầu bảo hành',
                  subtitle:
                      'Chọn thiết bị để tạo bản nháp và xuất hồ sơ gửi cửa hàng/CSKH.',
                  icon: Icons.support_agent_outlined,
                );
              }
              return Column(
                children: claims.map((claim) {
                  Product? product;
                  for (final p in products) {
                    if (p.id == claim.productId) {
                      product = p;
                      break;
                    }
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(product?.emoji ?? '📦',
                                    style: const TextStyle(fontSize: 22)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    product?.name ?? 'Thiết bị',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: claim.status == ClaimStatus.confirmed
                                        ? AppColors.activeBg
                                        : AppColors.primarySoft,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    claim.status.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: claim.status == ClaimStatus.confirmed
                                          ? AppColors.active
                                          : AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              claim.issue,
                              style: const TextStyle(
                                  fontSize: 13, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tạo lúc: ${dateFmt.format(claim.createdAt)} • ${claim.attachedImagePaths.length} ảnh đính kèm',
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: product == null
                                      ? null
                                      : () => _exportSummary(
                                          context, ref, product!, claim),
                                  icon: const Icon(Icons.share_outlined, size: 16),
                                  label: const Text('Xuất hồ sơ'),
                                ),
                                const SizedBox(width: 8),
                                if (claim.status != ClaimStatus.confirmed)
                                  TextButton(
                                    onPressed: () {
                                      ref
                                          .read(claimsProvider.notifier)
                                          .updateClaimStatus(
                                              claim, ClaimStatus.confirmed);
                                    },
                                    child: const Text('Đánh dấu đã gửi'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  void _exportSummary(
    BuildContext context,
    WidgetRef ref,
    Product product,
    WarrantyClaim claim,
  ) {
    final df = DateFormat('dd/MM/yyyy');
    final text = '''
HỒ SƠ YÊU CẦU BẢO HÀNH - WARRANTYBOX
----------------------------------------
Sản phẩm: ${product.name} (${product.category})
Số serial: ${product.serialNumber.isEmpty ? "Chưa rõ" : product.serialNumber}
Ngày mua: ${df.format(product.purchaseDate)}
Hạn bảo hành: ${df.format(product.warrantyEndDate)} (${product.warrantyMonths} tháng)
Cửa hàng/Nơi bán: ${product.seller}
Mô tả lỗi: ${claim.issue}
Ảnh đính kèm: ${claim.attachedImagePaths.length} ảnh
''';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xuất hồ sơ bảo hành'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Ứng dụng không tự động gửi khi bạn chưa xác nhận. Hãy sao chép nội dung bên dưới để gửi cửa hàng/CSKH:',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  text,
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đã sao chép hồ sơ yêu cầu bảo hành!')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Sao chép hồ sơ'),
          ),
        ],
      ),
    );
  }
}

class CreateClaimSheetPage extends ConsumerStatefulWidget {
  const CreateClaimSheetPage({super.key, this.initialProductId});
  final String? initialProductId;

  @override
  ConsumerState<CreateClaimSheetPage> createState() => _CreateClaimSheetPageState();
}

class _CreateClaimSheetPageState extends ConsumerState<CreateClaimSheetPage> {
  final _formKey = GlobalKey<FormState>();
  final _issueController = TextEditingController();
  String? _selectedProductId;
  final List<String> _imagePaths = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedProductId = widget.initialProductId;
  }

  @override
  void dispose() {
    _issueController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage();
    if (picked.isNotEmpty) {
      setState(() => _imagePaths.addAll(picked.map((e) => e.path)));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProductId == null) return;

    setState(() => _isSaving = true);
    try {
      await ref.read(claimsProvider.notifier).createClaim(
            productId: _selectedProductId!,
            issue: _issueController.text.trim(),
            attachedImagePaths: _imagePaths,
            status: ClaimStatus.ready,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã tạo bản nháp hồ sơ bảo hành (chưa tự gửi cho cửa hàng).'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider).value ?? [];
    _selectedProductId ??= products.isNotEmpty ? products.first.id : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Tạo yêu cầu bảo hành')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Lưu ý: WarrantyBox tạo hồ sơ nháp để bạn rà soát và xuất gửi cửa hàng/CSKH — không tự động gửi đi.',
                style: TextStyle(fontSize: 12, color: AppColors.primaryDark),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedProductId,
              decoration: const InputDecoration(labelText: 'Chọn thiết bị *'),
              items: products
                  .map((p) => DropdownMenuItem(
                        value: p.id,
                        child: Text('${p.emoji} ${p.name}'),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedProductId = v),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _issueController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Mô tả lỗi ngắn gọn *',
                hintText: 'Ví dụ: Màn hình xuất hiện sọc xanh, pin sụt nhanh...',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Vui lòng mô tả tình trạng lỗi'
                  : null,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(
                _imagePaths.isEmpty
                    ? 'Đính kèm ảnh lỗi / hóa đơn'
                    : 'Đã đính kèm ${_imagePaths.length} ảnh (thêm)',
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isSaving ? null : _submit,
              icon: const Icon(Icons.assignment_turned_in_outlined),
              label: Text(_isSaving ? 'Đang tạo...' : 'Tạo hồ sơ bảo hành'),
            ),
          ],
        ),
      ),
    );
  }
}
