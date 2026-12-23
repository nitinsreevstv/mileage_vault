import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_constants.dart';
import '../repositories/vault_repository.dart';
import 'receipt_storage_service.dart';

class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

class BackupService {
  final VaultRepository _repo;
  final ReceiptStorageService _receiptStorage;

  BackupService(this._repo, this._receiptStorage);

  /// 1-Tap Local Backup: bundles data.json, SHA-256 manifest, and compressed receipts into a .zip
  Future<File> createAndShareBackup() async {
    final tables = await _repo.exportAllTables();
    final dataJsonString = jsonEncode(tables);
    final dataBytes = utf8.encode(dataJsonString);
    final checksum = sha256.convert(dataBytes).toString();

    final manifest = {
      'app': AppConstants.appName,
      'appVersion': AppConstants.appVersion,
      'schemaVersion': AppConstants.backupSchemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'sha256': checksum,
    };
    final manifestBytes = utf8.encode(jsonEncode(manifest));

    final archive = Archive()
      ..addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes))
      ..addFile(ArchiveFile('data.json', dataBytes.length, dataBytes));

    final receiptsDir = await _receiptStorage.getReceiptsDirectory();
    if (await receiptsDir.exists()) {
      await for (final entity in receiptsDir.list()) {
        if (entity is File) {
          final bytes = await entity.readAsBytes();
          final relPath = 'receipts/${p.basename(entity.path)}';
          archive.addFile(ArchiveFile(relPath, bytes.length, bytes));
        }
      }
    }

    final zipBytes = ZipEncoder().encode(archive);
    if (zipBytes == null) {
      throw const BackupException('Failed to encode backup archive.');
    }

    final tempDir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final outFile = File(p.join(tempDir.path, 'MileageVault_Backup_$stamp.zip'));
    await outFile.writeAsBytes(zipBytes, flush: true);

    await Share.shareXFiles(
      [XFile(outFile.path, mimeType: 'application/zip')],
      subject: 'MileageVault Local Backup ($stamp)',
    );
    return outFile;
  }

  /// 1-Tap Local Restore: picks a .zip, verifies SHA-256 & schema, and restores atomically.
  Future<bool> pickAndRestoreBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (result == null || result.files.single.path == null) {
      return false;
    }

    final file = File(result.files.single.path!);
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    ArchiveFile? manifestFile;
    ArchiveFile? dataFile;
    for (final item in archive) {
      if (item.name == 'manifest.json') manifestFile = item;
      if (item.name == 'data.json') dataFile = item;
    }

    if (manifestFile == null || dataFile == null) {
      throw const BackupException('Invalid backup file: missing manifest or data.');
    }

    final manifestMap = jsonDecode(utf8.decode(manifestFile.content as List<int>))
        as Map<String, dynamic>;
    final schemaVersion = manifestMap['schemaVersion'] as int? ?? 0;
    if (schemaVersion > AppConstants.backupSchemaVersion) {
      throw const BackupException(
        'This backup was created by a newer version of MileageVault. Please update the app first.',
      );
    }

    final rawDataBytes = dataFile.content as List<int>;
    final expectedSha = manifestMap['sha256'] as String?;
    final actualSha = sha256.convert(rawDataBytes).toString();
    if (expectedSha != null && expectedSha != actualSha) {
      throw const BackupException(
        'Backup integrity check failed (checksum mismatch). Existing data was not modified.',
      );
    }

    final payload =
        jsonDecode(utf8.decode(rawDataBytes)) as Map<String, dynamic>;

    // Atomic SQLite restore first
    await _repo.restoreAllTablesAtomically(payload);

    // Restore receipt images safely (prevent path traversal)
    final receiptsDir = await _receiptStorage.getReceiptsDirectory();
    for (final item in archive) {
      if (item.isFile && item.name.startsWith('receipts/')) {
        final safeName = p.basename(item.name);
        final outFile = File(p.join(receiptsDir.path, safeName));
        await outFile.writeAsBytes(item.content as List<int>, flush: true);
      }
    }

    return true;
  }

  /// Bonus 1-Tap CSV Export for spreadsheet users
  Future<void> exportCsvReport() async {
    final tables = await _repo.exportAllTables();
    final vehicles = {
      for (final v in tables['vehicles']!) v['id'] as String: v['name'] as String
    };

    final buf = StringBuffer()
      ..writeln(
        'Type,Vehicle,Date,Odometer_KM,Fuel_Or_Center,Rate,Amount,Expected_Qty,Actual_Qty,Distance_KM,Mileage,Notes',
      );

    for (final f in tables['fuel_logs']!) {
      final dt = DateFormat('yyyy-MM-dd HH:mm')
          .format(DateTime.fromMillisecondsSinceEpoch(f['filled_at'] as int));
      buf.writeln([
        'FUEL',
        _csvEscape(vehicles[f['vehicle_id']] ?? ''),
        dt,
        f['odometer_km'],
        '${f['fuel_type']} (${f['fuel_unit']})',
        f['price_per_unit'],
        f['amount_paid'],
        f['expected_quantity'],
        f['actual_quantity'],
        f['computed_distance'] ?? '',
        f['computed_mileage'] ?? '',
        _csvEscape((f['notes'] as String?) ?? ''),
      ].join(','));
    }

    for (final s in tables['service_records']!) {
      final dt = DateFormat('yyyy-MM-dd')
          .format(DateTime.fromMillisecondsSinceEpoch(s['serviced_at'] as int));
      buf.writeln([
        'SERVICE',
        _csvEscape(vehicles[s['vehicle_id']] ?? ''),
        dt,
        s['odometer_km'],
        _csvEscape((s['service_center'] as String?) ?? ''),
        '',
        s['total_cost'],
        '',
        '',
        '',
        '',
        _csvEscape((s['notes'] as String?) ?? ''),
      ].join(','));
    }

    final tempDir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
    final csvFile = File(p.join(tempDir.path, 'MileageVault_Export_$stamp.csv'));
    await csvFile.writeAsString(buf.toString(), flush: true);

    await Share.shareXFiles(
      [XFile(csvFile.path, mimeType: 'text/csv')],
      subject: 'MileageVault CSV Report ($stamp)',
    );
  }

  String _csvEscape(String value) {
    final clean = value.replaceAll('"', '""');
    return '"$clean"';
  }
}
