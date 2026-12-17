import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_repository.dart';

/// The group chat icon, with the number of messages not read yet.
class ChatIcon extends ConsumerWidget {
  const ChatIcon({super.key, required this.rideId});

  final String rideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadChatsProvider).value?[rideId] ?? 0;
    final scheme = Theme.of(context).colorScheme;
    return Badge(
      key: Key('chat-unread-$rideId'),
      isLabelVisible: unread > 0,
      // Not red: the guide keeps red for SOS and serious errors.
      backgroundColor: scheme.primary,
      textColor: scheme.onPrimary,
      label: Text('$unread'),
      child: const Icon(Icons.chat_bubble_outline),
    );
  }
}
