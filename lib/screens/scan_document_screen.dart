import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../app/theme.dart';
import '../models/ocr_result.dart';
import '../services/ocr_service.dart';
import 'ocr_confirm_product_screen.dart';

class ScanDocumentScreen extends StatefulWidget {
  const ScanDocumentScreen({super.key, this.onSaved});

  final VoidCallback? onSaved;

  @override
  State<ScanDocumentScreen> createState() => _ScanDocumentScreenState();
}

class _ScanDocumentScreenState extends State<ScanDocumentScreen> {
  CameraController? _cameraController;
  bool _isInitializing = true;
  bool _isProcessing = false;
  bool _flashOn = false;
  bool _permissionDenied = false;
  String? _unavailableReason;

  // Hỗ trợ chụp / đính kèm nhiều ảnh chứng từ (hóa đơn + tem serial + phiếu BH)
  final List<String> _capturedPaths = [];
  final ImagePicker _picker = ImagePicker();

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializing = true;
      _permissionDenied = false;
      _unavailableReason = null;
    });

    if (!_isMobile) {
      setState(() {
        _isInitializing = false;
        _unavailableReason =
            'Chế độ trình duyệt/desktop: bạn có thể chọn nhiều ảnh từ máy, nhập tay hoặc thử 5 mẫu OCR hóa đơn.';
      });
      return;
    }

    try {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        setState(() {
          _isInitializing = false;
          _permissionDenied = true;
        });
        return;
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _unavailableReason = 'Không tìm thấy camera trên thiết bị.';
        });
        return;
      }

      final ctrl = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _cameraController = ctrl;
        _isInitializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _unavailableReason = 'Không thể khởi động camera: $e';
      });
    }
  }

  Future<void> _toggleFlash() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      final next = !_flashOn;
      await ctrl.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      setState(() => _flashOn = next);
    } catch (_) {}
  }

  Future<void> _capturePage() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) {
      _openDemoSamples();
      return;
    }
    try {
      final file = await ctrl.takePicture();
      setState(() => _capturedPaths.add(file.path));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã chụp ${_capturedPaths.length} trang chứng từ. Chụp tiếp hoặc bấm Phân tích OCR.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi chụp ảnh: $e')),
      );
    }
  }

  Future<void> _pickMultipleFromGallery() async {
    try {
      final picked = await _picker.pickMultiImage();
      if (picked.isEmpty) return;
      setState(() => _capturedPaths.addAll(picked.map((e) => e.path)));
      await _processCapturedOcr();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể mở thư viện ảnh: $e')),
      );
    }
  }

  Future<void> _processCapturedOcr() async {
    if (_capturedPaths.isEmpty) {
      _openDemoSamples();
      return;
    }
    setState(() => _isProcessing = true);
    try {
      final result = await WarrantyOcrService.recognizeFromImages(_capturedPaths);
      if (!mounted) return;
      await _goToConfirm(result);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _runDemoSample(WarrantyOcrDemoSample sample) async {
    setState(() => _isProcessing = true);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final result = WarrantyOcrParser.parse(sample.rawText, photoPaths: _capturedPaths);
    if (!mounted) return;
    setState(() => _isProcessing = false);
    await _goToConfirm(result);
  }

  Future<void> _openManual() async {
    const manual = WarrantyOcrResult(rawText: '', confidence: 1.0);
    await _goToConfirm(manual);
  }

  Future<void> _goToConfirm(WarrantyOcrResult result) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OcrConfirmProductScreen(ocrResult: result),
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved?.call();
    }
  }

  void _openDemoSamples() {
    final samples = WarrantyOcrDemoSamples.samples();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn mẫu hóa đơn / phiếu BH (OCR)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Kiểm thử luồng trích xuất đủ thông tin, thiếu serial/ngày mua, ảnh mờ và ngày sai.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              ...samples.map(
                (s) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.receipt_long_rounded, color: AppColors.primary),
                  ),
                  title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.subtitle, style: const TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    _runDemoSample(s);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1624),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Quét hóa đơn / phiếu BH', style: TextStyle(color: Colors.white)),
        actions: [
          if (_cameraController != null && _cameraController!.value.isInitialized)
            IconButton(
              onPressed: _toggleFlash,
              icon: Icon(
                _flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: _flashOn ? Colors.amber : Colors.white,
              ),
            ),
          IconButton(
            tooltip: 'Mẫu OCR demo',
            onPressed: _openDemoSamples,
            icon: const Icon(Icons.science_outlined, color: Colors.white),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: _buildPreview(),
                  ),
                ),
              ),
              if (_capturedPaths.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Đã đính kèm ${_capturedPaths.length} ảnh chứng từ',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _processCapturedOcr,
                        icon: const Icon(Icons.auto_awesome, size: 16),
                        label: const Text('Phân tích OCR'),
                      ),
                    ],
                  ),
                ),
              _buildControls(),
            ],
          ),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 14),
                        Text(
                          'Đang trích xuất hóa đơn & serial...',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (_isInitializing) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (_permissionDenied) {
      return Container(
        color: const Color(0xFF162238),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.orange, size: 54),
              const SizedBox(height: 14),
              const Text(
                'Quyền truy cập Camera bị từ chối',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Vui lòng cấp quyền trong Cài đặt, hoặc chọn nhiều ảnh hóa đơn từ thư viện.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: openAppSettings,
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Mở cài đặt'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickMultipleFromGallery,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Chọn từ thư viện'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_cameraController != null && _cameraController!.value.isInitialized) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(_cameraController!),
          const _DocFrameOverlay(),
        ],
      );
    }

    return Container(
      color: const Color(0xFF152236),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _DocFrameOverlay(),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🧾', style: TextStyle(fontSize: 46)),
                  const SizedBox(height: 10),
                  const Text(
                    'Khung chụp hóa đơn & tem serial',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _unavailableReason ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _openDemoSamples,
                    icon: const Icon(Icons.document_scanner_rounded, size: 18),
                    label: const Text('Chụp thử mẫu OCR'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Column(
        children: [
          const Text(
            'Hỗ trợ chụp nhiều trang: hóa đơn, phiếu BH và tem số serial',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundControl(
                icon: Icons.photo_library_outlined,
                label: 'Nhiều ảnh',
                onTap: _pickMultipleFromGallery,
              ),
              GestureDetector(
                onTap: _capturePage,
                child: Container(
                  width: 74,
                  height: 74,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 30),
                  ),
                ),
              ),
              _RoundControl(
                icon: Icons.edit_note_rounded,
                label: 'Nhập tay',
                onTap: _openManual,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocFrameOverlay extends StatelessWidget {
  const _DocFrameOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 280,
          height: 360,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.primary, width: 2.5),
          ),
        ),
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
