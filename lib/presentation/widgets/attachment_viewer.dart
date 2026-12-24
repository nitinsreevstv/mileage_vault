import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/services/receipt_storage_service.dart';

Future<void> openSavedAttachment({
  required BuildContext context,
  required ReceiptStorageService storage,
  required String relativePath,
  required String title,
}) async {
  final file = await storage.resolveReceiptFile(relativePath);
  if (file == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attachment file not found on device.')),
      );
    }
    return;
  }

  if (ReceiptStorageService.isPdf(relativePath)) {
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: title,
    );
    return;
  }

  if (context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (_) => _FullScreenImageDialog(file: file, title: title),
    );
  }
}

class _FullScreenImageDialog extends StatelessWidget {
  final File file;
  final String title;
  const _FullScreenImageDialog({required this.file, required this.title});

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            IconButton(
              icon: const Icon(Icons.share_rounded),
              tooltip: 'Share',
              onPressed: () async {
                await Share.shareXFiles([XFile(file.path)], subject: title);
              },
            ),
          ],
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.0,
            child: Image.file(file),
          ),
        ),
      ),
    );
  }
}
