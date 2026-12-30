import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/claim.dart';
import '../models/document.dart';
import '../models/product.dart';
import 'ocr_service.dart';

class StorageService {
  StorageService._();

  static const _productsKey = 'wb_products_v1';
  static const _documentsKey = 'wb_documents_v1';
  static const _claimsKey = 'wb_claims_v1';
  static const _settingsKey = 'wb_settings_v1';
  static const _seededKey = 'wb_seeded_v1';

  static Database? _db;

  static bool get _useSqlite =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'warranty_box.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            purchaseDate TEXT NOT NULL,
            warrantyMonths INTEGER NOT NULL,
            warrantyEndDate TEXT NOT NULL,
            serialNumber TEXT NOT NULL,
            seller TEXT NOT NULL,
            imagePath TEXT,
            emoji TEXT NOT NULL,
            notes TEXT,
            ocrConfidence REAL NOT NULL,
            isEndDateConfirmed INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE documents (
            id TEXT PRIMARY KEY,
            productId TEXT NOT NULL,
            type TEXT NOT NULL,
            filePath TEXT NOT NULL,
            caption TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE claims (
            id TEXT PRIMARY KEY,
            productId TEXT NOT NULL,
            issue TEXT NOT NULL,
            status TEXT NOT NULL,
            createdAt TEXT NOT NULL,
            attachedImagePaths TEXT,
            contactNote TEXT
          )
        ''');
      },
    );
    return _db!;
  }

  static Future<List<Product>> loadProducts() async {
    await _ensureSeeded();
    if (_useSqlite) {
      final db = await _getDb();
      final rows = await db.query('products', orderBy: 'warrantyEndDate ASC');
      return rows.map(Product.fromMap).toList();
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_productsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return list.map(Product.fromMap).toList();
  }

  static Future<void> saveProduct(Product product) async {
    if (_useSqlite) {
      final db = await _getDb();
      await db.insert(
        'products',
        product.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return;
    }
    final items = await loadProducts();
    final idx = items.indexWhere((e) => e.id == product.id);
    if (idx >= 0) {
      items[idx] = product;
    } else {
      items.add(product);
    }
    await _saveList(_productsKey, items.map((e) => e.toMap()).toList());
  }

  static Future<void> deleteProduct(String id) async {
    if (_useSqlite) {
      final db = await _getDb();
      await db.delete('products', where: 'id = ?', whereArgs: [id]);
      await db.delete('documents', where: 'productId = ?', whereArgs: [id]);
      await db.delete('claims', where: 'productId = ?', whereArgs: [id]);
      return;
    }
    final items = await loadProducts();
    items.removeWhere((e) => e.id == id);
    await _saveList(_productsKey, items.map((e) => e.toMap()).toList());

    final docs = await loadDocuments();
    docs.removeWhere((d) => d.productId == id);
    await _saveList(_documentsKey, docs.map((e) => e.toMap()).toList());

    final claims = await loadClaims();
    claims.removeWhere((c) => c.productId == id);
    await _saveList(_claimsKey, claims.map((e) => e.toMap()).toList());
  }

  static Future<List<WarrantyDocument>> loadDocuments() async {
    await _ensureSeeded();
    if (_useSqlite) {
      final db = await _getDb();
      final rows = await db.query('documents');
      return rows.map(WarrantyDocument.fromMap).toList();
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_documentsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return list.map(WarrantyDocument.fromMap).toList();
  }

  static Future<void> saveDocument(WarrantyDocument doc) async {
    if (_useSqlite) {
      final db = await _getDb();
      await db.insert(
        'documents',
        doc.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return;
    }
    final docs = await loadDocuments();
    docs.add(doc);
    await _saveList(_documentsKey, docs.map((e) => e.toMap()).toList());
  }

  static Future<List<WarrantyClaim>> loadClaims() async {
    await _ensureSeeded();
    if (_useSqlite) {
      final db = await _getDb();
      final rows = await db.query('claims', orderBy: 'createdAt DESC');
      return rows.map(WarrantyClaim.fromMap).toList();
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_claimsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return list.map(WarrantyClaim.fromMap).toList();
  }

  static Future<void> saveClaim(WarrantyClaim claim) async {
    if (_useSqlite) {
      final db = await _getDb();
      await db.insert(
        'claims',
        claim.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return;
    }
    final claims = await loadClaims();
    final idx = claims.indexWhere((e) => e.id == claim.id);
    if (idx >= 0) {
      claims[idx] = claim;
    } else {
      claims.insert(0, claim);
    }
    await _saveList(_claimsKey, claims.map((e) => e.toMap()).toList());
  }

  static Future<WarrantyReminderSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const WarrantyReminderSettings();
    return WarrantyReminderSettings.fromMap(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }

  static Future<void> saveSettings(WarrantyReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toMap()));
  }

  static Future<void> _saveList(String key, List<Map<String, dynamic>> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(data));
  }

  static Future<void> _ensureSeeded() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seededKey) == true) return;

    final now = DateTime.now();
    final today = Product.dateOnly(now);

    final macBuy = WarrantyOcrParser.addMonths(today, -4);
    final sonyBuy = today.subtract(const Duration(days: 361));
    final coffeeBuy = WarrantyOcrParser.addMonths(today, -2);
    final phoneBuy = WarrantyOcrParser.addMonths(today, -6);
    final monitorBuy = WarrantyOcrParser.addMonths(today, -26);

    final demoProducts = [
      Product(
        id: 'wb-1',
        name: 'MacBook Pro (M3)',
        category: 'Laptop / PC',
        purchaseDate: macBuy,
        warrantyMonths: 12,
        warrantyEndDate: WarrantyOcrParser.addMonths(macBuy, 12),
        serialNumber: 'C02M3PRO2026',
        seller: 'Điện máy X • TP.HCM',
        emoji: '💻',
        ocrConfidence: 0.94,
        notes: 'Bảo hành chính hãng Apple Việt Nam kèm hóa đơn VAT.',
        createdAt: now.subtract(const Duration(days: 10)),
      ),
      Product(
        id: 'wb-2',
        name: 'Tai nghe Sony WH-1000XM5',
        category: 'Âm thanh',
        purchaseDate: sonyBuy,
        warrantyMonths: 12,
        warrantyEndDate: WarrantyOcrParser.addMonths(sonyBuy, 12),
        serialNumber: 'SN-SONY-88342',
        seller: 'CellphoneS Quận 1',
        emoji: '🎧',
        ocrConfidence: 0.91,
        notes: 'Nên kiểm tra pin và chống ồn chủ động trước khi hết hạn.',
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Product(
        id: 'wb-3',
        name: 'Máy pha cà phê DeLonghi',
        category: 'Gia dụng',
        purchaseDate: coffeeBuy,
        warrantyMonths: 24,
        warrantyEndDate: WarrantyOcrParser.addMonths(coffeeBuy, 24),
        serialNumber: 'DL-EC685-7741',
        seller: 'Nguyễn Kim • Hà Nội',
        emoji: '☕',
        ocrConfidence: 0.89,
        createdAt: now.subtract(const Duration(days: 60)),
      ),
      Product(
        id: 'wb-4',
        name: 'iPhone 16 Pro',
        category: 'Điện thoại',
        purchaseDate: phoneBuy,
        warrantyMonths: 12,
        warrantyEndDate: WarrantyOcrParser.addMonths(phoneBuy, 12),
        serialNumber: 'F2L9X16PRO88',
        seller: 'FPT Shop',
        emoji: '📱',
        ocrConfidence: 0.95,
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      Product(
        id: 'wb-5',
        name: 'Màn hình LG UltraWide 34"',
        category: 'Laptop / PC',
        purchaseDate: monitorBuy,
        warrantyMonths: 24,
        warrantyEndDate: WarrantyOcrParser.addMonths(monitorBuy, 24),
        serialNumber: 'LG-UW34-1098',
        seller: 'Phong Vũ Computer',
        emoji: '🖥️',
        ocrConfidence: 0.87,
        createdAt: now.subtract(const Duration(days: 120)),
      ),
    ];

    final demoDocs = [
      const WarrantyDocument(
        id: 'doc-1',
        productId: 'wb-1',
        type: DocumentType.invoice,
        filePath: 'demo://invoice_macbook.jpg',
        caption: 'Hóa đơn mua hàng Điện máy X',
      ),
      const WarrantyDocument(
        id: 'doc-2',
        productId: 'wb-1',
        type: DocumentType.serialLabel,
        filePath: 'demo://serial_macbook.jpg',
        caption: 'Tem số serial mặt đáy máy',
      ),
      const WarrantyDocument(
        id: 'doc-3',
        productId: 'wb-2',
        type: DocumentType.warrantyCard,
        filePath: 'demo://warranty_sony.jpg',
        caption: 'Phiếu bảo hành chính hãng Sony',
      ),
    ];

    final demoClaims = [
      WarrantyClaim(
        id: 'clm-1',
        productId: 'wb-2',
        issue: 'Pin bên tai phải tụt nhanh hơn 25% so với bình thường.',
        status: ClaimStatus.draft,
        createdAt: now.subtract(const Duration(days: 1)),
        contactNote: 'Chờ kiểm tra lại và xác nhận trước khi gửi CellphoneS.',
      ),
    ];

    if (_useSqlite) {
      final db = await _getDb();
      for (final item in demoProducts) {
        await db.insert('products', item.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final doc in demoDocs) {
        await db.insert('documents', doc.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final claim in demoClaims) {
        await db.insert('claims', claim.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    } else {
      await _saveList(_productsKey, demoProducts.map((e) => e.toMap()).toList());
      await _saveList(_documentsKey, demoDocs.map((e) => e.toMap()).toList());
      await _saveList(_claimsKey, demoClaims.map((e) => e.toMap()).toList());
    }

    await prefs.setBool(_seededKey, true);
  }
}
