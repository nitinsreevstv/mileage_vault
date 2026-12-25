enum PucStatus { active, expiringSoon, expired }

class PucRecord {
  final String id;
  final String vehicleId;
  final DateTime testDate;
  final DateTime expiryDate;
  final double fee;
  final String? certificateNumber;
  final String? testingCenter;
  final String? attachmentPath; // Relative sandbox path (.webp or .pdf)
  final String? notes;

  const PucRecord({
    required this.id,
    required this.vehicleId,
    required this.testDate,
    required this.expiryDate,
    this.fee = 0.0,
    this.certificateNumber,
    this.testingCenter,
    this.attachmentPath,
    this.notes,
  });

  int daysRemaining({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return exp.difference(today).inDays;
  }

  PucStatus status({DateTime? referenceDate}) {
    final days = daysRemaining(referenceDate: referenceDate);
    if (days < 0) return PucStatus.expired;
    if (days <= 30) return PucStatus.expiringSoon;
    return PucStatus.active;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'vehicle_id': vehicleId,
        'test_date': testDate.millisecondsSinceEpoch,
        'expiry_date': expiryDate.millisecondsSinceEpoch,
        'fee': fee,
        'certificate_number': certificateNumber,
        'testing_center': testingCenter,
        'attachment_path': attachmentPath,
        'notes': notes,
      };

  factory PucRecord.fromMap(Map<String, dynamic> map) => PucRecord(
        id: map['id'] as String,
        vehicleId: map['vehicle_id'] as String,
        testDate: DateTime.fromMillisecondsSinceEpoch(map['test_date'] as int),
        expiryDate:
            DateTime.fromMillisecondsSinceEpoch(map['expiry_date'] as int),
        fee: (map['fee'] as num? ?? 0).toDouble(),
        certificateNumber: map['certificate_number'] as String?,
        testingCenter: map['testing_center'] as String?,
        attachmentPath: map['attachment_path'] as String?,
        notes: map['notes'] as String?,
      );
}