enum WarrantyStatus {
  active('Đang bảo hành'),
  expiringSoon('Sắp hết hạn'),
  expired('Hết bảo hành');

  const WarrantyStatus(this.label);
  final String label;
}

class ProductCategories {
  ProductCategories._();

  static const List<String> all = [
    'Laptop / PC',
    'Âm thanh',
    'Gia dụng',
    'Điện thoại',
    'Thiết bị khác',
  ];
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.purchaseDate,
    required this.warrantyMonths,
    required this.warrantyEndDate,
    required this.serialNumber,
    required this.seller,
    this.imagePath,
    this.emoji = '📦',
    this.notes,
    this.ocrConfidence = 1.0,
    this.isEndDateConfirmed = true,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String category;
  final DateTime purchaseDate;
  final int warrantyMonths;
  final DateTime warrantyEndDate;
  final String serialNumber;
  final String seller;
  final String? imagePath;
  final String emoji;
  final String? notes;
  final double ocrConfidence;
  final bool isEndDateConfirmed;
  final DateTime createdAt;

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  int daysRemaining([DateTime? reference]) {
    final today = dateOnly(reference ?? DateTime.now());
    final end = dateOnly(warrantyEndDate);
    return end.difference(today).inDays;
  }

  WarrantyStatus status({DateTime? reference, int warningDays = 30}) {
    final remaining = daysRemaining(reference);
    if (remaining < 0) return WarrantyStatus.expired;
    if (remaining <= warningDays) return WarrantyStatus.expiringSoon;
    return WarrantyStatus.active;
  }

  String remainingLabel([DateTime? reference]) {
    final days = daysRemaining(reference);
    if (days < 0) return 'Hết hạn ${days.abs()} ngày';
    if (days == 0) return 'Hết hạn hôm nay';
    if (days < 30) return 'Còn $days ngày';
    if (days < 365) {
      final months = (days / 30).round();
      return 'Còn $months tháng';
    }
    final years = (days / 365).round();
    return 'Còn $years năm';
  }

  Product copyWith({
    String? id,
    String? name,
    String? category,
    DateTime? purchaseDate,
    int? warrantyMonths,
    DateTime? warrantyEndDate,
    String? serialNumber,
    String? seller,
    String? imagePath,
    String? emoji,
    String? notes,
    double? ocrConfidence,
    bool? isEndDateConfirmed,
    DateTime? createdAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      warrantyEndDate: warrantyEndDate ?? this.warrantyEndDate,
      serialNumber: serialNumber ?? this.serialNumber,
      seller: seller ?? this.seller,
      imagePath: imagePath ?? this.imagePath,
      emoji: emoji ?? this.emoji,
      notes: notes ?? this.notes,
      ocrConfidence: ocrConfidence ?? this.ocrConfidence,
      isEndDateConfirmed: isEndDateConfirmed ?? this.isEndDateConfirmed,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'purchaseDate': purchaseDate.toIso8601String(),
        'warrantyMonths': warrantyMonths,
        'warrantyEndDate': warrantyEndDate.toIso8601String(),
        'serialNumber': serialNumber,
        'seller': seller,
        'imagePath': imagePath,
        'emoji': emoji,
        'notes': notes,
        'ocrConfidence': ocrConfidence,
        'isEndDateConfirmed': isEndDateConfirmed ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String,
      purchaseDate: DateTime.parse(map['purchaseDate'] as String),
      warrantyMonths: (map['warrantyMonths'] as num).toInt(),
      warrantyEndDate: DateTime.parse(map['warrantyEndDate'] as String),
      serialNumber: map['serialNumber'] as String,
      seller: map['seller'] as String,
      imagePath: map['imagePath'] as String?,
      emoji: (map['emoji'] as String?) ?? '📦',
      notes: map['notes'] as String?,
      ocrConfidence: (map['ocrConfidence'] as num?)?.toDouble() ?? 1.0,
      isEndDateConfirmed: (map['isEndDateConfirmed'] == 1) ||
          (map['isEndDateConfirmed'] == true),
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
