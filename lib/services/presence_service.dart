import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PresenceService extends ChangeNotifier {
  PresenceService._();

  static final PresenceService instance = PresenceService._();

  RealtimeChannel? _channel;
  String? _userId;
  Set<String> _onlineUserIds = {};

  Set<String> get onlineUserIds => Set.unmodifiable(_onlineUserIds);

  bool isOnline(String? userId) =>
      userId != null && _onlineUserIds.contains(userId);

  Future<void> start() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null || _userId == userId && _channel != null) return;

    await stop();
    _userId = userId;
    final channel = client.channel(
      'zitface-presence',
      opts: RealtimeChannelConfig(key: userId),
    );
    _channel = channel;
    channel
      ..onPresenceSync((_) => _syncPresence(channel))
      ..onPresenceJoin((_) => _syncPresence(channel))
      ..onPresenceLeave((_) => _syncPresence(channel))
      ..subscribe((status, error) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          await channel.track({
            'user_id': userId,
            'online_at': DateTime.now().toUtc().toIso8601String(),
          });
          _syncPresence(channel);
        } else if (status == RealtimeSubscribeStatus.channelError) {
          debugPrint('Could not connect to ZITFACE presence: $error');
        }
      });
  }

  void _syncPresence(RealtimeChannel channel) {
    final next = <String>{};
    for (final state in channel.presenceState()) {
      for (final presence in state.presences) {
        final userId = presence.payload['user_id'] as String?;
        if (userId != null && userId.isNotEmpty) next.add(userId);
      }
    }
    next.addAll({?_userId});
    if (setEquals(_onlineUserIds, next)) return;
    _onlineUserIds = next;
    notifyListeners();
  }

  Future<void> stop() async {
    final channel = _channel;
    _channel = null;
    _userId = null;
    _onlineUserIds = {};
    if (channel != null) {
      await Supabase.instance.client.removeChannel(channel);
    }
    notifyListeners();
  }
}
