import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../profile/avatar.dart';
import '../profile/my_profile.dart';
import '../safety/block_dialog.dart';
import '../safety/report_sheet.dart';
import 'chat_repository.dart';

/// A ride's group chat: the driver and the riders with a seat, by first name.
/// New messages arrive live. "People in this ride" lists them, each with "Report".
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.rideId, required this.title});

  final String rideId;
  final String title; // "Kicukiro → Kacyiru"

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Each time the messages load (on opening, and when a new one arrives), they are read.
    ref.listenManual(rideChatProvider(widget.rideId), (_, next) {
      if (next.hasValue) _markRead();
    }, fireImmediately: true);
  }

  Future<void> _markRead() async {
    try {
      await ref.read(chatRepositoryProvider).markRead(widget.rideId);
      if (mounted) ref.invalidate(unreadChatsProvider);
    } catch (_) {
      // Offline: the count stays until next time.
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    final l10n = context.l10n;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(chatRepositoryProvider).send(widget.rideId, body);
      _text.clear();
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        // KB005: a word that is not allowed. The text stays, to be changed. The reason shows
        // under the box, not in a pop-up message, which would cover the box.
        final badWord = e is PostgrestException && e.code == 'KB005';
        setState(() => _error = badWord ? l10n.chatBadWord : l10n.chatNotSent);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showPeople() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _PeopleSheet(rideId: widget.rideId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final chat = ref.watch(rideChatProvider(widget.rideId));
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.groupChat, style: theme.textTheme.titleMedium),
            Text(
              widget.title,
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('chat-people'),
            tooltip: l10n.peopleInRide,
            onPressed: _showPeople,
            icon: const Icon(Icons.people_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: switch (chat) {
                AsyncData(:final value) when value.isEmpty => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.chatEmpty,
                      key: const Key('chat-empty'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                // Newest at the bottom, next to the text box; the list starts there.
                AsyncData(:final value) => ListView.builder(
                  key: const Key('chat-list'),
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: value.length,
                  itemBuilder: (context, i) {
                    final m = value[value.length - 1 - i];
                    final previous = value.length - 2 - i >= 0
                        ? value[value.length - 2 - i]
                        : null;
                    return _Bubble(
                      message: m,
                      showName: !m.mine && previous?.senderId != m.senderId,
                    );
                  },
                ),
                AsyncError() => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.chatNotMember,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat-field'),
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: InputDecoration(
                        hintText: l10n.chatHint,
                        errorText: _error,
                        errorMaxLines: 3,
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    key: const Key('chat-send'),
                    tooltip: l10n.chatSend,
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_outlined),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.showName});

  final ChatMessage message;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final mine = message.mine;
    // Mine: midnight with ivory text (the reverse in the dark theme); others: a raised card.
    // Never gold: gold is kept for prices and the main button.
    final background = mine ? theme.colorScheme.inverseSurface : theme.colorScheme.surfaceContainerLowest;
    final foreground = mine ? theme.colorScheme.onInverseSurface : theme.colorScheme.onSurface;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: showName ? 12 : 4),
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (showName)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 12,
                    bottom: 2,
                  ),
                  child: Text(
                    message.isDriver
                        ? '${message.firstName} · ${l10n.chatDriverTag}'
                        : message.firstName,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        message.body,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: foreground,
                        ),
                      ),
                      Text(
                        formatKigaliTime(message.sentAt),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: foreground.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The people in the ride, with a menu (report, block) next to everyone but you.
class _PeopleSheet extends ConsumerWidget {
  const _PeopleSheet({required this.rideId});

  final String rideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final members = ref.watch(rideMembersProvider(rideId)).value ?? const [];
    final me = ref.watch(myProfileProvider).value?.id;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.peopleInRide, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final p in members)
              ListTile(
                key: Key('member-${p.userId}'),
                contentPadding: EdgeInsets.zero,
                leading: Avatar(
                  photoPath: p.photoPath,
                  name: p.firstName,
                  radius: 20,
                ),
                title: Text(p.firstName),
                subtitle: p.isDriver ? Text(l10n.chatDriverTag) : null,
                trailing: p.userId == me
                    ? null
                    : PopupMenuButton<bool>(
                        key: Key('member-menu-${p.userId}'),
                        tooltip: l10n.reportOrBlock(p.firstName),
                        icon: const Icon(Icons.more_vert_outlined),
                        // true: report, false: block.
                        onSelected: (report) {
                          if (!report) {
                            confirmBlock(context, ref, userId: p.userId, firstName: p.firstName);
                            return;
                          }
                          Navigator.of(context).pop();
                          showReportSheet(
                            context,
                            userId: p.userId,
                            firstName: p.firstName,
                            rideId: rideId,
                          );
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            key: Key('report-${p.userId}'),
                            value: true,
                            child: Text(l10n.reportPerson(p.firstName)),
                          ),
                          PopupMenuItem(
                            key: Key('block-${p.userId}'),
                            value: false,
                            child: Text(l10n.blockPerson(p.firstName)),
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
