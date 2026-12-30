import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../app/theme.dart';
import '../models/ocr_result.dart';
import '../models/product.dart';
import '../providers/warranty_provider.dart';
import '../services/ocr_service.dart';

class OcrConfirmProductScreen extends ConsumerStatefulWidget {
  const OcrConfirmProductScreen({
    super.key,
    required this.ocrResult,
    this.existingProduct,
  });

  final WarrantyOcrResult ocrResult;
  final Product? existingProduct;

  @override
  ConsumerState<OcrConfirmProductScreen> createState() =>
      _OcrConfirmProductScreenState();
}

class _OcrConfirmProductScreenState
    extends ConsumerState<OcrConfirmProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _serialController;
  late final TextEditingController _sellerController;
  late final TextEditingController _notesController;

  late String _category;
  late String _emoji;
  DateTime? _purchaseDate;
  int? _warrantyMonths;
  DateTime? _endDate;
  bool _isSaving = false;

  static const _emojis = ['💻', '🎧', '📱', '☕', '🖥️', '🔊', '📦'];
  static const _monthPresets = [6, 12, 24, 36];

  @override
  void initState() {
    super.initState();
    final ex = widget.existingProduct;
    final ocr = widget.ocrResult;

    _nameController = TextEditingController(text: ex?.name ?? ocr.productName ?? '');
    _serialController = TextEditingController(text: ex?.serialNumber ?? ocr.serialNumber ?? '');
    _sellerController = TextEditingController(text: ex?.seller ?? ocr.seller ?? '');
    _notesController = TextEditingController(text: ex?.notes ?? '');

    _category = ex?.category ?? ocr.category;
    if (!ProductCategories.all.contains(_category)) {
      _category = ProductCategories.all.first;
    }
    _emoji = ex?.emoji ?? ocr.emoji;
    _purchaseDate = ex?.purchaseDate ?? ocr.purchaseDate;
    _warrantyMonths = ex?.warrantyMonths ?? ocr.warrantyMonths;
    _endDate = ex?.warrantyEndDate ?? ocr.warrantyEndDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _serialController.dispose();
    _sellerController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _recalcEndDate() {
    if (_purchaseDate != null && _warrantyMonths != null) {
      _endDate = WarrantyOcrParser.addMonths(_purchaseDate!, _warrantyMonths!);
    }
  }

  Future<void> _pickPurchaseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now.add(const Duration(days: 1)),
      helpText: 'Chọn ngày mua trên hóa đơn',
    );
    if (picked != null) {
      setState(() {
        _purchaseDate = picked;
        _recalcEndDate();
      });
    }
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? now.add(const Duration(days: 365)),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 15),
      helpText: 'Xác nhận ngày hết hạn bảo hành',
    );
    if (picked != null) {
      setState(() => _endDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_purchaseDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng xác nhận ngày mua và ngày hết hạn bảo hành trước khi lưu.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final notifier = ref.read(productsProvider.notifier);
      if (widget.existingProduct != null) {
        await notifier.updateProduct(
          widget.existingProduct!.copyWith(
            name: _nameController.text.trim(),
            category: _category,
            purchaseDate: _purchaseDate!,
            warrantyMonths: _warrantyMonths ?? 12,
            warrantyEndDate: _endDate!,
            serialNumber: _serialController.text.trim(),
            seller: _sellerController.text.trim().isEmpty
                ? 'Chưa cập nhật'
                : _sellerController.text.trim(),
            emoji: _emoji,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            isEndDateConfirmed: true,
          ),
        );
      } else {
        final product = Product(
          id: const Uuid().v4(),
          name: _nameController.text.trim(),
          category: _category,
          purchaseDate: _purchaseDate!,
          warrantyMonths: _warrantyMonths ?? 12,
          warrantyEndDate: _endDate!,
          serialNumber: _serialController.text.trim(),
          seller: _sellerController.text.trim().isEmpty
              ? 'Chưa cập nhật'
              : _sellerController.text.trim(),
          imagePath: widget.ocrResult.photoPaths.isNotEmpty
              ? widget.ocrResult.photoPaths.first
              : null,
          emoji: _emoji,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          ocrConfidence: widget.ocrResult.confidence,
          isEndDateConfirmed: true,
          createdAt: DateTime.now(),
        );
        await notifier.addProduct(
          product: product,
          documentPaths: widget.ocrResult.photoPaths,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ocr = widget.ocrResult;
    final dateFmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingProduct != null ? 'Chỉnh sửa thiết bị' : 'Xác nhận hồ sơ OCR',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (ocr.hasWarning && widget.existingProduct == null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ocr.errorType == OcrErrorType.blurryImage ||
                          ocr.errorType == OcrErrorType.invalidDate
                      ? AppColors.warningBg
                      : AppColors.cautionBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: ocr.errorType == OcrErrorType.blurryImage ||
                              ocr.errorType == OcrErrorType.invalidDate
                          ? AppColors.warning
                          : AppColors.caution,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ocr.warningMessage ?? 'Vui lòng rà soát lại thông tin trước khi lưu.',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (widget.existingProduct == null && ocr.rawText.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Độ tin cậy OCR: ${(ocr.confidence * 100).round()}% • Thời hạn cần bạn xác nhận',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _emojis.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final e = _emojis[idx];
                  return ChoiceChip(
                    label: Text(e, style: const TextStyle(fontSize: 18)),
                    selected: e == _emoji,
                    onSelected: (_) => setState(() => _emoji = e),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Tên sản phẩm *',
                hintText: 'Ví dụ: MacBook Pro (M3)',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên sản phẩm' : null,
            ),
            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Phân loại'),
              items: ProductCategories.all
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _serialController,
              decoration: InputDecoration(
                labelText: 'Số serial (S/N)',
                hintText: 'Nhập nếu tem bị mờ hoặc chưa đọc được',
                helperText: ocr.lowConfidenceFields.contains('serialNumber') &&
                        widget.existingProduct == null
                    ? 'Chưa đọc rõ số serial từ ảnh — bạn có thể bổ sung ngay'
                    : null,
              ),
            ),
            const SizedBox(height: 14),

            InkWell(
              onTap: _pickPurchaseDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Ngày mua *',
                  suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                  errorText: _purchaseDate == null ? 'Chạm để chọn ngày mua' : null,
                ),
                child: Text(
                  _purchaseDate != null
                      ? dateFmt.format(_purchaseDate!)
                      : 'Chưa có ngày mua',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _purchaseDate != null
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            const Text(
              'Thời hạn bảo hành',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _monthPresets.map((m) {
                return ChoiceChip(
                  label: Text('$m tháng'),
                  selected: _warrantyMonths == m,
                  onSelected: (_) {
                    setState(() {
                      _warrantyMonths = m;
                      _recalcEndDate();
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            InkWell(
              onTap: _pickEndDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Ngày hết hạn bảo hành *',
                  suffixIcon: const Icon(Icons.verified_outlined, size: 20),
                  errorText: _endDate == null ? 'Chạm để xác nhận hạn BH' : null,
                ),
                child: Text(
                  _endDate != null ? dateFmt.format(_endDate!) : 'Chưa xác nhận',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _endDate != null ? AppColors.primaryDark : AppColors.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _sellerController,
              decoration: const InputDecoration(
                labelText: 'Cửa hàng / Nơi bán',
                hintText: 'Ví dụ: Điện máy X, CellphoneS, FPT Shop...',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
                hintText: 'Ví dụ: Gói bảo hành mở rộng, hóa đơn VAT...',
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(_isSaving ? 'Đang lưu...' : 'Xác nhận & Lưu hồ sơ'),
            ),
          ],
        ),
      ),
    );
  }
}
