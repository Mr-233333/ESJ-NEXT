import 'dart:io';
import 'package:anx_reader/utils/platform_utils.dart';

import 'package:sqflite/sqflite.dart';

import 'get_base_path.dart';

Future<String> getAnxDataBasesPath() async {
  final documentsPath = await getAnxDocumentsPath();
  if (AnxPlatform.isAndroid &&
      documentsPath == await getAnxStorageContainerPath()) {
    return getDatabasesPath();
  }
  return '$documentsPath${Platform.pathSeparator}databases';
}

Future<Directory> getAnxDataBasesDir() async {
  return Directory(await getAnxDataBasesPath());
}
