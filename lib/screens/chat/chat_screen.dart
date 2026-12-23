import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/services/chat_access_service.dart';
import 'package:buddy/widgets/premium_plan_prompt_sheet.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/widgets/notification_prompt.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:buddy/services/optimized_chat_service.dart';
import 'package:buddy/models/chat_message.dart';
import 'package:buddy/api/firebase_api.dart';
import 'package:buddy/services/firebase_storage_service.dart';
import 'package:buddy/widgets/common/verification_badge.dart';

class ChatScreen extends StatefulWidget {
  final String otherUserId;
  final String otherUserName;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final OptimizedChatService _chatService = OptimizedChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FirebaseApi _firebaseApi = FirebaseApi.instance;
  bool _isLoading = false;
  bool _isUploadingImage = false;
  String? _currentChatRoomId;

  @override
  void initState() {
    super.initState();
    _loadAccess();
    WidgetsBinding.instance.addObserver(this);
    _setupChatRoom();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && _currentChatRoomId != null) {
        _chatService.loadMoreMessages(_currentChatRoomId!);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    // Clear chat room tracking when leaving
    _firebaseApi.setCurrentChatRoom(null);
    _firebaseApi.setChatScreenState(false);
    // Dispose of chat service
    if (_currentChatRoomId != null) {
      _chatService.disposeChatRoom(_currentChatRoomId!);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        // App came to foreground
        _firebaseApi.setChatScreenState(true);
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // App went to background or was closed
        _firebaseApi.setChatScreenState(false);
        break;
      default:
        break;
    }
  }

  void _setupChatRoom() {
    try {
      // Create chat room ID
      final List<String> ids = [
        FirebaseAuth.instance.currentUser!.uid,
        widget.otherUserId,
      ];
      ids.sort();
      _currentChatRoomId = ids.join('_');

      // Set current chat room in notification service
      _firebaseApi.setCurrentChatRoom(_currentChatRoomId);
      _firebaseApi.setChatScreenState(true);

      _chatService.ensureChatListed(widget.otherUserId);

      // Mark messages as read when entering chat
      _markMessagesAsRead();
    } catch (e) {
      debugPrint('Error setting up chat room: $e');
    }
  }

  Future<void> _markMessagesAsRead() async {
    try {
      if (_currentChatRoomId != null) {
        await _chatService.markMessagesAsRead(_currentChatRoomId!);
      }
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    }
  }

  bool _showSafetyNote = true;

  Future<void> _logChatStarted() async {
    String? band;
    try {
      band = await VibeProfileService().bandWith(widget.otherUserId);
    } catch (_) {}
    await AnalyticsService.log('chat_started', {'match_band': band});
  }

  Widget _buildSafetyNote() {
    final t = context.tokens;
    return Container(
      color: t.surface,
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Stay safe: meet in public, bring a parent or friend, and never pay before visiting.',
              style: t.label,
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            icon: Icon(Icons.close, size: 18, color: t.textSecondary),
            onPressed: () => setState(() => _showSafetyNote = false),
          ),
        ],
      ),
    );
  }

  ChatAccess? _access;

  Future<void> _loadAccess() async {
    try {
      final access = await ChatAccessService.check(widget.otherUserId);
      if (mounted) setState(() => _access = access);
    } catch (e) {
      debugPrint('Could not check chat access: $e');
    }
  }

  /// False when the monthly free chats are used up. The typed text is kept.
  Future<bool> _mayStart() async {
    if (_access?.isNew == false) return true;
    await _loadAccess(); // A plan may have been bought since the chat opened
    if (_access?.allowed ?? true) return true;
    if (mounted) {
      await showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (_) => const PremiumPlanPromptSheet(),
      );
    }
    return false;
  }

  /// Bookkeeping after a message was delivered.
  Future<void> _onSent() async {
    final access = _access;
    if (access?.isNew ?? false) {
      setState(() => _access = const ChatAccess(isNew: false));
      _logChatStarted();
      if (access!.remaining != null) {
        ChatAccessService.recordStart(widget.otherUserId).catchError((
          Object e,
        ) {
          debugPrint('Could not record free chat: $e');
        });
      }
    }
    await maybeAskForNotifications(context);
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      if (!await _mayStart()) return;
      await _chatService.sendMessage(
        receiverId: widget.otherUserId,
        content: text,
      );
      if (mounted) {
        _messageController.clear();
        _onSent();
      }

      // Mark messages as read when sending
      if (_currentChatRoomId != null) {
        await _chatService.markMessagesAsRead(_currentChatRoomId!);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sending message: $e'),
            backgroundColor: const Color(0xFFE53E3E),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    try {
      if (!await _mayStart()) return;
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (picked == null) return;

      setState(() => _isUploadingImage = true);

      final url = await FirebaseStorageService.uploadImage(
        kIsWeb ? picked : picked.path,
        folder: 'chat_images',
      );

      await _chatService.sendImageMessage(
        receiverId: widget.otherUserId,
        imageUrl: url,
      );
      if (mounted) _onSent();

      if (_currentChatRoomId != null) {
        await _chatService.markMessagesAsRead(_currentChatRoomId!);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send image: $e'),
            backgroundColor: const Color(0xFFE53E3E),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingImage = false);
      }
    }
  }

  void _showImageSourcePicker() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: context.tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Send Image',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      InkWell(
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickAndSendImage(ImageSource.camera);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF3B82F6,
                                  ).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: Color(0xFF3B82F6),
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Camera',
                                style: TextStyle(
                                  color: context.tokens.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickAndSendImage(ImageSource.gallery);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.photo_library_rounded,
                                  color: Color(0xFF10B981),
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Gallery',
                                style: TextStyle(
                                  color: context.tokens.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
  }

  void _showFullScreenImage(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder:
          (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.zero,
            child: Stack(
              alignment: Alignment.center,
              children: [
                InteractiveViewer(
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    placeholder:
                        (context, url) => const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                    errorWidget:
                        (context, url, error) => const Icon(
                          Icons.error,
                          color: Colors.white,
                          size: 48,
                        ),
                  ),
                ),
                Positioned(
                  top: 40,
                  right: 16,
                  child: IconButton(
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: context.tokens.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6),
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: Text(
                  widget.otherUserName.isNotEmpty
                      ? widget.otherUserName[0].toUpperCase()
                      : 'U',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.otherUserName,
                          style: TextStyle(
                            color: context.tokens.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      VerificationBadge(userId: widget.otherUserId, size: 16),
                    ],
                  ),
                  Text(
                    'Direct Chat',
                    style: TextStyle(
                      color: context.tokens.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: context.tokens.surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: context.tokens.textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: context.tokens.border),
        ),
      ),
      body: Column(
        children: [
          // Header showing who the user is messaging
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.tokens.surface,
              border: Border(
                bottom: BorderSide(color: context.tokens.border, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  size: 14,
                  color: context.tokens.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Messages with ${widget.otherUserName}',
                  style: TextStyle(
                    color: context.tokens.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (_showSafetyNote) _buildSafetyNote(),
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chatService.getMessages(widget.otherUserId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: context.tokens.danger,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Error loading messages',
                            style: TextStyle(
                              color: context.tokens.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${snapshot.error}',
                            style: TextStyle(
                              color: context.tokens.textSecondary,
                              fontSize: 14,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF3B82F6),
                      strokeWidth: 2.5,
                    ),
                  );
                }

                final messages = snapshot.data ?? [];

                if (messages.isEmpty) {
                  return Center(
                    child: Container(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: context.tokens.border,
                              borderRadius: BorderRadius.circular(40),
                            ),
                            child: Icon(
                              Icons.home_work_outlined,
                              size: 40,
                              color: context.tokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Start your conversation',
                            style: TextStyle(
                              color: context.tokens.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ask about property details, schedule a viewing,\nor discuss your requirements',
                            style: TextStyle(
                              color: context.tokens.textSecondary,
                              fontSize: 14,
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe = message.senderId == currentUserId;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        mainAxisAlignment:
                            isMe
                                ? MainAxisAlignment.end
                                : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!isMe) ...[
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFF3B82F6),
                                borderRadius: BorderRadius.circular(16),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF3B82F6),
                                    Color(0xFF1D4ED8),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  widget.otherUserName.isNotEmpty
                                      ? widget.otherUserName[0].toUpperCase()
                                      : 'U',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.75,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    isMe
                                        ? context.tokens.primaryFill
                                        : (context.tokens.surface),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                                  bottomRight: Radius.circular(isMe ? 4 : 16),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                                border:
                                    !isMe && !isDark
                                        ? Border.all(
                                          color: const Color(0xFFE5E7EB),
                                          width: 1,
                                        )
                                        : null,
                              ),
                              child: Column(
                                crossAxisAlignment:
                                    isMe
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                children: [
                                  if (message.isImage &&
                                      message.imageUrl != null) ...[
                                    GestureDetector(
                                      onTap:
                                          () => _showFullScreenImage(
                                            message.imageUrl!,
                                          ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: CachedNetworkImage(
                                          imageUrl: message.imageUrl!,
                                          width: 220,
                                          height: 200,
                                          fit: BoxFit.cover,
                                          placeholder:
                                              (context, url) => Container(
                                                width: 220,
                                                height: 200,
                                                color: Colors.black12,
                                                child: const Center(
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                ),
                                              ),
                                          errorWidget:
                                              (context, url, error) =>
                                                  Container(
                                                    width: 220,
                                                    height: 120,
                                                    color: Colors.black12,
                                                    child: const Center(
                                                      child: Icon(
                                                        Icons.broken_image,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                  ),
                                        ),
                                      ),
                                    ),
                                    if (message.content.isNotEmpty &&
                                        message.content != '📷 Image')
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          message.content,
                                          style: TextStyle(
                                            color:
                                                isMe
                                                    ? Colors.white
                                                    : (isDark
                                                        ? Colors.white
                                                        : const Color(
                                                          0xFF374151,
                                                        )),
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                  ] else ...[
                                    Text(
                                      message.content,
                                      style: TextStyle(
                                        color:
                                            isMe
                                                ? Colors.white
                                                : (context.tokens.textPrimary),
                                        fontSize: 15,
                                        height: 1.4,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                  ],
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _formatTime(message.timestamp),
                                        style: TextStyle(
                                          color:
                                              isMe
                                                  ? Colors.white.withOpacity(
                                                    0.8,
                                                  )
                                                  : (isDark
                                                      ? Colors.white60
                                                      : const Color(
                                                        0xFF9CA3AF,
                                                      )),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          message.isRead
                                              ? Icons.done_all_rounded
                                              : Icons.check_rounded,
                                          size: 14,
                                          color:
                                              message.isRead
                                                  ? const Color(0xFF93C5FD)
                                                  : Colors.white70,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (isMe) const SizedBox(width: 8),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_isUploadingImage)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFF3B82F6).withOpacity(0.1),
              child: const Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF3B82F6),
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Uploading image...',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF3B82F6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          if (_access case ChatAccess(isNew: true, :final remaining?))
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                remaining == 0
                    ? 'No free chats left this month. Replies are always free.'
                    : '$remaining free ${remaining == 1 ? 'chat' : 'chats'} left this month',
                style: context.tokens.label,
                textAlign: TextAlign.center,
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 8),
            decoration: BoxDecoration(
              color: context.tokens.surface,
              border: Border(
                top: BorderSide(color: context.tokens.border, width: 1),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.add_photo_alternate_outlined,
                      color: context.tokens.textSecondary,
                    ),
                    onPressed:
                        _isUploadingImage ? null : _showImageSourcePicker,
                    tooltip: 'Send Image',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Type your message...',
                        hintStyle: TextStyle(
                          color: context.tokens.textSecondary,
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                        ),
                        filled: true,
                        fillColor: context.tokens.bg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: context.tokens.border,
                            width: 1,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: context.tokens.border,
                            width: 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: Color(0xFF3B82F6),
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      style: TextStyle(
                        color: context.tokens.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                      ),
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 4,
                      minLines: 1,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3B82F6).withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: _isLoading ? null : _sendMessage,
                        child: Center(
                          child:
                              _isLoading
                                  ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
