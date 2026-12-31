import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/onboarding_screen.dart';
import 'package:anx_reader/widgets/common/reader_component_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:introduction_screen/introduction_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('mobile onboarding keeps all steps and can be skipped',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await Prefs().initPrefs();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.runAsync(() => L10n.delegate.load(const Locale('zh', 'CN')));
    var completed = false;
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: Prefs(),
      child: MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: L10n.supportedLocales,
        localizationsDelegates: L10n.localizationsDelegates,
        builder: (context, child) => ReaderComponentTheme(child: child!),
        home: Scaffold(
          body: OnboardingScreen(onComplete: () => completed = true),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final intro = find.byType(IntroductionScreen);
    final config = tester.widget<IntroductionScreen>(intro);
    expect(config.pages!.length, 5);
    expect(config.globalHeader, isNotNull);
    expect(config.isProgressTap, isTrue);
    expect(config.scrollPhysics, isA<BouncingScrollPhysics>());
    expect(completed, isFalse);
    await tester.tap(find.text(L10n.of(tester.element(intro)).onboardingSkip));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(tester.takeException(), isNull);
  });
}
