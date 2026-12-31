import 'dart:io';

import 'package:anx_reader/utils/get_path/backup_restore.dart';
import 'package:anx_reader/utils/platform_utils.dart';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

String documentPath = '';

/// 本次运行解析出的数据根目录。
String? _cachedDocumentsPath;

/// 清除缓存，让下一次解析检查已激活的备份。
void invalidateDocumentsPathCache() {
  _cachedDocumentsPath = null;
}

/// 获取数据根目录。
///
/// [refresh] 为 true 时忽略缓存重新解析。
Future<String> getAnxDocumentsPath({bool refresh = false}) async {
  if (!refresh && _cachedDocumentsPath != null) {
    return _cachedDocumentsPath!;
  }
  final resolved =
      await activeBackupLibraryPath(await getAnxStorageContainerPath());
  _cachedDocumentsPath = resolved;
  return resolved;
}

Future<String> getAnxStorageContainerPath() async {
  final directory = AnxPlatform.isAndroid
      ? await getApplicationDocumentsDirectory()
      : await getApplicationSupportDirectory();
  return directory.path;
}

Future<Directory> getAnxDocumentDir({bool refresh = false}) async {
  return Directory(await getAnxDocumentsPath(refresh: refresh));
}

/// 初始化数据根目录并建好各子目录。
///
/// 必须 await：documentPath 是全局值，AnxLog.init / DBHelper.initDB 都依赖
/// 它已经就绪，之前不 await 会让它们读到空字符串。
Future<void> initBasePath({bool refresh = false}) async {
  final appDocDir = await getAnxDocumentDir(refresh: refresh);
  documentPath = appDocDir.path;
  debugPrint('documentPath: $documentPath');
  for (final dir in [
    getFileDir(),
    getCoverDir(),
    getFontDir(),
    getBgimgDir()
  ]) {
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
  }
}

String getBasePath(String path) {
  // the path that in database using "/"
  path.replaceAll("/", Platform.pathSeparator);
  return '$documentPath${Platform.pathSeparator}$path';
}

Directory getFontDir({String? path}) {
  path ??= documentPath;
  return Directory('$path${Platform.pathSeparator}font');
}

Directory getCoverDir({String? path}) {
  path ??= documentPath;
  return Directory('$path${Platform.pathSeparator}cover');
}

Directory getFileDir({String? path}) {
  path ??= documentPath;
  return Directory('$path${Platform.pathSeparator}file');
}

Directory getBgimgDir({String? path}) {
  path ??= documentPath;
  return Directory('$path${Platform.pathSeparator}bgimg');
}
