import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/ocr_result.dart';

class WarrantyOcrParser {
  WarrantyOcrParser._();

  static final RegExp _fullDateRegex = RegExp(
    r'(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})',
  );
  static final RegExp _isoDateRegex = RegExp(
    r'(\d{4})[/.\-](\d{1,2})[/.\-](\d{1,2})',
  );
  static final RegExp _monthsRegex = RegExp(
    r'(\d{1,3})\s*(tháng|thang|month|months|m)\b',
    caseSensitive: false,
  );
  static final RegExp _yearsRegex = RegExp(
    r'(\d{1,2})\s*(năm|nam|year|years)\b',
    caseSensitive: false,
  );

  static WarrantyOcrResult parse(
    String rawText, {
    List<String> photoPaths = const [],
  }) {
    final cleaned = rawText.trim();
    if (cleaned.isEmpty || cleaned.length < 6) {
      return WarrantyOcrResult(
        rawText: rawText,
        confidence: 0.12,
        errorType: OcrErrorType.blurryImage,
        warningMessage:
            'Ảnh hóa đơn quá mờ hoặc thiếu chữ rõ nét. Vui lòng chụp lại ở nơi đủ sáng hoặc nhập bổ sung.',
        lowConfidenceFields: const ['productName', 'purchaseDate', 'warrantyMonths', 'serialNumber'],
        photoPaths: photoPaths,
      );
    }

    final lines = cleaned
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    String? productName;
    String? serialNumber;
    String? seller;
    DateTime? purchaseDate;
    DateTime? endDate;
    int? warrantyMonths;
    bool sawInvalidDate = false;

    for (final line in lines) {
      final lower = line.toLowerCase();

      // Tên sản phẩm
      if (productName == null &&
          (lower.startsWith('sản phẩm:') ||
              lower.startsWith('san pham:') ||
              lower.startsWith('tên sp:') ||
              lower.startsWith('model:'))) {
        productName = _valueAfterColon(line);
        continue;
      }

      // Số serial
      if (serialNumber == null &&
          (lower.contains('seri') ||
              lower.contains('serial') ||
              lower.startsWith('s/n') ||
              lower.startsWith('sn:'))) {
        serialNumber = _valueAfterColon(line);
        continue;
      }

      // Nơi bán / Cửa hàng
      if (seller == null &&
          (lower.startsWith('cửa hàng:') ||
              lower.startsWith('cua hang:') ||
              lower.startsWith('nơi bán:') ||
              lower.startsWith('noi ban:') ||
              lower.contains('điện máy') ||
              lower.contains('cellphone') ||
              lower.contains('fpt shop') ||
              lower.contains('thế giới di động') ||
              lower.contains('phong vũ'))) {
        seller = line.contains(':') ? _valueAfterColon(line) : line;
        continue;
      }

      // Thời hạn bảo hành (số tháng / năm)
      if (warrantyMonths == null &&
          (lower.contains('bảo hành') || lower.contains('bao hanh') || lower.contains('warranty'))) {
        final mMatch = _monthsRegex.firstMatch(lower);
        final yMatch = _yearsRegex.firstMatch(lower);
        if (mMatch != null) {
          warrantyMonths = int.tryParse(mMatch.group(1)!);
        } else if (yMatch != null) {
          final y = int.tryParse(yMatch.group(1)!);
          if (y != null) warrantyMonths = y * 12;
        }
      }

      // Ngày mua / ngày hết hạn
      final parsedDate = _extractDate(line);
      if (parsedDate.invalidFound) {
        sawInvalidDate = true;
      }
      if (parsedDate.date != null) {
        if (lower.contains('hết hạn') ||
            lower.contains('het han') ||
            lower.contains('đến ngày') ||
            lower.contains('den ngay') ||
            lower.contains('exp')) {
          endDate = parsedDate.date;
        } else if (lower.contains('ngày mua') ||
            lower.contains('ngay mua') ||
            lower.contains('date') ||
            lower.contains('ngày')) {
          purchaseDate ??= parsedDate.date;
        } else {
          purchaseDate ??= parsedDate.date;
        }
      }
    }

    // Fallback tìm tên sản phẩm từ dòng đầu hợp lệ
    productName ??= lines.firstWhere(
      (l) {
        final low = l.toLowerCase();
        return !low.startsWith('hóa đơn') &&
            !low.startsWith('hoa don') &&
            !low.startsWith('phiếu') &&
            !low.startsWith('ngày') &&
            !low.startsWith('số seri') &&
            !low.startsWith('serial') &&
            !low.startsWith('bảo hành') &&
            l.length >= 3;
      },
      orElse: () => '',
    );
    if (productName.isEmpty) productName = null;

    // Tính ngày hết hạn dự kiến từ ngày mua + số tháng nếu chưa ghi trực tiếp
    if (endDate == null && purchaseDate != null && warrantyMonths != null) {
      endDate = addMonths(purchaseDate, warrantyMonths);
    }

    final category = _suggestCategory(productName ?? cleaned);
    final emoji = _suggestEmoji(productName ?? cleaned);

    final lowFields = <String>[];
    if (productName == null) lowFields.add('productName');
    if (purchaseDate == null) lowFields.add('purchaseDate');
    if (warrantyMonths == null && endDate == null) lowFields.add('warrantyMonths');
    if (serialNumber == null || serialNumber.isEmpty) lowFields.add('serialNumber');

    if (sawInvalidDate && purchaseDate == null && endDate == null) {
      return WarrantyOcrResult(
        rawText: rawText,
        productName: productName,
        category: category,
        warrantyMonths: warrantyMonths,
        serialNumber: serialNumber,
        seller: seller,
        emoji: emoji,
        confidence: 0.45,
        errorType: OcrErrorType.invalidDate,
        warningMessage:
            'Phát hiện ngày không hợp lệ trên hóa đơn. Vui lòng chọn lại ngày mua và hạn bảo hành.',
        lowConfidenceFields: const ['purchaseDate', 'warrantyEndDate'],
        photoPaths: photoPaths,
      );
    }

    if (lowFields.isNotEmpty) {
      return WarrantyOcrResult(
        rawText: rawText,
        productName: productName,
        category: category,
        purchaseDate: purchaseDate,
        warrantyMonths: warrantyMonths,
        warrantyEndDate: endDate,
        serialNumber: serialNumber,
        seller: seller,
        emoji: emoji,
        confidence: lowFields.length <= 1 ? 0.72 : 0.48,
        errorType: OcrErrorType.missingFields,
        warningMessage:
            'Một số thông tin chưa đọc rõ trên chứng từ. Vui lòng bổ sung các trường được đánh dấu trước khi lưu.',
        lowConfidenceFields: lowFields,
        photoPaths: photoPaths,
      );
    }

    return WarrantyOcrResult(
      rawText: rawText,
      productName: productName,
      category: category,
      purchaseDate: purchaseDate,
      warrantyMonths: warrantyMonths,
      warrantyEndDate: endDate,
      serialNumber: serialNumber,
      seller: seller,
      emoji: emoji,
      confidence: 0.93,
      errorType: OcrErrorType.none,
      photoPaths: photoPaths,
    );
  }

  static DateTime addMonths(DateTime date, int months) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDayOfMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay = date.day > lastDayOfMonth ? lastDayOfMonth : date.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  static String _valueAfterColon(String line) {
    final idx = line.indexOf(':');
    if (idx < 0) return line.trim();
    return line.substring(idx + 1).trim();
  }

  static ({DateTime? date, bool invalidFound}) _extractDate(String line) {
    final isoMatch = _isoDateRegex.firstMatch(line);
    if (isoMatch != null) {
      final y = int.tryParse(isoMatch.group(1)!);
      final m = int.tryParse(isoMatch.group(2)!);
      final d = int.tryParse(isoMatch.group(3)!);
      final valid = _buildValidDate(y, m, d);
      return (date: valid, invalidFound: valid == null);
    }

    final fullMatch = _fullDateRegex.firstMatch(line);
    if (fullMatch != null) {
      final d = int.tryParse(fullMatch.group(1)!);
      final m = int.tryParse(fullMatch.group(2)!);
      var y = int.tryParse(fullMatch.group(3)!);
      if (y != null && y < 100) y += 2000;
      final valid = _buildValidDate(y, m, d);
      return (date: valid, invalidFound: valid == null);
    }

    return (date: null, invalidFound: false);
  }

  static DateTime? _buildValidDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (year < 2000 || year > 2100) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    final candidate = DateTime(year, month, day);
    if (candidate.year != year || candidate.month != month || candidate.day != day) {
      return null;
    }
    return candidate;
  }

  static String _suggestCategory(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('macbook') || lower.contains('laptop') || lower.contains('màn hình') || lower.contains('pc')) {
      return 'Laptop / PC';
    }
    if (lower.contains('tai nghe') || lower.contains('sony') || lower.contains('loa') || lower.contains('airpod')) {
      return 'Âm thanh';
    }
    if (lower.contains('iphone') || lower.contains('samsung') || lower.contains('điện thoại') || lower.contains('xiaomi')) {
      return 'Điện thoại';
    }
    if (lower.contains('cà phê') || lower.contains('nồi') || lower.contains('tủ lạnh') || lower.contains('máy giặt')) {
      return 'Gia dụng';
    }
    return 'Thiết bị khác';
  }

  static String _suggestEmoji(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('macbook') || lower.contains('laptop')) return '💻';
    if (lower.contains('tai nghe') || lower.contains('headphone')) return '🎧';
    if (lower.contains('cà phê')) return '☕';
    if (lower.contains('iphone') || lower.contains('điện thoại')) return '📱';
    if (lower.contains('màn hình')) return '🖥️';
    if (lower.contains('loa')) return '🔊';
    return '📦';
  }
}

class WarrantyOcrService {
  WarrantyOcrService._();

  static bool get _supportsMlKit =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<WarrantyOcrResult> recognizeFromImages(List<String> paths) async {
    if (!_supportsMlKit || paths.isEmpty) {
      return WarrantyOcrResult(
        rawText: '',
        confidence: 0.0,
        errorType: OcrErrorType.missingFields,
        warningMessage:
            'Thiết bị hiện tại (Web/Desktop) không hỗ trợ Google ML Kit trực tiếp. Bạn có thể bổ sung thông tin hoặc dùng "Chụp thử mẫu OCR".',
        lowConfidenceFields: const ['productName', 'purchaseDate', 'warrantyMonths', 'serialNumber'],
        photoPaths: paths,
      );
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final buffer = StringBuffer();
      for (final path in paths) {
        final recognized = await recognizer.processImage(InputImage.fromFilePath(path));
        if (recognized.text.trim().isNotEmpty) {
          buffer.writeln(recognized.text.trim());
        }
      }
      return WarrantyOcrParser.parse(buffer.toString(), photoPaths: paths);
    } catch (e) {
      return WarrantyOcrResult(
        rawText: '',
        confidence: 0.0,
        errorType: OcrErrorType.engineError,
        warningMessage: 'Không thể xử lý OCR ($e). Vui lòng thử lại hoặc nhập thủ công.',
        photoPaths: paths,
      );
    } finally {
      await recognizer.close();
    }
  }
}

class WarrantyOcrDemoSample {
  const WarrantyOcrDemoSample({
    required this.title,
    required this.subtitle,
    required this.rawText,
  });

  final String title;
  final String subtitle;
  final String rawText;
}

class WarrantyOcrDemoSamples {
  WarrantyOcrDemoSamples._();

  static List<WarrantyOcrDemoSample> samples([DateTime? now]) {
    final base = now ?? DateTime.now();
    String fmt(DateTime d) {
      final dd = d.day.toString().padLeft(2, '0');
      final mm = d.month.toString().padLeft(2, '0');
      return '$dd/$mm/${d.year}';
    }

    final macPurchase = DateTime(base.year, base.month - 4, base.day);
    final sonyPurchase = base.subtract(const Duration(days: 361));

    return [
      WarrantyOcrDemoSample(
        title: 'Hóa đơn rõ: MacBook Pro (M3)',
        subtitle: 'Trích xuất đủ sản phẩm, serial, ngày mua, 12 tháng, cửa hàng',
        rawText:
            'HÓA ĐƠN MUA HÀNG\nĐiện máy X\nSản phẩm: MacBook Pro (M3)\nSố seri: C02M3PRO2026\nNgày mua: ${fmt(macPurchase)}\nBảo hành: 12 tháng',
      ),
      WarrantyOcrDemoSample(
        title: 'Phiếu BH: Tai nghe Sony WH-1000XM5',
        subtitle: 'Thiết bị sắp hết hạn bảo hành (còn 4 ngày)',
        rawText:
            'PHIẾU BẢO HÀNH\nCửa hàng: CellphoneS Quận 1\nSản phẩm: Tai nghe Sony WH-1000XM5\nSerial: SN-SONY-88342\nNgày mua: ${fmt(sonyPurchase)}\nBảo hành: 12 tháng',
      ),
      WarrantyOcrDemoSample(
        title: 'Thiếu số serial & ngày mua',
        subtitle: 'Kiểm tra chỉ yêu cầu bổ sung trường thật sự thiếu',
        rawText:
            'Sản phẩm: Máy pha cà phê DeLonghi\nBảo hành: 24 tháng\nCửa hàng: Nguyễn Kim',
      ),
      const WarrantyOcrDemoSample(
        title: 'Ảnh hóa đơn mờ / khó đọc',
        subtitle: 'Kiểm tra xử lý ngoại lệ ảnh mờ',
        rawText: '...',
      ),
      const WarrantyOcrDemoSample(
        title: 'Ngày mua không hợp lệ (31/02/2026)',
        subtitle: 'Kiểm tra cảnh báo ngày sai trên chứng từ',
        rawText:
            'HÓA ĐƠN MUA HÀNG\nSản phẩm: Loa Marshall Acton III\nSerial: MS-2026-991\nNgày mua: 31/02/2026\nBảo hành: 12 tháng',
      ),
    ];
  }
}
