
import 'package:flutter/material.dart';

import '../../models/message.dart';
import '../../services/chat_service.dart';
import '../../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  final String rideId;
  final String passengerId;
  final String otherUserName;

  const ChatScreen({
    super.key,
    required this.rideId,
    required this.passengerId,
    required this.otherUserName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController =
      TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? _conversationId;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  Future<void> _initializeChat() async {
    try {
      final conversationId =
          await _chatService.getOrCreateConversation(
        rideId: widget.rideId,
        passengerId: widget.passengerId,
      );

      if (!mounted) return;

      setState(() {
        _conversationId = conversationId;
        _isLoading = false;
      });

      await _chatService.markMessagesAsRead(conversationId);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    final conversationId = _conversationId;

    if (message.isEmpty || conversationId == null) return;

    _messageController.clear();

    try {
      await _chatService.sendMessage(
        conversationId: conversationId,
        message: message,
      );

      if (!mounted) return;
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;

      _messageController.text = message;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send message: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _chatServiceCurrentUserId() {
    return _chatService.currentUserId;
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:$minute $period';
  }

  Widget _buildAvatar({double radius = 25}) {
    final name = widget.otherUserName.trim();

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.cyan.withValues(alpha: 0.15),
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          color: AppTheme.cyan,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: AppTheme.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: AppTheme.textPrimary),
        titleSpacing: 24,
        toolbarHeight: 76,
        title: Row(
          children: [
            _buildAvatar(),
            const SizedBox(width: 15),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.otherUserName,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.school_outlined,
                      size: 14,
                      color: AppTheme.cyan,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'UniCarRide • Ride conversation',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 850;

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: desktop ? 1250 : double.infinity,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: desktop ? 30 : 0,
                  vertical: desktop ? 24 : 0,
                ),
                child: _buildBody(desktop: desktop),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody({required bool desktop}) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppTheme.cyan),
            const SizedBox(height: 16),
            Text(
              'Opening your conversation...',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 55,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 18),
              Text(
                'Unable to open chat',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _error = null;
                  });
                  _initializeChat();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.cyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 25,
                    vertical: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final conversationId = _conversationId!;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(desktop ? 20 : 0),
        border: desktop
            ? Border.all(color: AppTheme.border)
            : null,
      ),
      child: Column(
        children: [
          _buildChatNotice(desktop: desktop),
          Expanded(
            child: StreamBuilder<List<Message>>(
              stream: _chatService.streamMessages(conversationId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(25),
                      child: Text(
                        'Chat error: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  );
                }

                if (!snapshot.hasData) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.cyan,
                    ),
                  );
                }

                final messages = snapshot.data!;

                if (messages.isEmpty) {
                  return _buildEmptyChat();
                }

                _scrollToBottom();

                return ListView.builder(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.symmetric(
                    horizontal: desktop ? 35 : 16,
                    vertical: 25,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    return _buildMessageBubble(
                      messages[index],
                      desktop: desktop,
                    );
                  },
                );
              },
            ),
          ),
          _buildMessageInput(desktop: desktop),
        ],
      ),
    );
  }

  Widget _buildChatNotice({required bool desktop}) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(
        desktop ? 25 : 12,
        desktop ? 20 : 10,
        desktop ? 25 : 12,
        5,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 17,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: AppTheme.cyan.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.cyan.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.shield_outlined,
            size: 19,
            color: AppTheme.cyan,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Keep your ride communication respectful and safe.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: desktop ? 13 : 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChat() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: AppTheme.cyan.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.forum_rounded,
                size: 52,
                color: AppTheme.cyan,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Start the conversation',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 21,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Say hello to ${widget.otherUserName} and discuss your ride details.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
    Message message, {
    required bool desktop,
  }) {
    final isMe =
        message.senderId == _chatServiceCurrentUserId();

    return Align(
      alignment:
          isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: desktop ? 560 : MediaQuery.of(context).size.width * 0.78,
          minWidth: 90,
        ),
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: EdgeInsets.fromLTRB(
          desktop ? 19 : 14,
          desktop ? 15 : 11,
          desktop ? 19 : 14,
          10,
        ),
        decoration: BoxDecoration(
          color: isMe ? AppTheme.cyan : AppTheme.background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMe ? 18 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 18),
          ),
          border: isMe
              ? null
              : Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.message,
              softWrap: true,
              style: TextStyle(
                color: isMe ? Colors.black : AppTheme.textPrimary,
                fontSize: desktop ? 15 : 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTime(message.createdAt),
                  style: TextStyle(
                    color: isMe
                        ? Colors.black.withValues(alpha: 0.60)
                        : AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 5),
                  Icon(
                    message.isRead
                        ? Icons.done_all_rounded
                        : Icons.done_rounded,
                    size: 14,
                    color: Colors.black.withValues(alpha: 0.65),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput({required bool desktop}) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          desktop ? 30 : 14,
          17,
          desktop ? 30 : 14,
          17,
        ),
        decoration: BoxDecoration(
          color: AppTheme.card,
          border: Border(
            top: BorderSide(color: AppTheme.border),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                textInputAction: TextInputAction.send,
                keyboardType: TextInputType.multiline,
                minLines: 1,
                maxLines: 5,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: 'Write your message...',
                  hintStyle: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: AppTheme.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 21,
                    vertical: 17,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppTheme.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppTheme.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: AppTheme.cyan,
                      width: 1.4,
                    ),
                  ),
                ),
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 13),
            SizedBox(
              height: 54,
              width: 58,
              child: ElevatedButton(
                onPressed: _sendMessage,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.cyan,
                  foregroundColor: Colors.black,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Icon(
                  Icons.send_rounded,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
