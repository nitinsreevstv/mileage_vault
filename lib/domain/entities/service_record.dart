enum PartActionType {
  replaced('REPLACED', 'Replaced'),
  repaired('REPAIRED', 'Repaired'),
  cleaned('CLEANED', 'Cleaned'),
  checked('CHECKED', 'Checked');

  final String code;
  final String label;
  const PartActionType(this.code, this.label);

  static PartActionType fromCode(String code) {
    return PartActionType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => PartActionType.replaced,
    );
  }
}

class ServicePart {
  final String id;
  final String serviceId;
  final String partName;
  final PartActionType actionType;
  final double? partCost;

  const ServicePart({
    required this.id,
    required this.serviceId,
    required this.partName,
    required this.actionType,
    this.partCost,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'service_id': serviceId,
        'part_name': partName,
        'action_type': actionType.code,
        'part_cost': partCost,
      };

  factory ServicePart.fromMap(Map<String, dynamic> map) => ServicePart(
        id: map['id'] as String,
        serviceId: map['service_id'] as String,
        partName: map['part_name'] as String,
        actionType: PartActionType.fromCode(map['action_type'] as String),
        partCost: (map['part_cost'] as num?)?.toDouble(),
      );
}

class ServiceRecord {
  final String id;
  final String vehicleId;
  final DateTime servicedAt;
  final double odometerKm;
  final String serviceCenter;
  final double totalCost;
  final String? receiptPath;
  final String? notes;
  final List<ServicePart> parts;

  const ServiceRecord({
    required this.id,
    required this.vehicleId,
    required this.servicedAt,
    required this.odometerKm,
    required this.serviceCenter,
    required this.totalCost,
    this.receiptPath,
    this.notes,
    this.parts = const [],
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'vehicle_id': vehicleId,
        'serviced_at': servicedAt.millisecondsSinceEpoch,
        'odometer_km': odometerKm,
        'service_center': serviceCenter,
        'total_cost': totalCost,
        'receipt_path': receiptPath,
        'notes': notes,
      };

  factory ServiceRecord.fromMap(
    Map<String, dynamic> map, {
    List<ServicePart> parts = const [],
  }) =>
      ServiceRecord(
        id: map['id'] as String,
        vehicleId: map['vehicle_id'] as String,
        servicedAt:
            DateTime.fromMillisecondsSinceEpoch(map['serviced_at'] as int),
        odometerKm: (map['odometer_km'] as num).toDouble(),
        serviceCenter: map['service_center'] as String,
        totalCost: (map['total_cost'] as num).toDouble(),
        receiptPath: map['receipt_path'] as String?,
        notes: map['notes'] as String?,
        parts: parts,
      );
}
