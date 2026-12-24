enum InsuranceType {
  comprehensive('COMPREHENSIVE', 'Comprehensive'),
  thirdParty('THIRD_PARTY', 'Third-Party'),
  zeroDep('ZERO_DEP', 'Zero Depreciation'),
  ownDamage('OWN_DAMAGE', 'Own Damage');

  final String code;
  final String label;
  const InsuranceType(this.code, this.label);

  static InsuranceType fromCode(String code) {
    return InsuranceType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => InsuranceType.comprehensive,
    );
  }
}

enum InsuranceStatus { active, expiringSoon, expired }

class InsuranceRecord {
  final String id;
  final String vehicleId;
  final String companyName;
  final InsuranceType insuranceType;
  final String? policyNumber;
  final double amount;
  final DateTime startDate;
  final DateTime expiryDate;
  final String? attachmentPath; // Relative path inside app sandbox (.webp or .pdf)
  final String? notes;

  const InsuranceRecord({
    required this.id,
    required this.vehicleId,
    required this.companyName,
    required this.insuranceType,
    this.policyNumber,
    required this.amount,
    required this.startDate,
    required this.expiryDate,
    this.attachmentPath,
    this.notes,
  });

  int daysRemaining({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return exp.difference(today).inDays;
  }

  InsuranceStatus status({DateTime? referenceDate}) {
    final days = daysRemaining(referenceDate: referenceDate);
    if (days < 0) return InsuranceStatus.expired;
    if (days <= 30) return InsuranceStatus.expiringSoon;
    return InsuranceStatus.active;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'vehicle_id': vehicleId,
        'company_name': companyName,
        'insurance_type': insuranceType.code,
        'policy_number': policyNumber,
        'amount': amount,
        'start_date': startDate.millisecondsSinceEpoch,
        'expiry_date': expiryDate.millisecondsSinceEpoch,
        'attachment_path': attachmentPath,
        'notes': notes,
      };

  factory InsuranceRecord.fromMap(Map<String, dynamic> map) => InsuranceRecord(
        id: map['id'] as String,
        vehicleId: map['vehicle_id'] as String,
        companyName: map['company_name'] as String,
        insuranceType: InsuranceType.fromCode(map['insurance_type'] as String),
        policyNumber: map['policy_number'] as String?,
        amount: (map['amount'] as num).toDouble(),
        startDate: DateTime.fromMillisecondsSinceEpoch(map['start_date'] as int),
        expiryDate:
            DateTime.fromMillisecondsSinceEpoch(map['expiry_date'] as int),
        attachmentPath: map['attachment_path'] as String?,
        notes: map['notes'] as String?,
      );
}
