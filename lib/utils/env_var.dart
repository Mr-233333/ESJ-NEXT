import 'dart:io';

class EnvVar {
  static const bool isAppStore =
      String.fromEnvironment('isAppStore', defaultValue: 'false') == 'true';

  static bool get enableOpenAiConfig =>
      !(isAppStore && Platform.localeName == 'zh_Hans_CN');
}
