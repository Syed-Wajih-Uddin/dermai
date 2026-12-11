import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/helpers.dart';
import '../../core/socket_service.dart';
import '../../core/theme.dart';
import '../../shared/widgets.dart';

class ChatPage extends ConsumerStatefulWidget {
  final String? initialRoom;
  const ChatPage({super.key, this.initialRoom});
  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  List<M> rooms = [];
  String? selected;
  bool loading = true;
  StreamSubscription? _sub, _pres;

  @override
  void initState() {
    super.initState();
    selected = widget.initialRoom;
    _load();
    final s = ref.read(socketProvider);
    _sub = s.messages.stream.listen((_) => _load(silent: true));
    _pres = s.presenceChanged.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _pres?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      final r = await ref.dio.get('/chat/rooms');
      rooms = asList(r.data['data']);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  M _other(M room) {
    final me = ref.read(authProvider).user!['id'];
    return asList(room['participants'])
        .firstWhere((p) => p['_id'] != me, orElse: () => {});
  }

  Future<void> _newChat() async {
    final id = await showDialog<String>(
        context: context, builder: (_) => const _NewChatDialog());
    if (id != null) {
      selected = id;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _RoomList(
        rooms: rooms,
        selected: selected,
        loading: loading,
        other: _other,
        isOnline: (id, fallback) =>
            ref.read(socketProvider).isOnline(id) || fallback,
        onSelect: (id) => setState(() => selected = id),
        onNew: _newChat);
    final room = rooms.where((r) => r['_id'] == selected).firstOrNull;
    final conv = room == null
        ? _EmptyConversation(onNew: _newChat)
        : _Conversation(
            key: ValueKey(selected),
            room: room,
            other: _other(room),
            onBack: () => setState(() => selected = null),
            onActivity: () => _load(silent: true));
    return LayoutBuilder(builder: (c, box) {
      final wide = box.maxWidth >= 820;
      final shell = (Widget w) => AppCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(borderRadius: BorderRadius.circular(18), child: w));
      if (wide)
        return shell(Row(children: [
          SizedBox(width: 340, child: list),
          Container(width: 1, color: Theme.of(c).dividerColor),
          Expanded(child: conv),
        ]));
      return shell(selected == null ? list : conv);
    });
  }
}

class _EmptyConversation extends StatelessWidget {
  final VoidCallback onNew;
  const _EmptyConversation({required this.onNew});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.teal.withOpacity(.16),
                    AppColors.mint.withOpacity(.04),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.teal.withOpacity(.15),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.forum_rounded,
                  size: 44, color: AppColors.teal),
            ),
            const SizedBox(height: 22),
            const Text(
              'Select a conversation',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  letterSpacing: -0.2),
            ),
            const SizedBox(height: 6),
            Text(
              'Or start a new chat with a dermatologist or our support team.',
              textAlign: TextAlign.center,
              style: TextStyle(color: hint, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onNew,
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('Start a new chat'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomList extends StatelessWidget {
  final List<M> rooms;
  final String? selected;
  final bool loading;
  final M Function(M) other;
  final bool Function(String, bool) isOnline;
  final ValueChanged<String> onSelect;
  final VoidCallback onNew;
  const _RoomList(
      {required this.rooms,
      required this.selected,
      required this.loading,
      required this.other,
      required this.isOnline,
      required this.onSelect,
      required this.onNew});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 12, 16),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.teal.withOpacity(.18),
                  AppColors.teal.withOpacity(.05),
                ],
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.chat_bubble_rounded,
                size: 18, color: AppColors.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Messages',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        )),
                const SizedBox(height: 2),
                Text(
                  '${rooms.length} conversation${rooms.length == 1 ? '' : 's'}',
                  style: TextStyle(fontSize: 11.5, color: hint),
                ),
              ],
            ),
          ),
          IconButton.filled(
            tooltip: 'New chat',
            onPressed: onNew,
            icon: const Icon(Icons.edit_rounded, size: 18),
            style: IconButton.styleFrom(
              minimumSize: const Size(42, 42),
              padding: const EdgeInsets.all(10),
            ),
          ),
        ]),
      ),
      Divider(height: 1, color: Theme.of(context).dividerColor),
      Expanded(
        child: loading && rooms.isEmpty
            ? const LoadingView()
            : rooms.isEmpty
                ? EmptyState('No conversations yet',
                    icon: Icons.chat_bubble_outline_rounded,
                    action: FilledButton(
                        onPressed: onNew, child: const Text('Start a chat')))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: rooms.length,
                    itemBuilder: (c, i) {
                      final r = rooms[i];
                      final o = other(r);
                      final unread = (r['unread'] ?? 0) as int;
                      final on =
                          isOnline(o['_id'] ?? '', o['isOnline'] == true);
                      final isDoctor = o['role'] == 'doctor';
                      final isSelected = r['_id'] == selected;
                      final lastMsg =
                          (r['lastMessage'] ?? 'No messages yet').toString();
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 2),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => onSelect(r['_id']),
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.teal.withOpacity(.1)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.teal.withOpacity(.25)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(children: [
                                Stack(children: [
                                  Avatar(
                                      url: o['profilePicture'],
                                      name: o['fullName'],
                                      radius: 24),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: on ? AppColors.low : Colors.grey,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Theme.of(c).cardColor,
                                            width: 2),
                                        boxShadow: on
                                            ? [
                                                BoxShadow(
                                                    color: AppColors.low
                                                        .withOpacity(.55),
                                                    blurRadius: 5),
                                              ]
                                            : null,
                                      ),
                                    ),
                                  ),
                                ]),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Flexible(
                                          child: Text(
                                            '${isDoctor ? 'Dr. ' : ''}${o['fullName'] ?? 'User'}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: unread > 0
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              fontSize: 13.5,
                                              letterSpacing: -0.1,
                                            ),
                                          ),
                                        ),
                                        if (isDoctor) ...[
                                          const SizedBox(width: 4),
                                          const Icon(Icons.verified_rounded,
                                              size: 14, color: AppColors.teal),
                                        ],
                                      ]),
                                      const SizedBox(height: 3),
                                      Text(
                                        lastMsg,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: unread > 0
                                              ? Theme.of(c).hintColor
                                              : hint,
                                          fontWeight: unread > 0
                                              ? FontWeight.w500
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      timeAgo(r['lastMessageAt']),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: unread > 0
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color:
                                            unread > 0 ? AppColors.teal : hint,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    if (unread > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          gradient: AppColors.gradient,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          boxShadow: [
                                            BoxShadow(
                                                color: AppColors.teal
                                                    .withOpacity(.4),
                                                blurRadius: 6),
                                          ],
                                        ),
                                        child: Text('$unread',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800)),
                                      )
                                    else
                                      const SizedBox(height: 16),
                                  ],
                                ),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    ]);
  }
}

class _NewChatDialog extends ConsumerStatefulWidget {
  const _NewChatDialog();
  @override
  ConsumerState<_NewChatDialog> createState() => _NewChatState();
}

class _NewChatState extends ConsumerState<_NewChatDialog> {
  List<M> contacts = [];
  Timer? _d;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String q) async {
    try {
      final r = await ref.dio.get('/chat/contacts',
          queryParameters: {if (q.isNotEmpty) 'search': q});
      if (mounted) {
        setState(() {
          contacts = asList(r.data['data']);
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      title: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppColors.teal, AppColors.mint]),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(color: AppColors.teal.withOpacity(.35), blurRadius: 10),
            ],
          ),
          child: const Icon(Icons.edit_rounded, size: 20, color: Colors.white),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Text('Start a conversation')),
      ]),
      content: SizedBox(
        width: 440,
        height: 460,
        child: Column(children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search people by name',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) {
              _d?.cancel();
              _d = Timer(const Duration(milliseconds: 350), () => _search(v));
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: loading
                ? const LoadingView()
                : contacts.isEmpty
                    ? const EmptyState('No contacts found',
                        icon: Icons.person_search_rounded)
                    : ListView.separated(
                        itemCount: contacts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 2),
                        itemBuilder: (c, i) {
                          final u = contacts[i];
                          final isDoctor = u['role'] == 'doctor';
                          final isAdmin = u['role'] == 'admin';
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () async {
                                final id = await act(context, () async {
                                  final r = await ref.dio.post('/chat/rooms',
                                      data: {'userId': u['_id']});
                                  Navigator.pop(context, r.data['data']['_id']);
                                });
                                if (!id) return;
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(children: [
                                  Avatar(
                                      url: u['profilePicture'],
                                      name: u['fullName'],
                                      radius: 22),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Flexible(
                                            child: Text(
                                              '${isDoctor ? 'Dr. ' : ''}${u['fullName']}',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13.5),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isDoctor) ...[
                                            const SizedBox(width: 4),
                                            const Icon(Icons.verified_rounded,
                                                size: 14,
                                                color: AppColors.teal),
                                          ],
                                        ]),
                                        const SizedBox(height: 2),
                                        Text(
                                          isAdmin
                                              ? 'Support / Admin'
                                              : cap(u['role']),
                                          style: TextStyle(
                                              fontSize: 12, color: hint),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded,
                                      size: 18, color: hint.withOpacity(.4)),
                                ]),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _Conversation extends ConsumerStatefulWidget {
  final M room, other;
  final VoidCallback onBack, onActivity;
  const _Conversation(
      {super.key,
      required this.room,
      required this.other,
      required this.onBack,
      required this.onActivity});
  @override
  ConsumerState<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends ConsumerState<_Conversation> {
  List<M> msgs = [];
  final input = TextEditingController(),
      scroll = ScrollController(),
      searchC = TextEditingController();
  bool loading = true, searching = false, otherTyping = false;
  Timer? _typingOff, _stopTyping;
  final List<StreamSubscription> _subs = [];
  String get roomId => widget.room['_id'];
  String get otherId => widget.other['_id'] ?? '';

  @override
  void initState() {
    super.initState();
    final s = ref.read(socketProvider);
    _load();
    _subs.add(s.messages.stream.listen((m) {
      if (m['room'] != roomId || !mounted) return;
      if (!msgs.any((x) => x['_id'] == m['_id'])) setState(() => msgs.add(m));
      if (m['sender'] != ref.read(authProvider).user!['id']) s.markRead(roomId);
      _toBottom();
      widget.onActivity();
    }));
    _subs.add(s.typing.stream.listen((t) {
      if (t['roomId'] != roomId || t['userId'] != otherId || !mounted) return;
      setState(() => otherTyping = t['isTyping'] == true);
      _typingOff?.cancel();
      if (otherTyping)
        _typingOff = Timer(const Duration(seconds: 4), () {
          if (mounted) setState(() => otherTyping = false);
        });
    }));
    _subs.add(s.reads.stream.listen((r) {
      if (r['roomId'] != roomId || !mounted) return;
      setState(() {
        for (final m in msgs) {
          final rb = List<dynamic>.from(m['readBy'] ?? []);
          if (!rb.contains(r['userId'])) {
            rb.add(r['userId']);
            m['readBy'] = rb;
          }
        }
      });
    }));
    _subs.add(s.presenceChanged.stream.listen((_) {
      if (mounted) setState(() {});
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _typingOff?.cancel();
    _stopTyping?.cancel();
    super.dispose();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients)
          scroll.animateTo(scroll.position.maxScrollExtent + 80,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut);
      });

  Future<void> _load({String? search}) async {
    try {
      final r = await ref.dio.get('/chat/rooms/$roomId/messages',
          queryParameters: {
            if (search != null && search.isNotEmpty) 'search': search
          });
      msgs = asList(r.data['data']);
      if (search == null || search.isEmpty) {
        ref.read(socketProvider).markRead(roomId);
        widget.onActivity();
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
    _toBottom();
  }

  Future<void> _send({String? attachUrl, String? kind}) async {
    final text = input.text.trim();
    if (text.isEmpty && attachUrl == null) return;
    input.clear();
    ref.read(socketProvider).setTyping(roomId, false);
    final r = await ref.read(socketProvider).sendMessage({
      'roomId': roomId,
      'text': text,
      if (attachUrl != null) 'attachment': {'url': attachUrl, 'kind': kind}
    });
    if (r['error'] != null && mounted)
      snack(context, r['error'].toString(), error: true);
  }

  Future<void> _attach(String type) async {
    try {
      Uint8List? bytes;
      String? name;
      if (type == 'image') {
        final f = await ImagePicker()
            .pickImage(source: ImageSource.gallery, maxWidth: 1600);
        if (f == null) return;
        bytes = await f.readAsBytes();
        name = f.name;
      } else {
        final f = await FilePicker.platform.pickFiles(
            type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
        if (f == null) return;
        bytes = f.files.single.bytes;
        name = f.files.single.name;
      }
      if (bytes == null) return;
      final r = await ref.dio.post('/chat/upload',
          data: FormData.fromMap(
              {'file': MultipartFile.fromBytes(bytes, filename: name)}));
      await _send(attachUrl: r.data['url'], kind: r.data['kind']);
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    }
  }

  Future<void> _share() async {
    final picked = await showDialog<M>(
        context: context, builder: (_) => const _ShareDialog());
    if (picked != null)
      await _send(attachUrl: picked['url'], kind: picked['kind']);
  }

  void _onChanged(String v) {
    ref.read(socketProvider).setTyping(roomId, true);
    _stopTyping?.cancel();
    _stopTyping = Timer(const Duration(milliseconds: 1500),
        () => ref.read(socketProvider).setTyping(roomId, false));
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user!['id'];
    final o = widget.other;
    final on =
        ref.read(socketProvider).isOnline(otherId) || o['isOnline'] == true;
    final dark = isDark(context);
    final hint = Theme.of(context).hintColor;

    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor))),
        child: searching
            ? Row(children: [
                IconButton(
                  onPressed: () {
                    setState(() => searching = false);
                    searchC.clear();
                    _load();
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
                Expanded(
                  child: TextField(
                    controller: searchC,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search messages',
                      isDense: true,
                      border: InputBorder.none,
                    ),
                    onChanged: (v) => _load(search: v),
                  ),
                ),
              ])
            : Row(children: [
                if (MediaQuery.of(context).size.width < 820)
                  IconButton(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                Stack(children: [
                  Avatar(url: o['profilePicture'], name: o['fullName']),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: on ? AppColors.low : Colors.grey,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Theme.of(context).cardColor, width: 2),
                        boxShadow: on
                            ? [
                                BoxShadow(
                                    color: AppColors.low.withOpacity(.55),
                                    blurRadius: 5),
                              ]
                            : null,
                      ),
                    ),
                  ),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(
                            '${o['role'] == 'doctor' ? 'Dr. ' : ''}${o['fullName'] ?? ''}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 14),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (o['role'] == 'doctor') ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified_rounded,
                              size: 15, color: AppColors.teal),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Row(children: [
                        if (otherTyping || on) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.low,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                    color: AppColors.low.withOpacity(.6),
                                    blurRadius: 5),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          otherTyping
                              ? 'typing...'
                              : on
                                  ? 'Online'
                                  : (o['lastSeen'] != null
                                      ? 'Last seen ${timeAgo(o['lastSeen'])}'
                                      : 'Offline'),
                          style: TextStyle(
                            fontSize: 12,
                            color: otherTyping || on ? AppColors.low : hint,
                            fontWeight:
                                otherTyping ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Search messages',
                  onPressed: () => setState(() => searching = true),
                  icon: const Icon(Icons.search_rounded, size: 20),
                ),
              ]),
      ),
      Expanded(
        child: loading
            ? const LoadingView()
            : msgs.isEmpty
                ? EmptyState('Say hello', icon: Icons.waving_hand_rounded)
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: msgs.length + (otherTyping ? 1 : 0),
                    itemBuilder: (c, i) {
                      if (i == msgs.length) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: dark
                                  ? const Color(0xFF223136)
                                  : const Color(0xFFEEF3F4),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const TypingDots(),
                          ),
                        );
                      }
                      final m = msgs[i];
                      final mine = m['sender'] == me;
                      final day = fmtDate(m['createdAt']);
                      final newDay =
                          i == 0 || fmtDate(msgs[i - 1]['createdAt']) != day;
                      final read = List<dynamic>.from(m['readBy'] ?? [])
                          .contains(otherId);
                      final att = m['attachment'] is Map
                          ? asMap(m['attachment'])
                          : null;
                      final prev = i > 0 ? msgs[i - 1] : null;
                      final next = i < msgs.length - 1 ? msgs[i + 1] : null;
                      final groupedAbove = prev != null &&
                          prev['sender'] == m['sender'] &&
                          !newDay;
                      final groupedBelow = next != null &&
                          next['sender'] == m['sender'] &&
                          fmtDate(next['createdAt']) == day;
                      return FadeSlideIn(
                          duration: const Duration(milliseconds: 280),
                          from: Offset(mine ? .04 : -.04, 0),
                          child: Column(children: [
                            if (newDay)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: hint.withOpacity(.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    day,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: hint),
                                  ),
                                ),
                              ),
                            Align(
                              alignment: mine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                constraints:
                                    const BoxConstraints(maxWidth: 440),
                                margin: EdgeInsets.only(
                                  top: groupedAbove ? 2 : 6,
                                  bottom: groupedBelow ? 2 : 6,
                                ),
                                padding:
                                    const EdgeInsets.fromLTRB(14, 10, 14, 8),
                                decoration: BoxDecoration(
                                  gradient: mine ? AppColors.gradient : null,
                                  color: mine
                                      ? null
                                      : (dark
                                          ? const Color(0xFF223136)
                                          : const Color(0xFFEEF3F4)),
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(
                                        groupedAbove && !mine ? 6 : 16),
                                    topRight: Radius.circular(
                                        groupedAbove && mine ? 6 : 16),
                                    bottomLeft: Radius.circular(
                                        groupedBelow && !mine ? 6 : 16),
                                    bottomRight: Radius.circular(
                                        groupedBelow && mine ? 6 : 16),
                                  ),
                                  boxShadow: mine
                                      ? [
                                          BoxShadow(
                                            color:
                                                AppColors.teal.withOpacity(.25),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (att != null)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 6),
                                          child: att['kind'] == 'image'
                                              ? GestureDetector(
                                                  onTap: () =>
                                                      openUrl(att['url']),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                    child: NetImage(att['url'],
                                                        width: 240,
                                                        height: 180),
                                                  ),
                                                )
                                              : InkWell(
                                                  onTap: () =>
                                                      openUrl(att['url']),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            10),
                                                    decoration: BoxDecoration(
                                                      color: mine
                                                          ? Colors.white
                                                              .withOpacity(.15)
                                                          : Colors.black
                                                              .withOpacity(.06),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                      border: mine
                                                          ? Border.all(
                                                              color: Colors
                                                                  .white24)
                                                          : null,
                                                    ),
                                                    child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            att['kind'] ==
                                                                    'prescription'
                                                                ? Icons
                                                                    .medication_rounded
                                                                : Icons
                                                                    .picture_as_pdf_rounded,
                                                            size: 20,
                                                            color: mine
                                                                ? Colors.white
                                                                : AppColors
                                                                    .teal,
                                                          ),
                                                          const SizedBox(
                                                              width: 8),
                                                          Text(
                                                            cap(att['kind']),
                                                            style: TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: mine
                                                                  ? Colors.white
                                                                  : null,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                              width: 6),
                                                          Icon(
                                                              Icons
                                                                  .open_in_new_rounded,
                                                              size: 14,
                                                              color: mine
                                                                  ? Colors
                                                                      .white70
                                                                  : hint),
                                                        ]),
                                                  ),
                                                ),
                                        ),
                                      if ((m['text'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(m['text'],
                                              style: TextStyle(
                                                color:
                                                    mine ? Colors.white : null,
                                                height: 1.35,
                                              )),
                                        ),
                                      const SizedBox(height: 2),
                                      Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(fmtTime(m['createdAt']),
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: mine
                                                      ? Colors.white70
                                                      : hint,
                                                )),
                                            if (mine) ...[
                                              const SizedBox(width: 4),
                                              Icon(Icons.done_all_rounded,
                                                  size: 14,
                                                  color: read
                                                      ? AppColors.mint
                                                      : Colors.white60),
                                            ],
                                          ]),
                                    ]),
                              ),
                            ),
                          ]));
                    },
                  ),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
            border:
                Border(top: BorderSide(color: Theme.of(context).dividerColor))),
        child: Row(children: [
          PopupMenuButton<String>(
            tooltip: 'Attach',
            icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (v) => v == 'share' ? _share() : _attach(v),
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'image',
                  child: ListTile(
                      leading: Icon(Icons.image_rounded, size: 20),
                      title: Text('Photo'),
                      dense: true)),
              PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                      leading: Icon(Icons.picture_as_pdf_rounded, size: 20),
                      title: Text('PDF'),
                      dense: true)),
              PopupMenuItem(
                  value: 'share',
                  child: ListTile(
                      leading: Icon(Icons.medication_rounded, size: 20),
                      title: Text('Report / prescription'),
                      dense: true)),
            ],
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: input,
              minLines: 1,
              maxLines: 4,
              onChanged: _onChanged,
              onSubmitted: (_) => _send(),
              textInputAction: TextInputAction.send,
              decoration: InputDecoration(
                hintText: 'Type a message...',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(
                      color: AppColors.teal.withOpacity(.4), width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              gradient: AppColors.gradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.teal.withOpacity(.35),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: IconButton(
              onPressed: () => _send(),
              icon:
                  const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _ShareDialog extends ConsumerStatefulWidget {
  const _ShareDialog();
  @override
  ConsumerState<_ShareDialog> createState() => _ShareState();
}

class _ShareState extends ConsumerState<_ShareDialog> {
  List<M> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rx =
          await ref.dio.get('/prescriptions', queryParameters: {'limit': 15});
      final rp = await ref.dio.get('/reports', queryParameters: {'limit': 15});
      items = [
        for (final p in asList(rx.data['data']))
          if (p['pdfUrl'] != null)
            {
              'url': p['pdfUrl'],
              'kind': 'prescription',
              'title': 'Prescription - ${fmtDate(p['createdAt'])}'
            },
        for (final r in asList(rp.data['data']))
          if (r['fileUrl'] != null)
            {
              'url': r['fileUrl'],
              'kind': 'report',
              'title': '${r['title'] ?? 'Report'} - ${fmtDate(r['createdAt'])}'
            },
      ];
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      title: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppColors.teal, AppColors.mint]),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(color: AppColors.teal.withOpacity(.35), blurRadius: 10),
            ],
          ),
          child: const Icon(Icons.attach_file_rounded,
              size: 20, color: Colors.white),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Text('Share a document')),
      ]),
      content: SizedBox(
        width: 440,
        height: 360,
        child: loading
            ? const LoadingView()
            : items.isEmpty
                ? const EmptyState('No reports or prescriptions yet',
                    icon: Icons.description_outlined)
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (c, i) {
                      final it = items[i];
                      final isPrescription = it['kind'] == 'prescription';
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pop(context, it),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(context).hintColor.withOpacity(.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: AppColors.teal.withOpacity(.12)),
                            ),
                            child: Row(children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColors.teal.withOpacity(.18),
                                      AppColors.mint.withOpacity(.05),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  isPrescription
                                      ? Icons.medication_rounded
                                      : Icons.description_rounded,
                                  color: AppColors.teal,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it['title'],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isPrescription
                                          ? 'Prescription PDF'
                                          : 'Report PDF',
                                      style: TextStyle(
                                          fontSize: 11.5, color: hint),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18, color: hint.withOpacity(.4)),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
