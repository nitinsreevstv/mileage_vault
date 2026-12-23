import 'package:sqflite/sqflite.dart';
import '../../domain/entities/fuel_log.dart';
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

  Future<void> addVehicle(Vehicle vehicle) async {
    final existing = await getVehicles();
    VehicleGuard.validateCanAdd(
      currentVehicleCount: existing.length,
      name: vehicle.name,
      primaryFuel: vehicle.primaryFuel,
      secondaryFuel: vehicle.secondaryFuel,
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
      initialOdometer: vehicle.initialOdometer,
    );
    final db = await _database.database;
    await db.update(
      'vehicles',
      vehicle.toMap(),
      where: 'id = ?',
      whereArgs: [vehicle.id],
    );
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

    final updatedList = [
      ...existing.where((e) => e.id != log.id),
      log,
    ];
    final recalculated = MileageEngine.recalculateChain(updatedList);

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
    final remaining = existing.where((e) => e.id != logId).toList();
    final recalculated = MileageEngine.recalculateChain(remaining);

    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.delete('fuel_logs', where: 'id = ?', whereArgs: [logId]);
      for (final item in recalculated) {
        await txn.update(
          'fuel_logs',
          {
            'computed_distance': item.computedDistance,
            'computed_mileage': item.computedMileage,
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

  // ---------------- FULL EXPORT / ATOMIC RESTORE ----------------

  Future<Map<String, List<Map<String, dynamic>>>> exportAllTables() async {
    final db = await _database.database;
    return {
      'vehicles': await db.query('vehicles'),
      'fuel_logs': await db.query('fuel_logs'),
      'service_records': await db.query('service_records'),
      'service_parts': await db.query('service_parts'),
    };
  }

  Future<void> restoreAllTablesAtomically(
    Map<String, dynamic> payload,
  ) async {
    final db = await _database.database;
    await db.transaction((txn) async {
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
    });
  }
}
