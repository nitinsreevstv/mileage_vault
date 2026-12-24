class FastagRecharge {
  final String id;
  final String vehicleId;
  final DateTime rechargedAt;
  final double amount;
  final String? provider;
  final String? notes;

  const FastagRecharge({
    required this.id,
    required this.vehicleId,
    required this.rechargedAt,
    required this.amount,
    this.provider,
    this.notes,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'vehicle_id': vehicleId,
        'recharged_at': rechargedAt.millisecondsSinceEpoch,
        'amount': amount,
        'provider': provider,
        'notes': notes,
      };

  factory FastagRecharge.fromMap(Map<String, dynamic> map) => FastagRecharge(
        id: map['id'] as String,
        vehicleId: map['vehicle_id'] as String,
        rechargedAt:
            DateTime.fromMillisecondsSinceEpoch(map['recharged_at'] as int),
        amount: (map['amount'] as num).toDouble(),
        provider: map['provider'] as String?,
        notes: map['notes'] as String?,
      );
}
