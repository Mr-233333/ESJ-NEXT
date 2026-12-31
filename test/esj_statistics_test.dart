import 'dart:io';
import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/dao/database.dart';
import 'package:anx_reader/page/home_page/statistics_page.dart';
import 'package:anx_reader/ui/pages/start.dart';
import 'package:anx_reader/utils/get_path/get_base_path.dart';
import 'package:anx_reader/widgets/statistic/statistics_dashboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter/material.dart';
import 'esj_navigation_test.dart' as tests;

class TempPaths extends PathProviderPlatform {
  TempPaths(this.path);
  final String path;
  @override
  Future<String> getApplicationDocumentsPath() async => path;
  @override
  Future<String> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final previousFactory = databaseFactoryOrNull;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'reduceVibrationFeedback': true});
    await Prefs().initPrefs();
    dir = await Directory.systemTemp.createTemp('esj-stat-');
    PathProviderPlatform.instance = TempPaths(dir.path);
    await initBasePath(refresh: true);
    sqfliteFfiInit();
    databaseFactoryOrNull = databaseFactoryFfi;
    await DBHelper().initDB();
  });
  tearDownAll(() async {
    await DBHelper.close();
    databaseFactoryOrNull = previousFactory;
    await dir.delete(recursive: true);
  });
  testWidgets('statistics route shows empty dashboard and returns', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.pumpWidget(tests.host());
    await t.pumpAndSettle();
    await t.tap(find.text('统计'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
    }
    expect(find.byType(StatisticPage), findsOneWidget);
    expect(find.byType(StatisticsDashboard), findsOneWidget);
    expect(find.textContaining('NaN'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(StartContent), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
