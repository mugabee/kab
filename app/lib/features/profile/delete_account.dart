import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';

/// Deletes the signed-in person's account: their files first (photo, ID, licence, car
/// papers; SQL may not delete stored files), then everything else in the database
/// (delete_my_account(): personal data erased, sign-in removed; trips and amounts
/// kept without the name). Then signs out.
class AccountDeletion {
  AccountDeletion(this._client);

  final SupabaseClient _client;

  static const _buckets = ['avatars', 'driver-documents'];

  Future<void> deleteMyAccount() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    for (final bucket in _buckets) {
      final paths = await _filesIn(bucket, uid);
      if (paths.isNotEmpty) await _client.storage.from(bucket).remove(paths);
    }
    await _client.rpc('delete_my_account');
    // The account's sessions are already gone on the server, which therefore answers
    // the sign-out with an error; the phone forgets the sign-in all the same.
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } on AuthException {
      // Expected: nothing left to sign out of on the server.
    }
  }

  /// Every file under [folder] (one level of sub-folders is enough for KAB's layout).
  Future<List<String>> _filesIn(String bucket, String folder, {int depth = 0}) async {
    final items = await _client.storage.from(bucket).list(path: folder);
    final paths = <String>[];
    for (final item in items) {
      final path = '$folder/${item.name}';
      if (item.id == null) {
        if (depth < 2) paths.addAll(await _filesIn(bucket, path, depth: depth + 1));
      } else {
        paths.add(path);
      }
    }
    return paths;
  }
}

final accountDeletionProvider = Provider<AccountDeletion>(
  (ref) => AccountDeletion(Supabase.instance.client),
);

/// "Delete my account", at the bottom of Profile: says what is erased and what is
/// kept, and asks once more.
class DeleteAccountButton extends ConsumerStatefulWidget {
  const DeleteAccountButton({super.key});

  @override
  ConsumerState<DeleteAccountButton> createState() => _DeleteAccountButtonState();
}

class _DeleteAccountButtonState extends ConsumerState<DeleteAccountButton> {
  bool _busy = false;

  Future<void> _confirmAndDelete() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccountTitle),
        content: SingleChildScrollView(child: Text(l10n.deleteAccountBody)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
          TextButton(
            key: const Key('delete-account-confirm'),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.deleteAccountConfirm),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountDeletionProvider).deleteMyAccount();
      // Signed out: the app goes back to sign-in by itself.
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleted)));
    } on PostgrestException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.code == 'KB003' ? l10n.deleteAccountDuringTrip : l10n.errorGeneric)),
      );
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        key: const Key('delete-account-button'),
        onPressed: _busy ? null : _confirmAndDelete,
        icon: const Icon(Icons.delete_outline),
        label: Text(l10n.deleteAccountButton),
        style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
      ),
    );
  }
}
