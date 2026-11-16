import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/sign_in_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sync status on the top bar: "동기화 HH:mm" (tap to sync), "동기화 중",
/// or "로그인 안 함" with a sign-in button. Disabled without a Supabase setup.
class SyncBar extends StatelessWidget {
  const SyncBar({super.key, required this.sync, required this.auth});

  /// Supabase 설정이 없으면 둘 다 null.
  final SyncService? sync;
  final GoTrueClient? auth;

  @override
  Widget build(BuildContext context) {
    final sync = this.sync;
    final auth = this.auth;
    if (sync == null || auth == null) {
      return const Tooltip(
        message: '--dart-define-from-file=supabase.json 으로 실행하면 보관함이 동기화됩니다',
        child: TextButton(onPressed: null, child: Text('동기화 설정 없음')),
      );
    }
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        if (auth.currentSession == null) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              const Text('로그인 안 함', style: _status),
              OutlinedButton(
                onPressed: () async {
                  final signedIn = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => SignInPage(auth: auth)),
                  );
                  if (signedIn ?? false) await sync.sync();
                },
                child: const Text('로그인'),
              ),
            ],
          );
        }
        // Tap the status to sync now.
        return ListenableBuilder(
          listenable: sync,
          builder: (context, _) => TextButton.icon(
            onPressed: sync.syncing ? null : sync.sync,
            icon: const MotionIcon(AppIcons.arrowsClockwise, size: 16),
            label: Text(
              switch ((sync.syncing, sync.lastSyncAt)) {
                (true, _) => '동기화 중',
                (_, final at?) => '동기화 ${formatTime(at.toLocal())}',
                _ => '동기화',
              },
              style: _status.copyWith(
                color: sync.syncing ? AppColors.text : AppColors.textMuted,
              ),
            ),
          ),
        );
      },
    );
  }
}

const _status = TextStyle(
  fontFamily: AppType.dialFamily,
  fontSize: 14,
  fontWeight: FontWeight.w600,
  color: AppColors.textMuted,
);
