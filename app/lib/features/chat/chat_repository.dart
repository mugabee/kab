import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One message in a ride's group chat (see ride_chat() in the database). Senders are shown
/// by first name only.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.firstName,
    required this.isDriver,
    required this.mine,
    required this.body,
    required this.sentAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> r) => ChatMessage(
    id: r['message_id'] as String,
    senderId: r['sender_id'] as String,
    firstName: r['first_name'] as String? ?? '',
    isDriver: r['is_driver'] as bool,
    mine: r['mine'] as bool,
    body: r['body'] as String,
    sentAt: DateTime.parse(r['created_at'] as String).toUtc(),
  );

  final String id;
  final String senderId;
  final String firstName;
  final bool isDriver;
  final bool mine;
  final String body;
  final DateTime sentAt; // UTC
}

/// Someone in a ride: the driver or a rider with a seat (see ride_members()).
class RideMember {
  const RideMember({
    required this.userId,
    required this.firstName,
    this.photoPath,
    required this.isDriver,
  });

  factory RideMember.fromJson(Map<String, dynamic> r) => RideMember(
    userId: r['user_id'] as String,
    firstName: r['first_name'] as String? ?? '',
    photoPath: r['photo_path'] as String?,
    isDriver: r['is_driver'] as bool,
  );

  final String userId;
  final String firstName;
  final String? photoPath;
  final bool isDriver;
}

/// The group chat of a ride. Only the people in the car can read or write it; the database
/// checks this for every message, and Realtime only sends new messages to them.
class ChatRepository {
  ChatRepository(this._client);

  final SupabaseClient _client;

  Future<List<ChatMessage>> messages(String rideId) async {
    final rows =
        await _client.rpc('ride_chat', params: {'ride': rideId}) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        ChatMessage.fromJson(r),
    ];
  }

  /// Messages from others not read yet, per ride the person is on.
  Future<Map<String, int>> unread() async {
    final rows = await _client.rpc('my_unread_chats') as List;
    return {
      for (final r in rows.cast<Map<String, dynamic>>()) r['ride_id'] as String: r['unread'] as int,
    };
  }

  /// Opening a ride's chat marks its messages read.
  Future<void> markRead(String rideId) => _client.rpc('mark_chat_read', params: {'ride': rideId});

  Future<void> send(String rideId, String body) =>
      _client.rpc('send_ride_message', params: {'ride': rideId, 'body': body});

  Future<List<RideMember>> members(String rideId) async {
    final rows =
        await _client.rpc('ride_members', params: {'ride': rideId}) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>()) RideMember.fromJson(r),
    ];
  }

  /// Fires whenever someone writes in this ride's chat, while listened to.
  Stream<void> changes(String rideId) {
    late final RealtimeChannel channel;
    final controller = StreamController<void>(
      onCancel: () => _client.removeChannel(channel),
    );
    channel = _client
        .channel('ride-chat-$rideId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'ride_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'ride_id',
            value: rideId,
          ),
          callback: (_) => controller.add(null),
        )
        .subscribe();
    return controller.stream;
  }
}

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(Supabase.instance.client),
);

/// A ride's messages, oldest first. Loads again whenever a new message arrives.
final rideChatProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, rideId) async* {
      final chat = ref.watch(chatRepositoryProvider);
      yield await chat.messages(rideId);
      await for (final _ in chat.changes(rideId)) {
        yield await chat.messages(rideId);
      }
    });

final unreadChatsProvider = FutureProvider.autoDispose<Map<String, int>>(
  (ref) => ref.watch(chatRepositoryProvider).unread(),
);

final rideMembersProvider = FutureProvider.autoDispose
    .family<List<RideMember>, String>(
      (ref, rideId) => ref.watch(chatRepositoryProvider).members(rideId),
    );
