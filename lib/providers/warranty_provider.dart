import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/claim.dart';
import '../models/document.dart';
import '../models/product.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';

const _uuid = Uuid();

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsNotifier, WarrantyReminderSettings>(
  ReminderSettingsNotifier.new,
);

class ReminderSettingsNotifier extends AsyncNotifier<WarrantyReminderSettings> {
  @override
  Future<WarrantyReminderSettings> build() => StorageService.loadSettings();

  Future<void> updateSettings(WarrantyReminderSettings next) async {
    state = AsyncData(next);
    await StorageService.saveSettings(next);
    final products = ref.read(productsProvider).value ?? [];
    await NotificationService.syncWarrantyReminders(
      products: products,
      settings: next,
    );
  }
}

final documentsProvider =
    AsyncNotifierProvider<DocumentsNotifier, List<WarrantyDocument>>(
  DocumentsNotifier.new,
);

class DocumentsNotifier extends AsyncNotifier<List<WarrantyDocument>> {
  @override
  Future<List<WarrantyDocument>> build() => StorageService.loadDocuments();

  Future<void> addDocument({
    required String productId,
    required DocumentType type,
    required String filePath,
    String? caption,
  }) async {
    final doc = WarrantyDocument(
      id: _uuid.v4(),
      productId: productId,
      type: type,
      filePath: filePath,
      caption: caption,
    );
    await StorageService.saveDocument(doc);
    state = AsyncData(await StorageService.loadDocuments());
  }
}

final claimsProvider =
    AsyncNotifierProvider<ClaimsNotifier, List<WarrantyClaim>>(
  ClaimsNotifier.new,
);

class ClaimsNotifier extends AsyncNotifier<List<WarrantyClaim>> {
  @override
  Future<List<WarrantyClaim>> build() => StorageService.loadClaims();

  Future<WarrantyClaim> createClaim({
    required String productId,
    required String issue,
    List<String> attachedImagePaths = const [],
    String? contactNote,
    ClaimStatus status = ClaimStatus.draft,
  }) async {
    final claim = WarrantyClaim(
      id: _uuid.v4(),
      productId: productId,
      issue: issue.trim(),
      status: status,
      createdAt: DateTime.now(),
      attachedImagePaths: attachedImagePaths,
      contactNote: contactNote,
    );
    await StorageService.saveClaim(claim);
    state = AsyncData(await StorageService.loadClaims());
    return claim;
  }

  Future<void> updateClaimStatus(WarrantyClaim claim, ClaimStatus next) async {
    final updated = claim.copyWith(status: next);
    await StorageService.saveClaim(updated);
    state = AsyncData(await StorageService.loadClaims());
  }
}

final productsProvider =
    AsyncNotifierProvider<ProductsNotifier, List<Product>>(
  ProductsNotifier.new,
);

class ProductsNotifier extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    final items = await StorageService.loadProducts();
    items.sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));
    return items;
  }

  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final items = await StorageService.loadProducts();
      items.sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));
      return items;
    });
  }

  Future<Product> addProduct({
    required Product product,
    List<String> documentPaths = const [],
  }) async {
    await StorageService.saveProduct(product);
    for (final path in documentPaths) {
      await ref.read(documentsProvider.notifier).addDocument(
            productId: product.id,
            type: DocumentType.invoice,
            filePath: path,
            caption: 'Chứng từ quét khi tạo hồ sơ',
          );
    }
    await _refreshAndSync();
    return product;
  }

  Future<void> updateProduct(Product product) async {
    await StorageService.saveProduct(product);
    await _refreshAndSync();
  }

  Future<void> deleteProduct(String id) async {
    await StorageService.deleteProduct(id);
    await _refreshAndSync();
    ref.invalidate(documentsProvider);
    ref.invalidate(claimsProvider);
  }

  Future<void> _refreshAndSync() async {
    final items = await StorageService.loadProducts();
    items.sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));
    state = AsyncData(items);
    final settings = ref.read(reminderSettingsProvider).value ??
        const WarrantyReminderSettings();
    await NotificationService.syncWarrantyReminders(
      products: items,
      settings: settings,
    );
  }
}

class WarrantyStats {
  const WarrantyStats({
    required this.totalCount,
    required this.activeCount,
    required this.expiringSoonCount,
    required this.expiredCount,
  });

  final int totalCount;
  final int activeCount;
  final int expiringSoonCount;
  final int expiredCount;
}

final warrantyStatsProvider = Provider<WarrantyStats>((ref) {
  final items = ref.watch(productsProvider).value ?? [];
  final warningDays =
      ref.watch(reminderSettingsProvider).value?.daysBeforeExpiry ?? 30;
  int active = 0;
  int soon = 0;
  int expired = 0;
  for (final p in items) {
    switch (p.status(warningDays: warningDays)) {
      case WarrantyStatus.active:
        active++;
      case WarrantyStatus.expiringSoon:
        soon++;
      case WarrantyStatus.expired:
        expired++;
    }
  }
  return WarrantyStats(
    totalCount: items.length,
    activeCount: active,
    expiringSoonCount: soon,
    expiredCount: expired,
  );
});
