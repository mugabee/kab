import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../admin/admin_screens.dart';
import '../admin/commission_screen.dart';
import '../admin/settings_screen.dart';
import '../driver/driver_card.dart';
import '../trips/rider_card.dart';
import '../notifications/notifications_screen.dart';
import '../profile/avatar.dart';
import '../profile/my_profile.dart';
import '../safety/reports_screen.dart';
import '../../theme/kab_theme.dart';
import 'server_status.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: profile?.firstName != null ? Text(context.l10n.helloName(profile!.firstName!)) : null,
        actions: [
          if (profile != null) ...[
            IconButton(
              key: const Key('wallet-button'),
              tooltip: context.l10n.walletTitle,
              onPressed: () => context.push('/wallet'),
              icon: const Icon(Icons.account_balance_wallet_outlined),
            ),
            const NotificationBell(),
          ],
          IconButton(
            key: const Key('profile-button'),
            tooltip: context.l10n.profileTitle,
            onPressed: () => context.push('/profile'),
            icon: Avatar(photoPath: profile?.photoPath, name: profile?.firstName, radius: 18),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            const KabLogo(),
            const SizedBox(height: 32),
            if (profile?.isAdmin ?? false) ...[
              const AdminCard(),
              const SizedBox(height: 16),
              const ReportsCard(),
              const SizedBox(height: 16),
              const CommissionCard(),
              const SizedBox(height: 16),
              const SettingsCard(),
              const SizedBox(height: 16),
            ],
            const RiderCard(),
            const SizedBox(height: 16),
            const DriverCard(),
            // Developer check only: never shown in the real (release) app.
            if (kDebugMode) ...[
              const SizedBox(height: 24),
              const Center(child: _ServerStatusLine()),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows whether the app can reach the Supabase server. Tap to check again.
class _ServerStatusLine extends ConsumerWidget {
  const _ServerStatusLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(serverReachableProvider);
    final text = switch (status) {
      AsyncData(value: true) => 'Server: connected ✓',
      AsyncData(value: false) => 'Server: not reachable ✗',
      _ => 'Server: checking…',
    };
    return TextButton(
      onPressed: () => ref.invalidate(serverReachableProvider),
      child: Text(text),
    );
  }
}
