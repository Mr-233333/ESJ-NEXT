// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'strings.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class StringsZh extends Strings {
  StringsZh([String locale = 'zh']) : super(locale);

  @override
  String get decrease => 'Decrease';

  @override
  String get increase => 'Increase';

  @override
  String get expandMessages => 'Expand notifications';

  @override
  String get foldMessages => 'Collapse notifications';

  @override
  String get dismissMessage => 'Dismiss notification';

  @override
  String get undo => 'Undo';
}

/// The translations for Chinese, as used in China (`zh_CN`).
class StringsZhCn extends StringsZh {
  StringsZhCn() : super('zh_CN');

  @override
  String get decrease => '减小';

  @override
  String get increase => '增大';

  @override
  String get expandMessages => '展开消息';

  @override
  String get foldMessages => '收起消息';

  @override
  String get dismissMessage => '关闭消息';

  @override
  String get undo => '撤销';
}
