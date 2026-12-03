import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/sign_in_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:recipe_slot_manager/design/motion.dart';

/// Sync on the top bar as one icon control: a struck-out cloud before
/// sign-in (press to sign in), turning arrows while syncing, a checked cloud
/// once synced (the time is in its label). Signed in, a press opens a small
/// menu: sync now, whether photo and set-record locations go up, and the
/// account with a sign-out. Disabled without a Supabase setup.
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
              // A sign-in shrinks into this control (motion W3).
              final box = context.findRenderObject() as RenderBox?;
              final at = box == null
                  ? null
                  : box.localToGlobal(Offset.zero) & box.size;
              if (await showSignIn(
                context,
                auth,
                flyTo: at,
                google: googleSignInFor(auth),
              )) {
                await sync.sync();
              }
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
            onPressed: sync.syncing ? null : () => _menu(context, sync, auth),
          ),
        );
      },
    );
  }

  static const shareLocationKey = ValueKey('sync-share-location');
  static const signOutKey = ValueKey('sync-sign-out');
  static const confirmSignOutKey = ValueKey('sync-confirm-sign-out');

  Future<void> _menu(
    BuildContext context,
    SyncService sync,
    GoTrueClient auth,
  ) async {
    final email = auth.currentUser?.email;
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final at = RelativeRect.fromRect(
      box.localToGlobal(Offset(0, box.size.height), ancestor: overlay) &
          box.size,
      Offset.zero & overlay.size,
    );
    final choice = await showMenu<String>(
      context: context,
      position: at,
      popUpAnimationStyle: coverAnimation(context),
      items: [
        const PopupMenuItem(value: 'sync', child: Text('지금 동기화')),
        CheckedPopupMenuItem(
          key: shareLocationKey,
          value: 'location',
          checked: sync.shareLocation,
          child: const Text('사진·세트 기록의 위치도 올리기 (약 100m)'),
        ),
        const PopupMenuDivider(),
        if (email != null && email.isNotEmpty)
          PopupMenuItem(
            enabled: false,
            child: Text(
              email,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
        const PopupMenuItem(
          key: signOutKey,
          value: 'signOut',
          child: Text('로그아웃'),
        ),
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'sync':
        await sync.sync();
      case 'location':
        await sync.setShareLocation(!sync.shareLocation);
      case 'signOut':
        if (await confirmSignOut(context)) await signOutOf(auth);
    }
  }
}

/// Asks before signing out. True to sign out.
Future<bool> confirmSignOut(BuildContext context) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('로그아웃'),
        content: const Text('이 기기의 레시피와 사진 색인은 그대로 남습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            key: SyncBar.confirmSignOutKey,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('로그아웃'),
          ),
        ],
      ),
    ) ==
    true;

/// Signs out on this device. The session here goes even when the server
/// cannot be reached (only the server's own record of it stays, and runs
/// out by itself). On the phone, Google forgets the account picked, so the
/// next Google sign-in asks which account again.
Future<void> signOutOf(GoTrueClient auth) async {
  try {
    await auth.signOut();
  } on Exception {
    // The session here is already gone; the server call failed.
  }
  await googleSignOut();
}
