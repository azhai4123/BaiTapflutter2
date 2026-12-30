enum OcrErrorType {
  none,
  blurryImage,
  missingFields,
  invalidDate,
  permissionDenied,
  engineError,
}

class WarrantyOcrResult {
  const WarrantyOcrResult({
    required this.rawText,
    this.productName,
    this.category = 'Laptop / PC',
    this.purchaseDate,
    this.warrantyMonths,
    this.warrantyEndDate,
    this.serialNumber,
    this.seller,
    this.emoji = '📦',
    this.confidence = 0.0,
    this.errorType = OcrErrorType.none,
    this.warningMessage,
    this.lowConfidenceFields = const [],
    this.photoPaths = const [],
  });

  final String rawText;
  final String? productName;
  final String category;
  final DateTime? purchaseDate;
  final int? warrantyMonths;
  final DateTime? warrantyEndDate;
  final String? serialNumber;
  final String? seller;
  final String emoji;
  final double confidence;
  final OcrErrorType errorType;
  final String? warningMessage;
  final List<String> lowConfidenceFields;
  final List<String> photoPaths;

  bool get hasWarning => errorType != OcrErrorType.none || warningMessage != null;
}
