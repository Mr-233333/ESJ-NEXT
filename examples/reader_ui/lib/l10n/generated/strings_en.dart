// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'strings.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class StringsEn extends Strings {
  StringsEn([String locale = 'en']) : super(locale);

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
