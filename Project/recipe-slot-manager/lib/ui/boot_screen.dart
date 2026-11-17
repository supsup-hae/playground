import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';

/// Shown from the first frame while the library, photo index and sync
/// start: the brand dial turning in (Figma 33:2).
class BootScreen extends StatelessWidget {
  const BootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recipe Slot Manager',
      theme: buildAppTheme(),
      home: const Scaffold(body: Center(child: DialSpinLoader.intro())),
    );
  }
}
