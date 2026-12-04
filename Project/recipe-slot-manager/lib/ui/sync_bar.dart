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
/// menu: sync now, and whether photo and set-record locations go up. Beside
/// it an account icon opens a menu (O2): the account and how it signs in,
/// linking (add Google, give a Google account a password, unlink Google
/// while the email still signs in), sign-out, which asks first, and account
/// deletion (decisions D1), which asks first and empties the server.
/// Disabled without a Supabase setup.
class SyncBar extends StatelessWidget {
  const SyncBar({
    super.key,
    required this.sync,
    required this.auth,
    this.googleFor = googleSignInFor,
    this.deleteAccount,
  });

  /// Deletes the signed-in account on the server, and with it every row it
  /// owns (`supabase/account-delete.sql`). No menu item without it.
  final Future<void> Function()? deleteAccount;

  /// Google sign-in for this platform, if any.
  final GoogleSignInFlow? Function(GoTrueClient auth) googleFor;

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
                google: googleFor(auth),
              )) {
                await sync.sync();
              }
            },
          );
        }
        final user = auth.currentUser;
        final email = user?.email;
        final syncIcon = ListenableBuilder(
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
            onPressed: sync.syncing ? null : () => _menu(context, sync),
          ),
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            syncIcon,
            Builder(
              builder: (context) => StateIcon(
                key: accountKey,
                icon: AppIcons.userCircle,
                color: AppColors.textMuted,
                label: email == null || email.isEmpty ? '계정' : '계정 · $email',
                onPressed: () => _account(context, auth, email),
              ),
            ),
          ],
        );
      },
    );
  }

  static const shareLocationKey = ValueKey('sync-share-location');
  static const accountKey = ValueKey('sync-account');
  static const signOutKey = ValueKey('sync-sign-out');
  static const linkGoogleKey = ValueKey('sync-link-google');
  static const setPasswordKey = ValueKey('sync-set-password');
  static const unlinkGoogleKey = ValueKey('sync-unlink-google');
  static const confirmUnlinkKey = ValueKey('sync-confirm-unlink');
  static const confirmSignOutKey = ValueKey('sync-confirm-sign-out');
  static const deleteAccountKey = ValueKey('sync-delete-account');
  static const confirmDeleteAccountKey = ValueKey(
    'sync-confirm-delete-account',
  );

  /// Where a menu opens: just under the control in [context].
  static RelativeRect _under(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    return RelativeRect.fromRect(
      box.localToGlobal(Offset(0, box.size.height), ancestor: overlay) &
          box.size,
      Offset.zero & overlay.size,
    );
  }

  /// The account menu: who is signed in and how, linking, and sign-out
  /// (asked first).
  Future<void> _account(
    BuildContext context,
    GoTrueClient auth,
    String? email,
  ) async {
    final methods = signInMethodsOf(auth.currentUser);
    final google = googleFor(auth);
    PopupMenuItem<String> item(
      Key key,
      String value,
      IconData icon,
      String text,
    ) => PopupMenuItem(
      key: key,
      value: value,
      child: Row(
        spacing: AppSpacing.sm,
        children: [Icon(icon, size: 18), Text(text)],
      ),
    );
    final choice = await showMenu<String>(
      context: context,
      position: _under(context),
      popUpAnimationStyle: coverAnimation(context),
      items: [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Text(
                email == null || email.isEmpty ? '로그인됨' : email,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
              Text(
                switch (methods) {
                  (google: true, email: true) => 'Google · 이메일로 로그인',
                  (google: true, email: false) => 'Google 계정',
                  _ => '이메일 계정',
                },
                style: const TextStyle(fontSize: 12, color: AppColors.textDim),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        if (!methods.google && google != null)
          item(linkGoogleKey, 'link', AppIcons.link, 'Google 계정 연결'),
        if (methods.google && !methods.email)
          item(setPasswordKey, 'password', AppIcons.password, '비밀번호 만들기'),
        if (methods.google && methods.email)
          item(unlinkGoogleKey, 'unlink', AppIcons.linkBreak, 'Google 연결 끊기'),
        item(signOutKey, 'signOut', AppIcons.signOut, '로그아웃'),
        if (deleteAccount != null) ...[
          const PopupMenuDivider(),
          item(deleteAccountKey, 'delete', AppIcons.trash, '계정 삭제'),
        ],
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'link' when google != null:
        await showLinkGoogle(context, auth, google: google);
      case 'password':
        await showSetPassword(context, auth);
      case 'unlink':
        if (await _confirmUnlink(context) && context.mounted) {
          await _unlinkGoogle(context, auth);
        }
      case 'signOut':
        if (await confirmSignOut(context)) await signOutOf(auth);
      case 'delete':
        if (deleteAccount case final delete?
            when await confirmDeleteAccount(context) && context.mounted) {
          await deleteAccountOf(context, auth, delete);
        }
    }
  }

  Future<bool> _confirmUnlink(BuildContext context) async =>
      await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Google 연결 끊기'),
          content: const Text('이메일과 비밀번호로는 그대로 로그인할 수 있습니다.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('취소'),
            ),
            TextButton(
              key: confirmUnlinkKey,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('연결 끊기'),
            ),
          ],
        ),
      ) ==
      true;

  /// Removes the Google identity, then refreshes the session so the menu
  /// shows one way of signing in. A refusal is shown as a short note.
  Future<void> _unlinkGoogle(BuildContext context, GoTrueClient auth) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final identities = await auth.getUserIdentities();
      final google = identities.where((i) => i.provider == 'google');
      if (google.isEmpty) return;
      await auth.unlinkIdentity(google.first);
      await auth.refreshSession();
    } on AuthException catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'single_identity_not_deletable'
                ? '로그인 방법이 하나뿐이어서 Google 연결을 끊을 수 없습니다'
                : 'Google 연결을 끊지 못했습니다',
          ),
        ),
      );
    } on Exception {
      messenger?.showSnackBar(const SnackBar(content: Text('서버에 연결하지 못했습니다')));
    }
  }

  Future<void> _menu(BuildContext context, SyncService sync) async {
    final choice = await showMenu<String>(
      context: context,
      position: _under(context),
      popUpAnimationStyle: coverAnimation(context),
      items: [
        const PopupMenuItem(value: 'sync', child: Text('지금 동기화')),
        CheckedPopupMenuItem(
          key: shareLocationKey,
          value: 'location',
          checked: sync.shareLocation,
          child: const Text('사진·세트 기록의 위치도 올리기 (약 100m)'),
        ),
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'sync':
        await sync.sync();
      case 'location':
        await sync.setShareLocation(!sync.shareLocation);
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

/// Asks before deleting the account. True to delete.
Future<bool> confirmDeleteAccount(BuildContext context) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('계정 삭제'),
        content: const Text(
          '서버의 레시피, 세트, 사진 색인, 세트 기록이 모두 삭제되며 되돌릴 수 없습니다. '
          '이 기기의 자료는 그대로 남습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            key: SyncBar.confirmDeleteAccountKey,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.chip,
              foregroundColor: AppColors.onChip,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('계정 삭제'),
          ),
        ],
      ),
    ) ==
    true;

/// Deletes the account on the server ([delete]), then signs out here. When
/// the server refuses or cannot be reached, nothing changes and a short note
/// says so.
Future<void> deleteAccountOf(
  BuildContext context,
  GoTrueClient auth,
  Future<void> Function() delete,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await delete();
  } on Exception {
    messenger?.showSnackBar(const SnackBar(content: Text('계정을 삭제하지 못했습니다')));
    return;
  }
  await signOutOf(auth);
  messenger?.showSnackBar(const SnackBar(content: Text('계정을 삭제했습니다')));
}
