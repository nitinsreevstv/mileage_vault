enum GloveboxDocType {
  rc('RC', 'Registration Certificate (RC)'),
  drivingLicense('DL', 'Driving License');

  final String code;
  final String label;
  const GloveboxDocType(this.code, this.label);

  static GloveboxDocType fromCode(String code) {
    return GloveboxDocType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => GloveboxDocType.rc,
    );
  }
}

class GloveboxDocument {
  final String id;
  final GloveboxDocType docType;
  final String? vehicleId; // null for shared Driving License; set for RC
  final String? documentNumber;
  final DateTime? expiryDate;
  final String? attachmentPath; // Relative sandbox path (.webp or .pdf)
  final String? notes;
  final DateTime updatedAt;

  const GloveboxDocument({
    required this.id,
    required this.docType,
    this.vehicleId,
    this.documentNumber,
    this.expiryDate,
    this.attachmentPath,
    this.notes,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'doc_type': docType.code,
        'vehicle_id': vehicleId,
        'document_number': documentNumber,
        'expiry_date': expiryDate?.millisecondsSinceEpoch,
        'attachment_path': attachmentPath,
        'notes': notes,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory GloveboxDocument.fromMap(Map<String, dynamic> map) =>
      GloveboxDocument(
        id: map['id'] as String,
        docType: GloveboxDocType.fromCode(map['doc_type'] as String),
        vehicleId: map['vehicle_id'] as String?,
        documentNumber: map['document_number'] as String?,
        expiryDate: map['expiry_date'] != null
            ? DateTime.fromMillisecondsSinceEpoch(map['expiry_date'] as int)
            : null,
        attachmentPath: map['attachment_path'] as String?,
        notes: map['notes'] as String?,
        updatedAt:
            DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      );
}