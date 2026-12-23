import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'mileage_vault.db');

    return openDatabase(
      path,
      version: AppConstants.dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE vehicles (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            vehicle_type TEXT NOT NULL,
            registration_no TEXT,
            primary_fuel TEXT NOT NULL,
            secondary_fuel TEXT,
            initial_odometer REAL NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE fuel_logs (
            id TEXT PRIMARY KEY,
            vehicle_id TEXT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
            filled_at INTEGER NOT NULL,
            odometer_km REAL NOT NULL,
            fuel_type TEXT NOT NULL,
            fuel_unit TEXT NOT NULL,
            price_per_unit REAL NOT NULL,
            amount_paid REAL NOT NULL,
            expected_quantity REAL NOT NULL,
            actual_quantity REAL NOT NULL,
            computed_distance REAL,
            computed_mileage REAL,
            is_mixed_fuel_interval INTEGER NOT NULL DEFAULT 0,
            station_name TEXT,
            notes TEXT
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_fuel_vehicle_time
          ON fuel_logs(vehicle_id, filled_at DESC, odometer_km DESC)
        ''');

        await db.execute('''
          CREATE TABLE service_records (
            id TEXT PRIMARY KEY,
            vehicle_id TEXT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
            serviced_at INTEGER NOT NULL,
            odometer_km REAL NOT NULL,
            service_center TEXT NOT NULL,
            total_cost REAL NOT NULL,
            receipt_path TEXT,
            notes TEXT
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_service_vehicle_time
          ON service_records(vehicle_id, serviced_at DESC)
        ''');

        await db.execute('''
          CREATE TABLE service_parts (
            id TEXT PRIMARY KEY,
            service_id TEXT NOT NULL REFERENCES service_records(id) ON DELETE CASCADE,
            part_name TEXT NOT NULL,
            action_type TEXT NOT NULL,
            part_cost REAL
          )
        ''');
      },
    );
  }
}
