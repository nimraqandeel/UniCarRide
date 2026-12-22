
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/message.dart';

class ChatService {
  final SupabaseClient _client = Supabase.instance.client;

  // Get current logged-in user ID.
  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw const AuthException('Please log in first.');
    }

    return user.id;
  }

  // Public getter for ChatScreen.
  String get currentUserId => _userId;

  // Get an existing conversation or create a new one.
  Future<String> getOrCreateConversation({
    required String rideId,
    required String passengerId,
  }) async {
    final existing = await _client
        .from('conversations')
        .select('id')
        .eq('ride_id', rideId)
        .eq('passenger_id', passengerId)
        .maybeSingle();

    if (existing != null) {
      return existing['id'].toString();
    }

    final created = await _client
        .from('conversations')
        .insert({
          'ride_id': rideId,
          'passenger_id': passengerId,
        })
        .select('id')
        .single();

    return created['id'].toString();
  }

  // Load messages for a conversation.
  Future<List<Message>> getMessages(String conversationId) async {
    final response = await _client
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);

    return (response as List)
        .map(
          (item) => Message.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Send a message.
  Future<void> sendMessage({
    required String conversationId,
    required String message,
  }) async {
    final cleanMessage = message.trim();

    if (cleanMessage.isEmpty) {
      throw Exception('Message cannot be empty.');
    }

    await _client.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': _userId,
      'message': cleanMessage,
      'message_type': 'text',
      'is_read': false,
    });
  }

  // Listen for real-time message changes.
  Stream<List<Message>> streamMessages(String conversationId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .map(
          (rows) => rows
              .map((item) => Message.fromJson(item))
              .toList(),
        );
  }

  // Mark messages from other users as read.
  Future<void> markMessagesAsRead(String conversationId) async {
    await _client
        .from('messages')
        .update({'is_read': true})
        .eq('conversation_id', conversationId)
        .neq('sender_id', _userId)
        .eq('is_read', false);
  }
}
