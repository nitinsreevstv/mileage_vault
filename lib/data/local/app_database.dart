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
            primary_tank_capacity REAL,
            secondary_tank_capacity REAL,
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
            is_full_tank INTEGER NOT NULL DEFAULT 0,
            tank_level_after_pct REAL,
            computed_distance REAL,
            computed_mileage REAL,
            mileage_accuracy TEXT,
            is_mixed_fuel_interval INTEGER NOT NULL DEFAULT 0,
            fuel_provider TEXT,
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

        await _createV2Tables(db);
        await _createV4Tables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(db);
        }
        if (oldVersion < 3) {
          await _upgradeToV3(db);
        }
        if (oldVersion < 4) {
          await _createV4Tables(db);
        }
        if (oldVersion < 5) {
          await _upgradeToV5(db);
        }
      },
    );
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS insurance_records (
        id TEXT PRIMARY KEY,
        vehicle_id TEXT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
        company_name TEXT NOT NULL,
        insurance_type TEXT NOT NULL,
        policy_number TEXT,
        amount REAL NOT NULL,
        start_date INTEGER NOT NULL,
        expiry_date INTEGER NOT NULL,
        attachment_path TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_insurance_vehicle_expiry
      ON insurance_records(vehicle_id, expiry_date DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS challan_records (
        id TEXT PRIMARY KEY,
        vehicle_id TEXT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
        paid_at INTEGER NOT NULL,
        amount REAL NOT NULL,
        reason TEXT NOT NULL,
        place TEXT NOT NULL,
        challan_number TEXT,
        receipt_path TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_challan_vehicle_time
      ON challan_records(vehicle_id, paid_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS fastag_recharges (
        id TEXT PRIMARY KEY,
        vehicle_id TEXT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
        recharged_at INTEGER NOT NULL,
        amount REAL NOT NULL,
        provider TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_fastag_vehicle_time
      ON fastag_recharges(vehicle_id, recharged_at DESC)
    ''');
  }

  Future<void> _upgradeToV3(Database db) async {
    await _addColumnIfMissing(
      db,
      'vehicles',
      'primary_tank_capacity',
      'REAL',
    );
    await _addColumnIfMissing(
      db,
      'vehicles',
      'secondary_tank_capacity',
      'REAL',
    );
    await _addColumnIfMissing(
      db,
      'fuel_logs',
      'is_full_tank',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'fuel_logs',
      'tank_level_after_pct',
      'REAL',
    );
    await _addColumnIfMissing(
      db,
      'fuel_logs',
      'mileage_accuracy',
      'TEXT',
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }
  Future<void> _createV4Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS puc_records (
        id TEXT PRIMARY KEY,
        vehicle_id TEXT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
        test_date INTEGER NOT NULL,
        expiry_date INTEGER NOT NULL,
        fee REAL NOT NULL DEFAULT 0,
        certificate_number TEXT,
        testing_center TEXT,
        attachment_path TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_puc_vehicle_expiry
      ON puc_records(vehicle_id, expiry_date DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS glovebox_documents (
        id TEXT PRIMARY KEY,
        doc_type TEXT NOT NULL,
        vehicle_id TEXT REFERENCES vehicles(id) ON DELETE CASCADE,
        document_number TEXT,
        expiry_date INTEGER,
        attachment_path TEXT,
        notes TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_glovebox_type_vehicle
      ON glovebox_documents(doc_type, vehicle_id)
    ''');
  }
  Future<void> _upgradeToV5(Database db) async {
    await _addColumnIfMissing(
      db,
      'fuel_logs',
      'fuel_provider',
      'TEXT',
    );
  }
}