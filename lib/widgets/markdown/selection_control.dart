import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:anx_reader/utils/platform_utils.dart';

TextSelectionControls selectionControls() {
  return AnxPlatform.isIOS
      ? CupertinoTextSelectionControls()
      : MaterialTextSelectionControls();
}
