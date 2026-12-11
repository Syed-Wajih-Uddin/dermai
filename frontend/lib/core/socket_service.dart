import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'api.dart';
import 'auth.dart';
import 'config.dart';
import 'helpers.dart';

/// Real-time layer (Socket.IO): chat, notifications, online status.
class SocketService {
  SocketService(this.freshToken);
  final Future<String?> Function() freshToken;
  io.Socket? _s;
  int _retries = 0;
  final notifications = StreamController<M>.broadcast();
  final messages = StreamController<M>.broadcast();
  final typing = StreamController<M>.broadcast();
  final reads = StreamController<M>.broadcast();
  final presenceChanged = StreamController<void>.broadcast();
  final Set<String> online = {};

  bool isOnline(String id) => online.contains(id);

  void connect(String token) {
    disconnect();
    final s = io.io(Config.fileBase, io.OptionBuilder().setTransports(['websocket']).setAuth({'token': token}).disableAutoConnect().build());
    _s = s;
    s.on('notification', (d) => notifications.add(asMap(d)));
    s.on('new_message', (d) => messages.add(asMap(d)));
    s.on('typing', (d) => typing.add(asMap(d)));
    s.on('messages_read', (d) => reads.add(asMap(d)));
    s.on('presence_list', (d) { online..clear()..addAll((d as List).map((e) => e.toString())); presenceChanged.add(null); });
    s.on('presence', (d) {
      final m = asMap(d);
      m['online'] == true ? online.add(m['userId']) : online.remove(m['userId']);
      presenceChanged.add(null);
    });
    s.on('connect', (_) => _retries = 0);
    s.on('connect_error', (_) async {
      // access token may have expired: refresh it and reconnect (max 3 tries)
      if (_retries++ < 3) {
        await Future.delayed(const Duration(seconds: 2));
        final t = await freshToken();
        if (t != null && _s == s) connect(t);
      }
    });
    s.connect();
  }

  Future<M> sendMessage(M data) {
    final c = Completer<M>();
    _s?.emitWithAck('send_message', data, ack: (r) => c.complete(asMap(r)));
    Future.delayed(const Duration(seconds: 10), () { if (!c.isCompleted) c.complete({'error': 'Message timed out'}); });
    return c.future;
  }

  void setTyping(String roomId, bool v) => _s?.emit('typing', {'roomId': roomId, 'isTyping': v});
  void markRead(String roomId) => _s?.emit('mark_read', {'roomId': roomId});

  void disconnect() { _s?.dispose(); _s = null; online.clear(); }
  void dispose() { disconnect(); for (final c in [notifications, messages, typing, reads, presenceChanged]) { c.close(); } }
}

final socketProvider = Provider<SocketService>((ref) {
  final s = SocketService(() async {
    try { await ref.read(dioProvider).get('/auth/me'); } catch (_) {}
    return TokenStore.access;
  });
  ref.listen<AuthState>(authProvider, (prev, next) {
    if (next.user != null && TokenStore.access != null) {
      if (prev?.user == null) s.connect(TokenStore.access!);
    } else { s.disconnect(); }
  }, fireImmediately: true);
  ref.onDispose(s.dispose);
  return s;
});

class UnreadNotifier extends StateNotifier<int> {
  UnreadNotifier(this.ref) : super(0) {
    refresh();
    _sub = ref.read(socketProvider).notifications.stream.listen((_) => state = state + 1);
  }
  final Ref ref;
  StreamSubscription? _sub;
  Future<void> refresh() async {
    try { final r = await ref.read(dioProvider).get('/notifications/unread-count'); state = r.data['count'] as int; } catch (_) {}
  }
  @override
  void dispose() { _sub?.cancel(); super.dispose(); }
}

final unreadProvider = StateNotifierProvider<UnreadNotifier, int>((ref) {
  ref.watch(authProvider.select((a) => a.user?['id'])); // rebuild when a different user logs in
  return UnreadNotifier(ref);
});
