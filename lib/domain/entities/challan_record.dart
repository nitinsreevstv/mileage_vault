class ChallanRecord {
  final String id;
  final String vehicleId;
  final DateTime paidAt;
  final double amount;
  final String reason;
  final String place;
  final String? challanNumber;
  final String? receiptPath;
  final String? notes;

  const ChallanRecord({
    required this.id,
    required this.vehicleId,
    required this.paidAt,
    required this.amount,
    required this.reason,
    required this.place,
    this.challanNumber,
    this.receiptPath,
    this.notes,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'vehicle_id': vehicleId,
        'paid_at': paidAt.millisecondsSinceEpoch,
        'amount': amount,
        'reason': reason,
        'place': place,
        'challan_number': challanNumber,
        'receipt_path': receiptPath,
        'notes': notes,
      };

  factory ChallanRecord.fromMap(Map<String, dynamic> map) => ChallanRecord(
        id: map['id'] as String,
        vehicleId: map['vehicle_id'] as String,
        paidAt: DateTime.fromMillisecondsSinceEpoch(map['paid_at'] as int),
        amount: (map['amount'] as num).toDouble(),
        reason: map['reason'] as String,
        place: map['place'] as String,
        challanNumber: map['challan_number'] as String?,
        receiptPath: map['receipt_path'] as String?,
        notes: map['notes'] as String?,
      );
}
