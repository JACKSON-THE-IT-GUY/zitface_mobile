import 'dart:async';
import 'dart:typed_data';

import 'package:zitface_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/zitface_backend.dart';
import '../services/demo_chats.dart';
import '../services/presence_service.dart';
import '../widget/profile_avatar.dart';

class ChatDetailScreen extends StatefulWidget {
  final String peerName;
  final String peerHandle;
  final bool isOnline;
  final String? conversationId;
  final String peerAvatarUrl;
  final String? peerId;

  const ChatDetailScreen({
    super.key,
    required this.peerName,
    required this.peerHandle,
    this.isOnline = true,
    this.conversationId,
    this.peerAvatarUrl = '',
    this.peerId,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _emojiScrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  final List<Map<String, dynamic>> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSubscription;
  late bool _isOnline = widget.isOnline;
  bool _showEmojiPicker = false;
  bool _isSendingAttachment = false;

  @override
  void initState() {
    super.initState();
    PresenceService.instance.addListener(_presenceChanged);
    if (!ZitfaceBackend.isConfigured) {
      _messages.addAll(DemoChats.messagesFor(widget.peerName));
    }
    if (ZitfaceBackend.isConfigured && widget.conversationId != null) {
      _messagesSubscription =
          ZitfaceBackend.watchMessages(widget.conversationId!).listen(
            (rows) {
              if (!mounted) return;
              final orderedRows = List<Map<String, dynamic>>.from(rows)
                ..sort((first, second) {
                  final firstTime = DateTime.parse(
                    first['created_at'] as String,
                  );
                  final secondTime = DateTime.parse(
                    second['created_at'] as String,
                  );
                  final timeOrder = firstTime.compareTo(secondTime);
                  if (timeOrder != 0) return timeOrder;
                  return (first['id'] as String).compareTo(
                    second['id'] as String,
                  );
                });
              setState(() {
                final pending = _messages
                    .where((message) => message['pending'] == true)
                    .toList();
                _messages
                  ..clear()
                  ..addAll(orderedRows.map(_messageFromRemote))
                  ..addAll(pending);
              });
              _scrollToBottom();
            },
            onError: (Object error) {
              if (mounted) _showMessageError('load', error);
            },
          );
    }
  }

  @override
  void dispose() {
    PresenceService.instance.removeListener(_presenceChanged);
    _messagesSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _emojiScrollController.dispose();
    super.dispose();
  }

  void _presenceChanged() {
    if (!mounted || widget.peerId == null) return;
    final isOnline = PresenceService.instance.isOnline(widget.peerId);
    if (isOnline == _isOnline) return;
    setState(() => _isOnline = isOnline);
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    final pendingId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    _messageController.clear();

    if (ZitfaceBackend.isConfigured) {
      final conversationId = widget.conversationId;
      if (conversationId == null) {
        _showMessageError(
          'send',
          StateError('The conversation is not available.'),
        );
        return;
      }
      if (mounted) {
        setState(() {
          _messages.add({
            'id': pendingId,
            'sender': 'me',
            'text': text,
            'time': 'Sending',
            'pending': true,
          });
        });
        _scrollToBottom();
      }
      try {
        final row = await ZitfaceBackend.sendMessage(
          conversationId: conversationId,
          body: text,
        );
        if (mounted) {
          setState(() {
            _messages.removeWhere((message) => message['id'] == pendingId);
            if (!_messages.any((message) => message['id'] == row['id'])) {
              _messages.add(_messageFromRemote(row));
            }
          });
          _scrollToBottom();
        }
      } on Exception catch (error) {
        if (mounted) {
          setState(
            () => _messages.removeWhere(
              (message) => message['id'] == pendingId,
            ),
          );
          _messageController.text = text;
          _showMessageError('send', error);
        }
      }
      return;
    }

    DemoChats.send(widget.peerName, widget.peerHandle, text);
    setState(() {
      _messages
        ..clear()
        ..addAll(DemoChats.messagesFor(widget.peerName));
    });

    _scrollToBottom();
  }

  Map<String, dynamic> _messageFromRemote(Map<String, dynamic> row) {
    final rawCreatedAt = row['created_at'];
    final createdAt = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt)?.toLocal()
        : null;
    if (createdAt == null) {
      throw const FormatException('A message has an invalid timestamp.');
    }
    final hour = createdAt.hour % 12 == 0 ? 12 : createdAt.hour % 12;
    final time =
        '$hour:${createdAt.minute.toString().padLeft(2, '0')} ${createdAt.hour < 12 ? 'AM' : 'PM'}';
    return {
      'id': row['id']?.toString() ?? '',
      'sender': row['sender_id'] == ZitfaceBackend.client.auth.currentUser?.id
          ? 'me'
          : 'peer',
      'text': row['body'] is String ? row['body'] as String : '',
      'time': time,
      'attachment_url': row['attachment_url'] as String?,
      'attachment_name': row['attachment_name'] as String?,
      'attachment_type': row['attachment_type'] as String?,
      'attachment_size': row['attachment_size'] is num
          ? (row['attachment_size'] as num).toInt()
          : null,
      'pending': false,
    };
  }

  Future<void> _sendAttachment({
    required Uint8List bytes,
    required String name,
    required String contentType,
  }) async {
    if (_isSendingAttachment) return;
    final conversationId = widget.conversationId;
    if (!ZitfaceBackend.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attachments require a connected account.'),
        ),
      );
      return;
    }
    if (conversationId == null) {
      _showMessageError(
        'send attachment',
        StateError('The conversation is not available.'),
      );
      return;
    }
    if (bytes.lengthInBytes > 52428800) {
      _showMessageError(
        'send attachment',
        const FormatException('Attachments must be 50 MB or smaller.'),
      );
      return;
    }
    final pendingId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _isSendingAttachment = true;
      _messages.add({
        'id': pendingId,
        'sender': 'me',
        'text': '',
        'time': 'Uploading',
        'pending': true,
        'attachment_name': name,
        'attachment_type': contentType,
        'attachment_bytes': bytes,
      });
    });
    _scrollToBottom();
    try {
      final row = await ZitfaceBackend.sendMessage(
        conversationId: conversationId,
        attachmentBytes: bytes,
        attachmentName: name,
        attachmentType: contentType,
      );
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((message) => message['id'] == pendingId);
        if (!_messages.any((message) => message['id'] == row['id'])) {
          _messages.add(_messageFromRemote(row));
        }
      });
      _scrollToBottom();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _messages.removeWhere((message) => message['id'] == pendingId),
      );
      _showMessageError('send attachment', error);
    } finally {
      if (mounted) setState(() => _isSendingAttachment = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final photo = await _imagePicker.pickImage(
        source: source,
        imageQuality: 90,
      );
      if (photo == null) return;
      final bytes = await photo.readAsBytes();
      await _sendAttachment(
        bytes: bytes,
        name: photo.name,
        contentType: _imageContentType(bytes),
      );
    } on Exception catch (error) {
      if (mounted) _showMessageError('choose photo', error);
    }
  }

  String _imageContentType(Uint8List bytes) {
    if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<void> _pickFile() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.any);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final extension = file.extension?.toLowerCase();
      final contentType = switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'mp4' => 'video/mp4',
        'mov' => 'video/quicktime',
        'mp3' => 'audio/mpeg',
        'wav' => 'audio/wav',
        'pdf' => 'application/pdf',
        'txt' => 'text/plain',
        _ => 'application/octet-stream',
      };
      await _sendAttachment(
        bytes: bytes,
        name: file.name,
        contentType: contentType,
      );
    } on Exception catch (error) {
      if (mounted) _showMessageError('choose file', error);
    }
  }

  Future<void> _showAttachmentOptions() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Photo library'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.attach_file_rounded),
              title: const Text('Choose file'),
              onTap: () => Navigator.pop(context, 'file'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'camera') await _pickPhoto(ImageSource.camera);
    if (action == 'gallery') await _pickPhoto(ImageSource.gallery);
    if (action == 'file') await _pickFile();
  }

  Future<void> _openAttachment(Map<String, dynamic> message) async {
    final url = message['attachment_url'] as String?;
    if (url == null) return;
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      _showMessageError(
        'open attachment',
        StateError('No compatible application was available.'),
      );
    }
  }

  void _showMessageError(String action, Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not $action messages: $error')),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: Theme.of(context).colorScheme.onSurface,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Stack(
              children: [
                ProfileAvatar(
                  radius: 18,
                  name: widget.peerName,
                  avatarUrl: widget.peerAvatarUrl,
                ),
                if (_isOnline)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.surface,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.peerName,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _isOnline ? 'Online' : widget.peerHandle,
                  style: TextStyle(
                    color: _isOnline
                        ? AppColors.success
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final isMe = msg['sender'] == 'me';
                  final scheme = Theme.of(context).colorScheme;
                  final messageForeground = isMe
                      ? scheme.onPrimary
                      : scheme.onSurface;

                  return Align(
                    alignment: isMe
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? scheme.primary
                            : Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isMe ? 18 : 4),
                          bottomRight: Radius.circular(isMe ? 4 : 18),
                        ),
                        border: isMe
                            ? null
                            : Border.all(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.08),
                              ),
                      ),
                      child: Column(
                        crossAxisAlignment: isMe
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          if ((msg['attachment_type'] as String?)
                                  ?.startsWith('image/') ==
                              true) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: msg['attachment_bytes'] is Uint8List
                                  ? Image.memory(
                                      msg['attachment_bytes'] as Uint8List,
                                      width: 240,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.network(
                                      msg['attachment_url'] as String? ?? '',
                                      width: 240,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const SizedBox(
                                        width: 160,
                                        child: Text('Image unavailable'),
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 8),
                          ] else if (msg['attachment_name'] != null) ...[
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => _openAttachment(msg),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                  Icon(
                                    Icons.insert_drive_file_outlined,
                                    color: messageForeground,
                                  ),
                                  const SizedBox(width: 8),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            msg['attachment_name'] as String,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: messageForeground,
                                            ),
                                          ),
                                          Text(
                                            _formatAttachmentSize(
                                              msg['attachment_size'] as int?,
                                            ),
                                            style: TextStyle(
                                              color: messageForeground
                                                  .withValues(alpha: 0.75),
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          if ((msg['text'] as String?)?.isNotEmpty == true)
                            Text(
                              msg['text'] as String,
                              style: TextStyle(
                                color: messageForeground,
                                fontSize: 14,
                                height: 1.3,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            msg['time'],
                            style: TextStyle(
                              color: isMe
                                  ? scheme.onPrimary.withValues(alpha: 0.72)
                                  : scheme.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Message Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Add attachment',
                    onPressed: _isSendingAttachment
                        ? null
                        : _showAttachmentOptions,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.08),
                        ),
                      ),
                      child: TextField(
                        controller: _messageController,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          suffixIcon: IconButton(
                            tooltip: 'Choose emoji',
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              setState(
                                () => _showEmojiPicker = !_showEmojiPicker,
                              );
                            },
                            icon: const Icon(Icons.emoji_emotions_outlined),
                          ),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Send message',
                    onPressed: _sendMessage,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.onAccent,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ),
            Offstage(
              offstage: !_showEmojiPicker,
              child: EmojiPicker(
                textEditingController: _messageController,
                scrollController: _emojiScrollController,
                config: Config(
                  height: 280,
                  checkPlatformCompatibility: true,
                  viewOrderConfig: const ViewOrderConfig(),
                  emojiViewConfig: EmojiViewConfig(
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    noRecents: Text(
                      'No recent emojis',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  skinToneConfig: const SkinToneConfig(
                    rememberSkinTone: true,
                  ),
                  categoryViewConfig: CategoryViewConfig(
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    indicatorColor: Theme.of(context).colorScheme.primary,
                    iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                    iconColorSelected:
                        Theme.of(context).colorScheme.primary,
                    backspaceColor: Theme.of(context).colorScheme.primary,
                  ),
                  bottomActionBarConfig: BottomActionBarConfig(
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    buttonColor: Theme.of(context).colorScheme.primary,
                    buttonIconColor:
                        Theme.of(context).colorScheme.onPrimary,
                  ),
                  searchViewConfig: SearchViewConfig(
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    buttonIconColor:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                    inputTextStyle: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    hintTextStyle: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatAttachmentSize(int? bytes) {
    if (bytes == null) return 'Uploading';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }
}
