import 'package:sqflite/sqflite.dart';
import '../../domain/entities/challan_record.dart';
import '../../domain/entities/fastag_recharge.dart';
import '../../domain/entities/fuel_log.dart';
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/service_record.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/mileage_engine.dart';
import '../../domain/services/vehicle_guard.dart';
import '../local/app_database.dart';

class VaultRepository {
  final AppDatabase _database;

  VaultRepository(this._database);

  // ---------------- VEHICLES ----------------

  Future<List<Vehicle>> getVehicles() async {
    final db = await _database.database;
    final rows = await db.query('vehicles', orderBy: 'created_at ASC');
    return rows.map(Vehicle.fromMap).toList();
  }

Future<Vehicle?> getVehicleById(String vehicleId) async {
    final db = await _database.database;
    final rows = await db.query(
      'vehicles',
      where: 'id = ?',
      whereArgs: [vehicleId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Vehicle.fromMap(rows.first);
  }

  Future<void> addVehicle(Vehicle vehicle) async {
    final existing = await getVehicles();
    VehicleGuard.validateCanAdd(
      currentVehicleCount: existing.length,
      name: vehicle.name,
      primaryFuel: vehicle.primaryFuel,
      secondaryFuel: vehicle.secondaryFuel,
      primaryTankCapacity: vehicle.primaryTankCapacity,
      secondaryTankCapacity: vehicle.secondaryTankCapacity,
      initialOdometer: vehicle.initialOdometer,
    );
    final db = await _database.database;
    await db.insert(
      'vehicles',
      vehicle.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<void> updateVehicle(Vehicle vehicle) async {
    VehicleGuard.validateFields(
      name: vehicle.name,
      primaryFuel: vehicle.primaryFuel,
      secondaryFuel: vehicle.secondaryFuel,
      primaryTankCapacity: vehicle.primaryTankCapacity,
      secondaryTankCapacity: vehicle.secondaryTankCapacity,
      initialOdometer: vehicle.initialOdometer,
    );
    final db = await _database.database;
    await db.update(
      'vehicles',
      vehicle.toMap(),
      where: 'id = ?',
      whereArgs: [vehicle.id],
    );

    // Recalculate existing logs in case tank capacity changed
    final existingLogs = await getFuelLogs(vehicle.id);
    if (existingLogs.isNotEmpty) {
      final recalculated =
          MileageEngine.recalculateChain(existingLogs, vehicle: vehicle);
      await db.transaction((txn) async {
        for (final item in recalculated) {
          await txn.update(
            'fuel_logs',
            {
              'computed_distance': item.computedDistance,
              'computed_mileage': item.computedMileage,
              'mileage_accuracy': item.mileageAccuracy?.code,
              'is_mixed_fuel_interval': item.isMixedFuelInterval ? 1 : 0,
            },
            where: 'id = ?',
            whereArgs: [item.id],
          );
        }
      });
    }
  }

  Future<void> deleteVehicle(String vehicleId) async {
    final db = await _database.database;
    await db.delete('vehicles', where: 'id = ?', whereArgs: [vehicleId]);
  }

  // ---------------- FUEL LOGS ----------------

  Future<List<FuelLog>> getFuelLogs(String vehicleId) async {
    final db = await _database.database;
    final rows = await db.query(
      'fuel_logs',
      where: 'vehicle_id = ?',
      whereArgs: [vehicleId],
      orderBy: 'filled_at DESC, odometer_km DESC',
    );
    return rows.map(FuelLog.fromMap).toList();
  }

Future<void> saveFuelLog(FuelLog log) async {
    final existing = await getFuelLogs(log.vehicleId);
    MileageEngine.validateOdometerOrder(
      existingLogs: existing,
      filledAt: log.filledAt,
      odometerKm: log.odometerKm,
      editingLogId: log.id,
    );

    final vehicle = await getVehicleById(log.vehicleId);
    final updatedList = [
      ...existing.where((e) => e.id != log.id),
      log,
    ];
    final recalculated =
        MileageEngine.recalculateChain(updatedList, vehicle: vehicle);

    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.insert(
        'fuel_logs',
        log.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final item in recalculated) {
        await txn.update(
          'fuel_logs',
          {
            'computed_distance': item.computedDistance,
            'computed_mileage': item.computedMileage,
            'mileage_accuracy': item.mileageAccuracy?.code,
            'is_mixed_fuel_interval': item.isMixedFuelInterval ? 1 : 0,
          },
          where: 'id = ?',
          whereArgs: [item.id],
        );
      }
    });
  }

  Future<void> deleteFuelLog(String vehicleId, String logId) async {
    final existing = await getFuelLogs(vehicleId);
    final vehicle = await getVehicleById(vehicleId);
    final remaining = existing.where((e) => e.id != logId).toList();
    final recalculated =
        MileageEngine.recalculateChain(remaining, vehicle: vehicle);

    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.delete('fuel_logs', where: 'id = ?', whereArgs: [logId]);
      for (final item in recalculated) {
        await txn.update(
          'fuel_logs',
          {
            'computed_distance': item.computedDistance,
            'computed_mileage': item.computedMileage,
            'mileage_accuracy': item.mileageAccuracy?.code,
            'is_mixed_fuel_interval': item.isMixedFuelInterval ? 1 : 0,
          },
          where: 'id = ?',
          whereArgs: [item.id],
        );
      }
    });
  }

  // ---------------- SERVICE RECORDS ----------------

  Future<List<ServiceRecord>> getServiceRecords(String vehicleId) async {
    final db = await _database.database;
    final rows = await db.query(
      'service_records',
      where: 'vehicle_id = ?',
      whereArgs: [vehicleId],
      orderBy: 'serviced_at DESC',
    );
    if (rows.isEmpty) return [];

    final serviceIds = rows.map((r) => r['id'] as String).toList();
    final placeholders = List.filled(serviceIds.length, '?').join(',');
    final partRows = await db.query(
      'service_parts',
      where: 'service_id IN ($placeholders)',
      whereArgs: serviceIds,
    );

    final Map<String, List<ServicePart>> partsByService = {};
    for (final pRow in partRows) {
      final part = ServicePart.fromMap(pRow);
      partsByService.putIfAbsent(part.serviceId, () => []).add(part);
    }

    return rows
        .map((r) => ServiceRecord.fromMap(
              r,
              parts: partsByService[r['id'] as String] ?? const [],
            ))
        .toList();
  }

  Future<void> saveServiceRecord(ServiceRecord record) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.insert(
        'service_records',
        record.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'service_parts',
        where: 'service_id = ?',
        whereArgs: [record.id],
      );
      for (final part in record.parts) {
        await txn.insert('service_parts', part.toMap());
      }
    });
  }

  Future<void> deleteServiceRecord(String serviceId) async {
    final db = await _database.database;
    await db.delete('service_records', where: 'id = ?', whereArgs: [serviceId]);
  }

  // ---------------- INSURANCE RECORDS ----------------

  Future<List<InsuranceRecord>> getInsuranceRecords(String vehicleId) async {
    final db = await _database.database;
    final rows = await db.query(
      'insurance_records',
      where: 'vehicle_id = ?',
      whereArgs: [vehicleId],
      orderBy: 'expiry_date DESC',
    );
    return rows.map(InsuranceRecord.fromMap).toList();
  }

  Future<Map<Vehicle, InsuranceRecord>> getLatestInsurancePerVehicle() async {
    final vehicles = await getVehicles();
    final Map<Vehicle, InsuranceRecord> latest = {};
    for (final v in vehicles) {
      final list = await getInsuranceRecords(v.id);
      if (list.isNotEmpty) {
        latest[v] = list.first;
      }
    }
    return latest;
  }

  Future<void> saveInsuranceRecord(InsuranceRecord record) async {
    final db = await _database.database;
    await db.insert(
      'insurance_records',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteInsuranceRecord(String id) async {
    final db = await _database.database;
    await db.delete('insurance_records', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- CHALLAN RECORDS ----------------

  Future<List<ChallanRecord>> getChallanRecords(String vehicleId) async {
    final db = await _database.database;
    final rows = await db.query(
      'challan_records',
      where: 'vehicle_id = ?',
      whereArgs: [vehicleId],
      orderBy: 'paid_at DESC',
    );
    return rows.map(ChallanRecord.fromMap).toList();
  }

  Future<void> saveChallanRecord(ChallanRecord record) async {
    final db = await _database.database;
    await db.insert(
      'challan_records',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteChallanRecord(String id) async {
    final db = await _database.database;
    await db.delete('challan_records', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- FASTAG RECHARGES ----------------

  Future<List<FastagRecharge>> getFastagRecharges(String vehicleId) async {
    final db = await _database.database;
    final rows = await db.query(
      'fastag_recharges',
      where: 'vehicle_id = ?',
      whereArgs: [vehicleId],
      orderBy: 'recharged_at DESC',
    );
    return rows.map(FastagRecharge.fromMap).toList();
  }

  Future<void> saveFastagRecharge(FastagRecharge record) async {
    final db = await _database.database;
    await db.insert(
      'fastag_recharges',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteFastagRecharge(String id) async {
    final db = await _database.database;
    await db.delete('fastag_recharges', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- FULL EXPORT / ATOMIC RESTORE (v1 & v2 compatible) ----------------

  Future<Map<String, List<Map<String, dynamic>>>> exportAllTables() async {
    final db = await _database.database;
    return {
      'vehicles': await db.query('vehicles'),
      'fuel_logs': await db.query('fuel_logs'),
      'service_records': await db.query('service_records'),
      'service_parts': await db.query('service_parts'),
      'insurance_records': await db.query('insurance_records'),
      'challan_records': await db.query('challan_records'),
      'fastag_recharges': await db.query('fastag_recharges'),
    };
  }

  Future<void> restoreAllTablesAtomically(
    Map<String, dynamic> payload,
  ) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.delete('fastag_recharges');
      await txn.delete('challan_records');
      await txn.delete('insurance_records');
      await txn.delete('service_parts');
      await txn.delete('service_records');
      await txn.delete('fuel_logs');
      await txn.delete('vehicles');

      for (final v in (payload['vehicles'] as List<dynamic>? ?? [])) {
        await txn.insert('vehicles', Map<String, dynamic>.from(v as Map));
      }
      for (final f in (payload['fuel_logs'] as List<dynamic>? ?? [])) {
        await txn.insert('fuel_logs', Map<String, dynamic>.from(f as Map));
      }
      for (final s in (payload['service_records'] as List<dynamic>? ?? [])) {
        await txn.insert('service_records', Map<String, dynamic>.from(s as Map));
      }
      for (final p in (payload['service_parts'] as List<dynamic>? ?? [])) {
        await txn.insert('service_parts', Map<String, dynamic>.from(p as Map));
      }
      for (final i in (payload['insurance_records'] as List<dynamic>? ?? [])) {
        await txn.insert(
            'insurance_records', Map<String, dynamic>.from(i as Map));
      }
      for (final c in (payload['challan_records'] as List<dynamic>? ?? [])) {
        await txn.insert('challan_records', Map<String, dynamic>.from(c as Map));
      }
      for (final t in (payload['fastag_recharges'] as List<dynamic>? ?? [])) {
        await txn.insert('fastag_recharges', Map<String, dynamic>.from(t as Map));
      }
    });
  }
}
