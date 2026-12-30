import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warranty_box/main.dart';

void main() {
  testWidgets('WarrantyBox hiển thị Dashboard, nút Quét hóa đơn và tab Thiết bị',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: WarrantyBoxApp()));
    await tester.pumpAndSettle();

    expect(find.text('WarrantyBox'), findsOneWidget);
    expect(find.text('Thiết bị của tôi'), findsOneWidget);
    expect(find.text('Sắp hết bảo hành'), findsOneWidget);
    expect(find.text('Quét hóa đơn'), findsOneWidget);

    await tester.tap(find.text('Thiết bị'));
    await tester.pumpAndSettle();

    expect(find.text('Danh sách thiết bị'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
