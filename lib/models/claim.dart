enum ClaimStatus {
  draft('Bản nháp'),
  ready('Sẵn sàng gửi'),
  confirmed('Đã xác nhận gửi');

  const ClaimStatus(this.label);
  final String label;
}

class WarrantyClaim {
  const WarrantyClaim({
    required this.id,
    required this.productId,
    required this.issue,
    required this.status,
    required this.createdAt,
    this.attachedImagePaths = const [],
    this.contactNote,
  });

  final String id;
  final String productId;
  final String issue;
  final ClaimStatus status;
  final DateTime createdAt;
  final List<String> attachedImagePaths;
  final String? contactNote;

  WarrantyClaim copyWith({
    ClaimStatus? status,
    String? issue,
    List<String>? attachedImagePaths,
    String? contactNote,
  }) {
    return WarrantyClaim(
      id: id,
      productId: productId,
      issue: issue ?? this.issue,
      status: status ?? this.status,
      createdAt: createdAt,
      attachedImagePaths: attachedImagePaths ?? this.attachedImagePaths,
      contactNote: contactNote ?? this.contactNote,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'productId': productId,
        'issue': issue,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'attachedImagePaths': attachedImagePaths.join('||'),
        'contactNote': contactNote,
      };

  factory WarrantyClaim.fromMap(Map<String, dynamic> map) {
    final rawPaths = (map['attachedImagePaths'] as String?) ?? '';
    return WarrantyClaim(
      id: map['id'] as String,
      productId: map['productId'] as String,
      issue: map['issue'] as String,
      status: ClaimStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => ClaimStatus.draft,
      ),
      createdAt: DateTime.parse(map['createdAt'] as String),
      attachedImagePaths: rawPaths.isEmpty ? [] : rawPaths.split('||'),
      contactNote: map['contactNote'] as String?,
    );
  }
}

class WarrantyReminderSettings {
  const WarrantyReminderSettings({
    this.enabled = true,
    this.daysBeforeExpiry = 30,
  });

  final bool enabled;
  final int daysBeforeExpiry;

  WarrantyReminderSettings copyWith({
    bool? enabled,
    int? daysBeforeExpiry,
  }) {
    return WarrantyReminderSettings(
      enabled: enabled ?? this.enabled,
      daysBeforeExpiry: daysBeforeExpiry ?? this.daysBeforeExpiry,
    );
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'daysBeforeExpiry': daysBeforeExpiry,
      };

  factory WarrantyReminderSettings.fromMap(Map<String, dynamic> map) {
    return WarrantyReminderSettings(
      enabled: (map['enabled'] as bool?) ?? true,
      daysBeforeExpiry: (map['daysBeforeExpiry'] as int?) ?? 30,
    );
  }
}
