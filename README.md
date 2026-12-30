# WarrantyBox — Ví Bảo Hành Điện Tử (Flutter)

Ứng dụng mobile Flutter theo hướng **Camera-first** giúp số hóa hóa đơn/phiếu bảo hành, theo dõi thời hạn bảo hành thiết bị, nhắc nhở trước khi hết hạn và xuất hồ sơ yêu cầu bảo hành.

## 1. Sáu màn hình chính (MVP)

1. **Dashboard**: Tổng quan số thiết bị đang bảo hành, sắp hết hạn và danh sách thiết bị gần đây.
2. **Camera quét**: Chụp hóa đơn/phiếu bảo hành/tem serial; hỗ trợ đính kèm nhiều ảnh, xử lý từ chối quyền Camera và 5 mẫu OCR demo.
3. **Xác nhận OCR**: Điền sẵn tên, phân loại, ngày mua, thời hạn bảo hành, số serial, cửa hàng; đánh dấu trường cần duyệt và yêu cầu người dùng xác nhận thời hạn trước khi lưu.
4. **Danh sách thiết bị**: Tìm theo tên, serial, cửa hàng; lọc theo phân loại và trạng thái bảo hành.
5. **Chi tiết bảo hành**: Xem ngày mua, hạn bảo hành, sao chép số serial 1 chạm, xem/thêm ảnh chứng từ gốc, chỉnh sửa/xóa và mở thẳng form tạo yêu cầu bảo hành.
6. **Yêu cầu bảo hành & Nhắc hạn**: Cấu hình nhắc trước `7 / 15 / 30` ngày, gửi nhắc hạn thử nghiệm, tạo yêu cầu bảo hành đính kèm ảnh và xuất/sao chép hồ sơ (không tự động gửi khi chưa xác nhận).

## 2. Công nghệ sử dụng

- **Flutter + Dart** + `flutter_riverpod`
- **Camera & Ảnh**: `camera`, `image_picker`, `permission_handler`
- **OCR**: `google_mlkit_text_recognition` (Android/iOS) + `WarrantyOcrParser`
- **Lưu trữ cục bộ**: `sqflite` (Android/iOS) + `shared_preferences` (Web/Desktop fallback)
- **Thông báo**: `flutter_local_notifications` + `timezone`

## 3. Hướng dẫn chạy

```bash
cd warranty_box
flutter pub get

flutter analyze
flutter test

# Chạy trên Android Emulator / Thiết bị thật
flutter run

# Chạy nhanh trên Chrome (Web)
flutter run -d chrome
```
