import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'art.dart';

final _computer = RegExp(
  r'laptop|book|thinkpad|inspiron|latitude|vostro|pavilion|ideapad|yoga|'
  r'\bdell\b|\bhp\b|\blenovo\b',
  caseSensitive: false,
);
final _display = RegExp(
  r'\btv\b|television|monitor|display|\bled\b|\blcd\b|\bpc\b|desktop|'
  r'computer|\bimac\b',
  caseSensitive: false,
);

/// Picks the closest drawing from a device or model name.
DeviceArt _artFor(String name) {
  if (_computer.hasMatch(name)) return DeviceArt.laptop;
  if (_display.hasMatch(name)) return DeviceArt.display;
  return DeviceArt.phone;
}

/// Rounded tile with a drawing of the kind of device named.
class DeviceImage extends StatelessWidget {
  const DeviceImage(
    this.name, {
    super.key,
    this.width = 56,
    this.height = 56,
    this.radius = 16,
  });

  final String name;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.soft, Color(0xFFF3CBD4)],
          ),
        ),
        child: DeviceGraphic(_artFor(name)),
      ),
    );
  }
}
