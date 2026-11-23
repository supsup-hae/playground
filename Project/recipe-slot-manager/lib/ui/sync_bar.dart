import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/sign_in_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:recipe_slot_manager/design/motion.dart';

/// Sync on the top bar as one icon control: a struck-out cloud before
/// sign-in (press to sign in), turning arrows while syncing, a checked cloud
/// once synced (press to sync now; the time is in its label). Disabled
/// without a Supabase setup.
class SyncBar extends StatelessWidget {
  const SyncBar({super.key, required this.sync, required this.auth});

  static const controlKey = ValueKey('sync-control');

  /// Both null without a Supabase setup.
  final SyncService? sync;
  final GoTrueClient? auth;

  @override
  Widget build(BuildContext context) {
    final sync = this.sync;
    final auth = this.auth;
    if (sync == null || auth == null) {
      return const StateIcon(
        key: controlKey,
        icon: AppIcons.cloudSlash,
        color: AppColors.faint,
        label: '동기화 설정 없음',
      );
    }
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        if (auth.currentSession == null) {
          return StateIcon(
            key: controlKey,
            icon: AppIcons.cloudSlash,
            color: AppColors.textMuted,
            label: '로그인',
            onPressed: () async {
              final signedIn = await Navigator.of(context).push<bool>(
                AppPageRoute(builder: (_) => SignInPage(auth: auth)),
              );
              if (signedIn ?? false) await sync.sync();
            },
          );
        }
        return ListenableBuilder(
          listenable: sync,
          builder: (context, _) => StateIcon(
            key: controlKey,
            icon: switch ((sync.syncing, sync.lastSyncAt)) {
              (true, _) => AppIcons.arrowsClockwise,
              (_, _?) => AppIcons.cloudCheck,
              _ => AppIcons.cloud,
            },
            busy: sync.syncing,
            label: switch ((sync.syncing, sync.lastSyncAt)) {
              (true, _) => '동기화 중',
              (_, final at?) => '동기화 ${formatTime(at.toLocal())} · 지금 동기화',
              _ => '지금 동기화',
            },
            onPressed: sync.syncing ? null : sync.sync,
          ),
        );
      },
    );
  }
}
