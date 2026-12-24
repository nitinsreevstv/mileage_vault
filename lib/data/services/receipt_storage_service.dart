import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Stores service bills, insurance policies (PDF or JPG/PNG), and challan receipts
/// inside app-private storage. Images are compressed to WebP; PDFs are stored verbatim.
class ReceiptStorageService {
  static const _uuid = Uuid();

  Future<Directory> getReceiptsDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'receipts'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static bool isPdf(String? relativePath) {
    if (relativePath == null) return false;
    return relativePath.toLowerCase().endsWith('.pdf');
  }

  /// Handles both PDF documents and image files (.jpg/.jpeg/.png/.webp).
  Future<String> saveAttachment(String sourceFilePath) async {
    final ext = p.extension(sourceFilePath).toLowerCase();
    if (ext == '.pdf') {
      final dir = await getReceiptsDirectory();
      final fileName = '${_uuid.v4()}.pdf';
      await File(sourceFilePath).copy(p.join(dir.path, fileName));
      return 'receipts/$fileName';
    }
    return saveCompressedReceipt(sourceFilePath);
  }

  /// Compresses image receipts to WebP and returns relative sandbox path (`receipts/<uuid>.webp`).
  Future<String> saveCompressedReceipt(String sourceFilePath) async {
    final dir = await getReceiptsDirectory();
    final fileName = '${_uuid.v4()}.webp';
    final targetPath = p.join(dir.path, fileName);

    final compressed = await FlutterImageCompress.compressAndGetFile(
      sourceFilePath,
      targetPath,
      quality: 72,
      minWidth: 1280,
      minHeight: 1280,
      format: CompressFormat.webp,
    );

    if (compressed != null) {
      return 'receipts/$fileName';
    }

    final fallbackName = '${_uuid.v4()}${p.extension(sourceFilePath)}';
    await File(sourceFilePath).copy(p.join(dir.path, fallbackName));
    return 'receipts/$fallbackName';
  }

  Future<File?> resolveReceiptFile(String? relativePath) async {
    if (relativePath == null || relativePath.isEmpty) return null;
    final appDir = await getApplicationDocumentsDirectory();
    final file = File(p.join(appDir.path, relativePath));
    return await file.exists() ? file : null;
  }

  Future<void> deleteReceipt(String? relativePath) async {
    final file = await resolveReceiptFile(relativePath);
    if (file != null && await file.exists()) {
      await file.delete();
    }
  }
}
