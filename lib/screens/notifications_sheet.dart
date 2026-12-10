import 'dart:async';

import 'package:flutter/material.dart';

import '../services/zitface_backend.dart';
import '../widget/profile_avatar.dart';

class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  String? _error;
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _subscription = ZitfaceBackend.watchNotifications().listen((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    try {
      final notifications = await ZitfaceBackend.loadNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _isLoading = false;
        _error = null;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    final id = notification['id'] as String;
    await ZitfaceBackend.markNotificationRead(id);
    if (!mounted) return;
    final type = notification['notification_type'] as String?;
    Navigator.pop(context);
    if (type == 'friend_request' || type == 'friend_request_accepted') {
      widget.onNavigate(2);
    } else if (type == 'new_message') {
      widget.onNavigate(5);
    }
  }

  (String, IconData) _label(Map<String, dynamic> notification) {
    final actor = notification['actor_name'] as String? ?? 'ZITFACE member';
    return switch (notification['notification_type']) {
      'friend_request' => ('$actor sent you a friend request.', Icons.person_add),
      'friend_request_accepted' => (
          '$actor accepted your friend request.',
          Icons.how_to_reg,
        ),
      'new_message' => ('$actor sent you a message.', Icons.chat_bubble_outline),
      _ => ('You have a new notification.', Icons.notifications_outlined),
    };
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
              child: Row(
                children: [
                  Text(
                    'Notifications',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _notifications.isEmpty
                        ? null
                        : () async {
                            await ZitfaceBackend.markNotificationsRead();
                            await _load();
                          },
                    child: const Text('Mark all read'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (_isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Could not load notifications: $_error'),
                  ),
                ),
              )
            else if (_notifications.isEmpty)
              const Expanded(
                child: Center(child: Text('You have no notifications yet.')),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notification = _notifications[index];
                    final label = _label(notification);
                    final unread = notification['read_at'] == null;
                    return ListTile(
                      leading: ProfileAvatar(
                        radius: 22,
                        name:
                            notification['actor_name'] as String? ??
                            'ZITFACE member',
                        avatarUrl:
                            notification['actor_avatar_url'] as String? ?? '',
                      ),
                      title: Text(
                        label.$1,
                        style: unread
                            ? const TextStyle(fontWeight: FontWeight.w700)
                            : null,
                      ),
                      subtitle: Text(
                        _formatTime(notification['created_at'] as String?),
                      ),
                      trailing: unread
                          ? Icon(
                              label.$2,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : null,
                      onTap: () => unawaited(_openNotification(notification)),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatTime(String? value) {
    final date = DateTime.tryParse(value ?? '')?.toLocal();
    if (date == null) return '';
    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    return '${difference.inDays}d ago';
  }
}
