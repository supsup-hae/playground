import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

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

/// Replaces [BootScreen] when starting failed, so the error can be read
/// and copied instead of the dial standing still.
class BootFailedScreen extends StatelessWidget {
  const BootFailedScreen({super.key, required this.error});

  final Object error;

  static const copyKey = ValueKey('boot-failed-copy');

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recipe Slot Manager',
      theme: buildAppTheme(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Builder(
                builder: (context) {
                  final text = Theme.of(context).textTheme;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('앱을 시작하지 못했습니다', style: text.titleMedium),
                      const SizedBox(height: AppSpacing.md),
                      SelectableText(
                        '$error',
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      OutlinedButton(
                        key: copyKey,
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: '$error'),
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(content: Text('오류를 복사했습니다')),
                          );
                        },
                        child: const Text('오류 복사'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
