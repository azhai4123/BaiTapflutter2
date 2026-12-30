import 'package:flutter_test/flutter_test.dart';
import 'package:warranty_box/models/ocr_result.dart';
import 'package:warranty_box/services/ocr_service.dart';

void main() {
  group('WarrantyOcrParser', () {
    test('trích xuất đầy đủ sản phẩm, serial, ngày mua, hạn BH và cửa hàng', () {
      final result = WarrantyOcrParser.parse(
        'HÓA ĐƠN MUA HÀNG\nĐiện máy X\nSản phẩm: MacBook Pro (M3)\nSố seri: C02M3PRO2026\nNgày mua: 20/03/2026\nBảo hành: 12 tháng',
      );

      expect(result.errorType, OcrErrorType.none);
      expect(result.productName, 'MacBook Pro (M3)');
      expect(result.serialNumber, 'C02M3PRO2026');
      expect(result.purchaseDate, DateTime(2026, 3, 20));
      expect(result.warrantyMonths, 12);
      expect(result.warrantyEndDate, DateTime(2027, 3, 20));
      expect(result.seller, 'Điện máy X');
      expect(result.category, 'Laptop / PC');
    });

    test('chỉ đánh dấu trường thiếu khi không có serial và ngày mua', () {
      final result = WarrantyOcrParser.parse(
        'Sản phẩm: Máy pha cà phê DeLonghi\nBảo hành: 24 tháng\nCửa hàng: Nguyễn Kim',
      );

      expect(result.errorType, OcrErrorType.missingFields);
      expect(result.productName, 'Máy pha cà phê DeLonghi');
      expect(result.warrantyMonths, 24);
      expect(result.lowConfidenceFields, contains('serialNumber'));
      expect(result.lowConfidenceFields, contains('purchaseDate'));
    });

    test('phát hiện ảnh mờ khi nội dung quá ngắn', () {
      final result = WarrantyOcrParser.parse('...');

      expect(result.errorType, OcrErrorType.blurryImage);
      expect(result.purchaseDate, isNull);
    });

    test('cảnh báo ngày mua không hợp lệ (31/02/2026)', () {
      final result = WarrantyOcrParser.parse(
        'HÓA ĐƠN MUA HÀNG\nSản phẩm: Loa Marshall\nSerial: MS-991\nNgày mua: 31/02/2026\nBảo hành: 12 tháng',
      );

      expect(result.errorType, OcrErrorType.invalidDate);
      expect(result.purchaseDate, isNull);
    });
  });
}
