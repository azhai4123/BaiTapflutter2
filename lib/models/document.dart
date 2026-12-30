enum DocumentType {
  invoice('Hóa đơn mua hàng'),
  warrantyCard('Phiếu bảo hành'),
  serialLabel('Tem serial'),
  defectPhoto('Ảnh lỗi thiết bị'),
  other('Tài liệu khác');

  const DocumentType(this.label);
  final String label;
}

class WarrantyDocument {
  const WarrantyDocument({
    required this.id,
    required this.productId,
    required this.type,
    required this.filePath,
    this.caption,
  });

  final String id;
  final String productId;
  final DocumentType type;
  final String filePath;
  final String? caption;

  Map<String, dynamic> toMap() => {
        'id': id,
        'productId': productId,
        'type': type.name,
        'filePath': filePath,
        'caption': caption,
      };

  factory WarrantyDocument.fromMap(Map<String, dynamic> map) {
    return WarrantyDocument(
      id: map['id'] as String,
      productId: map['productId'] as String,
      type: DocumentType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => DocumentType.invoice,
      ),
      filePath: map['filePath'] as String,
      caption: map['caption'] as String?,
    );
  }
}
