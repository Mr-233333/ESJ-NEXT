import 'package:anx_reader/widgets/settings/settings_section.dart';
import 'package:flutter/material.dart';

Widget settingsSections({
  required List<AbstractSettingsSection> sections,
}) {
  return ListView.builder(
    itemCount: sections.length,
    itemBuilder: (context, index) => sections[index],
  );
}
