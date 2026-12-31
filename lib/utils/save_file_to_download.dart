import 'package:flutter/foundation.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

Future<String?> saveFileToDownload({
  Uint8List? bytes,
  String? sourceFilePath,
  required String fileName,
  String? mimeType,
}) {
  final params = SaveFileDialogParams(
    sourceFilePath: sourceFilePath,
    data: bytes,
    mimeTypesFilter: [mimeType ?? 'application/zip'],
    fileName: fileName,
  );
  return FlutterFileDialog.saveFile(params: params);
}
