import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/helpers.dart';
import '../../core/socket_service.dart';
import '../../core/theme.dart';
import '../../shared/paged_list.dart';
import '../../shared/widgets.dart';

// =============================================================
// Hand-rolled JSON (replaces dart:convert)
// =============================================================
class _JsonParser {
  final String src;
  int pos = 0;
  _JsonParser(this.src);

  dynamic parse() {
    _ws();
    final v = _value();
    _ws();
    if (pos != src.length) {
      throw FormatException('Unexpected trailing characters at $pos');
    }
    return v;
  }

  void _ws() {
    while (pos < src.length) {
      final c = src.codeUnitAt(pos);
      if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
        pos++;
      } else {
        break;
      }
    }
  }

  dynamic _value() {
    if (pos >= src.length)
      throw const FormatException('Unexpected end of input');
    final c = src[pos];
    if (c == '{') return _object();
    if (c == '[') return _array();
    if (c == '"') return _string();
    if (c == 't') {
      _expect('true');
      return true;
    }
    if (c == 'f') {
      _expect('false');
      return false;
    }
    if (c == 'n') {
      _expect('null');
      return null;
    }
    return _number();
  }

  void _expect(String s) {
    if (!src.startsWith(s, pos)) {
      throw FormatException('Expected "$s" at $pos');
    }
    pos += s.length;
  }

  Map<String, dynamic> _object() {
    _expect('{');
    _ws();
    final out = <String, dynamic>{};
    if (pos < src.length && src[pos] == '}') {
      pos++;
      return out;
    }
    while (true) {
      _ws();
      if (pos >= src.length || src[pos] != '"') {
        throw FormatException('Expected string key at $pos');
      }
      final k = _string();
      _ws();
      if (pos >= src.length || src[pos] != ':') {
        throw FormatException('Expected ":" at $pos');
      }
      pos++;
      _ws();
      out[k] = _value();
      _ws();
      if (pos >= src.length) throw const FormatException('Unterminated object');
      if (src[pos] == ',') {
        pos++;
        continue;
      }
      if (src[pos] == '}') {
        pos++;
        return out;
      }
      throw FormatException('Expected "," or "}" at $pos');
    }
  }

  List<dynamic> _array() {
    _expect('[');
    _ws();
    final out = <dynamic>[];
    if (pos < src.length && src[pos] == ']') {
      pos++;
      return out;
    }
    while (true) {
      _ws();
      out.add(_value());
      _ws();
      if (pos >= src.length) throw const FormatException('Unterminated array');
      if (src[pos] == ',') {
        pos++;
        continue;
      }
      if (src[pos] == ']') {
        pos++;
        return out;
      }
      throw FormatException('Expected "," or "]" at $pos');
    }
  }

  String _string() {
    _expect('"');
    final buf = StringBuffer();
    while (pos < src.length) {
      final ch = src[pos];
      if (ch == '"') {
        pos++;
        return buf.toString();
      }
      if (ch == r'\') {
        pos++;
        if (pos >= src.length) throw const FormatException('Bad escape');
        final e = src[pos];
        pos++;
        switch (e) {
          case '"':
            buf.write('"');
            break;
          case r'\':
            buf.write(r'\');
            break;
          case '/':
            buf.write('/');
            break;
          case 'b':
            buf.write('\b');
            break;
          case 'f':
            buf.write('\f');
            break;
          case 'n':
            buf.write('\n');
            break;
          case 'r':
            buf.write('\r');
            break;
          case 't':
            buf.write('\t');
            break;
          case 'u':
            if (pos + 4 > src.length)
              throw const FormatException('Bad \\u escape');
            final hex = src.substring(pos, pos + 4);
            pos += 4;
            buf.writeCharCode(int.parse(hex, radix: 16));
            break;
          default:
            throw FormatException('Bad escape \\$e');
        }
      } else {
        buf.write(ch);
        pos++;
      }
    }
    throw const FormatException('Unterminated string');
  }

  num _number() {
    final start = pos;
    if (pos < src.length && (src[pos] == '-' || src[pos] == '+')) pos++;
    while (pos < src.length && _isDigit(src.codeUnitAt(pos))) pos++;
    bool isDouble = false;
    if (pos < src.length && src[pos] == '.') {
      isDouble = true;
      pos++;
      while (pos < src.length && _isDigit(src.codeUnitAt(pos))) pos++;
    }
    if (pos < src.length && (src[pos] == 'e' || src[pos] == 'E')) {
      isDouble = true;
      pos++;
      if (pos < src.length && (src[pos] == '-' || src[pos] == '+')) pos++;
      while (pos < src.length && _isDigit(src.codeUnitAt(pos))) pos++;
    }
    final text = src.substring(start, pos);
    if (text.isEmpty) throw FormatException('Expected number at $start');
    return isDouble ? double.parse(text) : int.parse(text);
  }

  static bool _isDigit(int c) => c >= 0x30 && c <= 0x39;
}

Map<String, dynamic> manualJsonParseObject(String src) {
  final v = _JsonParser(src).parse();
  if (v is! Map<String, dynamic>) {
    throw const FormatException('Root must be a JSON object');
  }
  return v;
}

String _jsonEscape(String s) {
  final buf = StringBuffer();
  for (final code in s.codeUnits) {
    switch (code) {
      case 0x22:
        buf.write(r'\"');
        break;
      case 0x5C:
        buf.write(r'\\');
        break;
      case 0x08:
        buf.write(r'\b');
        break;
      case 0x0C:
        buf.write(r'\f');
        break;
      case 0x0A:
        buf.write(r'\n');
        break;
      case 0x0D:
        buf.write(r'\r');
        break;
      case 0x09:
        buf.write(r'\t');
        break;
      default:
        if (code < 0x20) {
          buf.write('\\u${code.toRadixString(16).padLeft(4, '0')}');
        } else {
          buf.writeCharCode(code);
        }
    }
  }
  return buf.toString();
}

String manualJsonEncode(dynamic v, {bool indent = false, String pad = ''}) {
  if (v == null) return 'null';
  if (v is String) return '"${_jsonEscape(v)}"';
  if (v is num || v is bool) return v.toString();

  if (v is Map) {
    if (v.isEmpty) return '{}';
    final padIn = indent ? '$pad  ' : '';
    final sep = indent ? ',\n' : ',';
    final parts = <String>[];
    for (final e in v.entries) {
      final key = '"${_jsonEscape(e.key.toString())}"';
      final val = manualJsonEncode(e.value, indent: indent, pad: padIn);
      parts.add(indent ? '$padIn$key: $val' : '$key:$val');
    }
    final joined = parts.join(sep);
    return indent ? '{\n$joined\n$pad}' : '{$joined}';
  }

  if (v is List) {
    if (v.isEmpty) return '[]';
    final padIn = indent ? '$pad  ' : '';
    final sep = indent ? ',\n' : ',';
    final parts = <String>[];
    for (final e in v) {
      final val = manualJsonEncode(e, indent: indent, pad: padIn);
      parts.add(indent ? '$padIn$val' : val);
    }
    final joined = parts.join(sep);
    return indent ? '[\n$joined\n$pad]' : '[$joined]';
  }

  return '"${_jsonEscape(v.toString())}"';
}

Map<String, dynamic> mapOf(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> listOf(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

// ======================================================= notifications
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});
  @override
  ConsumerState<NotificationsPage> createState() => _NotifState();
}

class _NotifState extends ConsumerState<NotificationsPage> {
  final _list = GlobalKey<PagedListState>();

  static const _paletteGradients = <List<Color>>[
    [Color(0xFF14B8A6), Color(0xFF0E7C86)],
    [Color(0xFF818CF8), Color(0xFF4F46E5)],
    [Color(0xFFFBBF24), Color(0xFFF59E0B)],
    [Color(0xFFF87171), Color(0xFFDC2626)],
    [Color(0xFFA78BFA), Color(0xFF7C3AED)],
    [Color(0xFF4ADE80), Color(0xFF16A34A)],
    [Color(0xFF38BDF8), Color(0xFF0EA5E9)],
    [Color(0xFFF472B6), Color(0xFFEC4899)],
  ];

  (IconData, List<Color>, Color) _typeStyle(String? t) => switch (t) {
        'appointment' => (
            Icons.event_rounded,
            _paletteGradients[1],
            AppColors.indigo
          ),
        'prediction' => (
            Icons.document_scanner_rounded,
            _paletteGradients[0],
            AppColors.teal
          ),
        'review' => (
            Icons.fact_check_rounded,
            _paletteGradients[5],
            AppColors.low
          ),
        'prescription' => (
            Icons.medication_rounded,
            _paletteGradients[6],
            const Color(0xFF0EA5E9)
          ),
        'followup' => (
            Icons.alarm_rounded,
            _paletteGradients[2],
            AppColors.medium
          ),
        'message' => (
            Icons.chat_bubble_rounded,
            _paletteGradients[7],
            AppColors.rose
          ),
        'approval' => (
            Icons.verified_user_rounded,
            _paletteGradients[5],
            AppColors.low
          ),
        'unknown' => (
            Icons.help_center_rounded,
            _paletteGradients[4],
            AppColors.unknown
          ),
        _ => (
            Icons.notifications_rounded,
            _paletteGradients[0],
            AppColors.teal
          ),
      };

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      title: 'Notifications',
      subtitle: 'Real-time updates about your account',
      actions: [
        OutlinedButton.icon(
          icon: const Icon(Icons.done_all_rounded, size: 18),
          label: const Text('Mark all read'),
          onPressed: () async {
            await act(context, () => ref.dio.patch('/notifications/read-all'));
            ref.read(unreadProvider.notifier).refresh();
            _list.currentState?.reload();
          },
        ),
      ],
      child: PagedList(
        key: _list,
        path: '/notifications',
        emptyText: "You're all caught up",
        emptyIcon: Icons.notifications_off_outlined,
        itemBuilder: (c, n, reload) {
          final unread = n['isRead'] != true;
          final (icon, gradient, tone) = _typeStyle(n['type'] as String?);
          return AppCard(
            padding: const EdgeInsets.all(14),
            color: unread ? AppColors.teal.withOpacity(.06) : null,
            onTap: () async {
              if (unread) {
                await ref.dio.patch('/notifications/${n['_id']}/read');
                ref.read(unreadProvider.notifier).refresh();
                reload();
              }
              final link = n['link'] as String?;
              if (link != null && c.mounted) c.go(link);
            },
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      gradient[0].withOpacity(.24),
                      gradient[1].withOpacity(.1)
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tone.withOpacity(.14)),
                ),
                child: Icon(icon, color: tone, size: 21),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          n['title'] ?? '',
                          style: TextStyle(
                            fontWeight:
                                unread ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 14,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        timeAgo(n['createdAt']),
                        style: TextStyle(
                            color: Theme.of(c).hintColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500),
                      ),
                    ]),
                    const SizedBox(height: 3),
                    Text(
                      n['message'] ?? '',
                      style: TextStyle(
                          color: Theme.of(c).hintColor,
                          fontSize: 13,
                          height: 1.4),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (unread) ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: tone,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                  color: tone.withOpacity(.55), blurRadius: 6)
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Unread',
                          style: TextStyle(
                              fontSize: 10.5,
                              color: tone,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4),
                        ),
                      ]),
                    ],
                  ],
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

// ======================================================= profile
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => PageFrame(
        title: 'My Profile',
        subtitle: 'Manage your personal information and security',
        scroll: true,
        child: Fetch(
            path: '/auth/me',
            builder: (c, d, reload) => _ProfileBody(data: mapOf(d))),
      );
}

class _ProfileBody extends ConsumerStatefulWidget {
  final Map<String, dynamic> data;
  const _ProfileBody({required this.data});
  @override
  ConsumerState<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<_ProfileBody> {
  late final Map<String, dynamic> u = mapOf(widget.data['user']);
  late final name = TextEditingController(text: u['fullName']),
      phone = TextEditingController(text: u['phone']);
  final cur = TextEditingController(), nw = TextEditingController();
  late List<String> history = List<String>.from(u['medicalHistory'] ?? []),
      allergies = List<String>.from(u['allergies'] ?? []);
  late final bio = TextEditingController(
          text: widget.data['doctorProfile'] is Map
              ? widget.data['doctorProfile']['bio']
              : null),
      fee = TextEditingController(
          text: widget.data['doctorProfile'] is Map
              ? widget.data['doctorProfile']['consultationFee']?.toString()
              : null);
  final subject = TextEditingController(), message = TextEditingController();
  String? picUrl;
  bool busy = false;

  Future<void> _picture() async {
    final f = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 800);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    await act(context, () async {
      final r = await ref.dio.put('/profile/picture',
          data: FormData.fromMap(
              {'picture': MultipartFile.fromBytes(bytes, filename: f.name)}));
      ref.read(authProvider.notifier).updateUser(mapOf(r.data['user']));
      setState(() => picUrl = r.data['user']['profilePicture']);
    }, ok: 'Profile picture updated');
  }

  Future<void> _save() async {
    setState(() => busy = true);
    await act(context, () async {
      final r = await ref.dio.put('/profile', data: {
        'fullName': name.text.trim(),
        'phone': phone.text.trim(),
        if (u['role'] == 'patient') ...{
          'medicalHistory': history,
          'allergies': allergies
        },
      });
      ref.read(authProvider.notifier).updateUser(mapOf(r.data['user']));
    }, ok: 'Profile saved');
    if (mounted) setState(() => busy = false);
  }

  Future<void> _saveDoctor() async {
    await act(
        context,
        () => ref.dio.put('/profile/doctor', data: {
              'bio': bio.text.trim(),
              if (fee.text.trim().isNotEmpty)
                'consultationFee': num.tryParse(fee.text.trim()) ?? 0
            }),
        ok: 'Public profile saved');
  }

  Future<void> _sendReport() async {
    if (subject.text.trim().length < 3 || message.text.trim().length < 5) {
      snack(context, 'Please add a subject and a short description',
          error: true);
      return;
    }
    final ok = await act(
        context,
        () => ref.dio.post('/support/report', data: {
              'subject': subject.text.trim(),
              'message': message.text.trim()
            }),
        ok: 'Report sent to the administrators');
    if (ok) {
      subject.clear();
      message.clear();
    }
  }

  Future<void> _changePass() async {
    await act(context, () async {
      await ref.dio.put('/auth/change-password',
          data: {'currentPassword': cur.text, 'newPassword': nw.text});
      cur.clear();
      nw.clear();
    }, ok: 'Password changed');
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.data['doctorProfile'] == null
        ? null
        : mapOf(widget.data['doctorProfile']);
    final dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    return Column(children: [
      AppCard(
        child: Row(children: [
          Stack(children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient:
                    LinearGradient(colors: [AppColors.mint, AppColors.teal]),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.teal.withOpacity(.3), blurRadius: 18)
                ],
              ),
              child: Avatar(
                url: picUrl ?? u['profilePicture'],
                name: u['fullName'],
                radius: 42,
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: InkWell(
                onTap: _picture,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    gradient: AppColors.gradient,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Theme.of(context).cardColor, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.teal.withOpacity(.4), blurRadius: 8)
                    ],
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      size: 15, color: Colors.white),
                ),
              ),
            ),
          ]),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u['fullName'] ?? '',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800, letterSpacing: -0.3),
                ),
                const SizedBox(height: 2),
                Text(u['email'] ?? '',
                    style: TextStyle(
                        color: Theme.of(context).hintColor, fontSize: 13)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  Pill(cap(u['role']), AppColors.teal,
                      icon: Icons.badge_rounded),
                  StatusChip(u['approvalStatus']),
                ]),
              ],
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      TwoCol(
        left: Panel(
          title: 'Personal information',
          icon: Icons.person_rounded,
          child: Column(children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Full name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            const SizedBox(height: 14),
            _infoRow('Gender', cap(u['gender']), Icons.wc_rounded),
            _infoRow('Date of birth', fmtDate(u['dateOfBirth']),
                Icons.cake_outlined),
            if (doc != null) ...[
              const Divider(height: 24),
              _infoRow(
                  'License no.', doc['licenseNumber'], Icons.badge_outlined),
              _infoRow(
                  'Qualification', doc['qualification'], Icons.school_outlined),
              _infoRow('Experience', '${doc['experienceYears']} years',
                  Icons.work_outline),
              _infoRow('Specialization', doc['specialization'],
                  Icons.local_hospital_outlined),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: busy ? null : _save,
                icon: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded, size: 18),
                label: const Text('Save changes'),
              ),
            ),
          ]),
        ),
        right: Column(children: [
          if (u['role'] == 'patient') ...[
            Panel(
              title: 'Medical history',
              icon: Icons.history_edu_rounded,
              child: _ChipEditor(
                values: history,
                hint: 'e.g. Eczema in childhood',
                onChanged: (v) => setState(() => history = v),
              ),
            ),
            const SizedBox(height: 16),
            Panel(
              title: 'Allergies',
              icon: Icons.warning_amber_rounded,
              child: _ChipEditor(
                values: allergies,
                hint: 'e.g. Penicillin',
                onChanged: (v) => setState(() => allergies = v),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Panel(
            title: 'Change password',
            icon: Icons.lock_reset_rounded,
            child: Column(children: [
              TextField(
                controller: cur,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Current password'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nw,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'New password',
                    helperText:
                        'Min 8 chars with upper, lower case and a number'),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: _changePass,
                  child: const Text('Update password'),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          if (doc != null) ...[
            Panel(
              title: 'Public profile (shown to patients)',
              icon: Icons.badge_rounded,
              child: Column(children: [
                TextField(
                  controller: bio,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                      labelText: 'About you',
                      hintText:
                          'Areas of interest, languages, clinic details...'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: fee,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Consultation fee'),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: _saveDoctor,
                    child: const Text('Save public profile'),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          if (u['role'] != 'admin') ...[
            Panel(
              title: 'Report a problem / contact admin',
              icon: Icons.flag_rounded,
              child: Column(children: [
                TextField(
                  controller: subject,
                  decoration: const InputDecoration(labelText: 'Subject'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: message,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                      labelText:
                          'Describe the problem or the user you want to report'),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    onPressed: _sendReport,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Send to admins'),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          Panel(
            title: 'Appearance',
            icon: Icons.palette_rounded,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dark theme'),
              subtitle: Text(
                dark
                    ? 'Currently using the dark palette'
                    : 'Currently using the light palette',
                style:
                    TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
              ),
              value: dark,
              onChanged: (v) => ref.read(themeModeProvider.notifier).state =
                  v ? ThemeMode.dark : ThemeMode.light,
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _infoRow(String label, String? value, IconData icon) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(icon, size: 15, color: Theme.of(context).hintColor),
          const SizedBox(width: 10),
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).hintColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value ?? '—',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

class _ChipEditor extends StatefulWidget {
  final List<String> values;
  final String hint;
  final ValueChanged<List<String>> onChanged;
  const _ChipEditor(
      {required this.values, required this.hint, required this.onChanged});
  @override
  State<_ChipEditor> createState() => _ChipEditorState();
}

class _ChipEditorState extends State<_ChipEditor> {
  final _c = TextEditingController();
  void _add() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    widget.onChanged([...widget.values, t]);
    _c.clear();
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _c,
              decoration: InputDecoration(hintText: widget.hint, isDense: true),
              onSubmitted: (_) => _add(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
              onPressed: _add, icon: const Icon(Icons.add_rounded, size: 20)),
        ]),
        const SizedBox(height: 12),
        widget.values.isEmpty
            ? Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).hintColor.withOpacity(.05),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  Icon(Icons.inbox_outlined,
                      size: 16, color: Theme.of(context).hintColor),
                  const SizedBox(width: 8),
                  Text(
                    'None added yet',
                    style: TextStyle(
                        color: Theme.of(context).hintColor, fontSize: 12.5),
                  ),
                ]),
              )
            : Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in widget.values)
                  InputChip(
                    label: Text(v),
                    onDeleted: () =>
                        widget.onChanged([...widget.values]..remove(v)),
                  ),
              ]),
      ]);
}

// ======================================================= knowledge base
class KnowledgePage extends ConsumerStatefulWidget {
  const KnowledgePage({super.key});
  @override
  ConsumerState<KnowledgePage> createState() => _KnowledgeState();
}

class _KnowledgeState extends ConsumerState<KnowledgePage> {
  final _list = GlobalKey<PagedListState>();

  Future<void> _edit([Map<String, dynamic>? d]) async {
    final saved = await showDialog<bool>(
        context: context, builder: (_) => _DiseaseDialog(disease: d));
    if (saved == true) _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(authProvider).role == 'admin';
    return PageFrame(
      title: admin ? 'Disease Database' : 'Disease Knowledge Base',
      subtitle:
          'Searchable information: symptoms, causes, risk level, treatment and FAQs',
      actions: [
        if (admin)
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add disease'),
          ),
      ],
      child: PagedList(
        key: _list,
        path: '/diseases',
        searchable: true,
        searchHint: 'Search diseases, symptoms...',
        emptyText: 'No diseases found',
        emptyIcon: Icons.menu_book_rounded,
        itemBuilder: (c, raw, reload) {
          final d = mapOf(raw);
          List<String> l(String k) => List<String>.from(d[k] ?? []);
          final images = l('images');
          final risk = AppColors.risk(d['riskLevel']);
          return AppCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [risk.withOpacity(.22), risk.withOpacity(.06)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: risk.withOpacity(.18)),
                ),
                child: Icon(Icons.biotech_rounded, color: risk, size: 21),
              ),
              title: Text(
                d['name'] ?? '',
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    letterSpacing: -0.1),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RiskChip(d['riskLevel']),
                ),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((d['description'] ?? '').toString().isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(c).hintColor.withOpacity(.04),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      d['description'] ?? '',
                      style: const TextStyle(fontSize: 13, height: 1.55),
                    ),
                  ),
                if (images.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 90,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final i in images)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: NetImage(i, width: 90, height: 90),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                _block(c, 'Symptoms', l('symptoms'), Icons.sick_outlined,
                    AppColors.medium),
                _block(c, 'Possible causes', l('causes'),
                    Icons.science_outlined, AppColors.indigo),
                _block(c, 'General care advice', l('careAdvice'),
                    Icons.healing_rounded, AppColors.low),
                if ((d['treatmentInfo'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _sectionHeader(c, 'Treatment information',
                      Icons.medical_information_outlined, AppColors.teal),
                  const SizedBox(height: 6),
                  Text(d['treatmentInfo'],
                      style: const TextStyle(fontSize: 13, height: 1.55)),
                ],
                if (listOf(d['faqs']).isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _sectionHeader(
                      c, 'FAQs', Icons.help_outline_rounded, AppColors.unknown),
                  for (final f in listOf(d['faqs']))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.unknown.withOpacity(.04),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppColors.unknown.withOpacity(.08)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Q: ${f['question']}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: AppColors.unknown),
                            ),
                            const SizedBox(height: 4),
                            Text('A: ${f['answer']}',
                                style: const TextStyle(
                                    fontSize: 12.5, height: 1.5)),
                          ],
                        ),
                      ),
                    ),
                ],
                if (admin)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Row(children: [
                      OutlinedButton.icon(
                        onPressed: () => _edit(d),
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text('Edit'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.high),
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Delete'),
                        onPressed: () async {
                          if (await confirm(c, 'Delete ${d['name']}?') &&
                              c.mounted) {
                            await act(c,
                                () => ref.dio.delete('/diseases/${d['_id']}'),
                                ok: 'Deleted');
                            reload();
                          }
                        },
                      ),
                    ]),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionHeader(
          BuildContext c, String title, IconData icon, Color tone) =>
      Row(children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: tone.withOpacity(.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 13, color: tone),
        ),
        const SizedBox(width: 8),
        Text(title,
            style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]);

  Widget _block(BuildContext c, String title, List<String> items, IconData icon,
          Color tone) =>
      items.isEmpty
          ? const SizedBox()
          : Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHeader(c, title, icon, tone),
                    const SizedBox(height: 6),
                    for (final i in items)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 7, right: 8),
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                  color: tone, shape: BoxShape.circle),
                            ),
                            Expanded(
                                child: Text(i,
                                    style: const TextStyle(
                                        fontSize: 13, height: 1.5))),
                          ],
                        ),
                      ),
                  ]),
            );
}

Future<bool> confirm(BuildContext c, String msg,
        {String yes = 'Delete'}) async =>
    (await showDialog<bool>(
        context: c,
        builder: (_) => AlertDialog(
                title: Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.medium.withOpacity(.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.help_outline_rounded,
                        size: 20, color: AppColors.medium),
                  ),
                  const SizedBox(width: 12),
                  const Text('Please confirm'),
                ]),
                content: Text(msg),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true), child: Text(yes))
                ]))) ??
    false;

class _DiseaseDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic>? disease;
  const _DiseaseDialog({this.disease});
  @override
  ConsumerState<_DiseaseDialog> createState() => _DiseaseDialogState();
}

class _DiseaseDialogState extends ConsumerState<_DiseaseDialog> {
  late final Map<String, dynamic> d = widget.disease ?? <String, dynamic>{};
  String _join(String k) => List<String>.from(d[k] ?? []).join('\n');
  late final name = TextEditingController(text: d['name']),
      code = TextEditingController(text: d['modelClassCode']),
      desc = TextEditingController(text: d['description']),
      symptoms = TextEditingController(text: _join('symptoms')),
      causes = TextEditingController(text: _join('causes')),
      care = TextEditingController(text: _join('careAdvice')),
      treatment = TextEditingController(text: d['treatmentInfo']),
      images = TextEditingController(text: _join('images')),
      faqs = TextEditingController(
          text: listOf(d['faqs'])
              .map((f) => '${f['question']} :: ${f['answer']}')
              .join('\n'));
  late String risk = d['riskLevel'] ?? 'low';
  List<String> _lines(TextEditingController c) => c.text
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Future<void> _save() async {
    final body = {
      'name': name.text.trim(),
      'modelClassCode': code.text.trim(),
      'description': desc.text.trim(),
      'riskLevel': risk,
      'treatmentInfo': treatment.text.trim(),
      'symptoms': _lines(symptoms),
      'causes': _lines(causes),
      'careAdvice': _lines(care),
      'images': _lines(images),
      'faqs': _lines(faqs).where((l) => l.contains('::')).map((l) {
        final p = l.split('::');
        return {
          'question': p[0].trim(),
          'answer': p.sublist(1).join('::').trim()
        };
      }).toList(),
    };
    final ok = await act(
        context,
        () => widget.disease == null
            ? ref.dio.post('/diseases', data: body)
            : ref.dio.put('/diseases/${d['_id']}', data: body),
        ok: 'Saved');
    if (ok && mounted) Navigator.pop(context, true);
  }

  Widget _t(TextEditingController c, String l, {int lines = 1, String? hint}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
              controller: c,
              minLines: lines,
              maxLines: lines == 1 ? 1 : lines + 2,
              decoration: InputDecoration(labelText: l, helperText: hint)));

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Row(children: [
          Container(
              width: 3,
              height: 16,
              decoration: BoxDecoration(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Text(text,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 0.4)),
        ]),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient:
                  LinearGradient(colors: [AppColors.teal, AppColors.mint]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.biotech_rounded,
                size: 22, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Text(widget.disease == null ? 'Add disease' : 'Edit disease'),
        ]),
        content: SizedBox(
          width: 580,
          child: SingleChildScrollView(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _sectionLabel('Overview'),
              _t(name, 'Name'),
              _t(code, 'Model class code (links to the ML class)'),
              DropdownButtonFormField<String>(
                value: risk,
                decoration: const InputDecoration(labelText: 'Risk level'),
                items: const [
                  DropdownMenuItem(value: 'low', child: Text('Low')),
                  DropdownMenuItem(value: 'medium', child: Text('Medium')),
                  DropdownMenuItem(value: 'high', child: Text('High')),
                ],
                onChanged: (v) => setState(() => risk = v!),
              ),
              const SizedBox(height: 12),
              _t(desc, 'Description', lines: 3),
              _sectionLabel('Clinical details'),
              _t(symptoms, 'Symptoms', lines: 3, hint: 'One per line'),
              _t(causes, 'Causes', lines: 3, hint: 'One per line'),
              _t(care, 'General care advice', lines: 3, hint: 'One per line'),
              _t(treatment, 'Treatment information', lines: 2),
              _sectionLabel('Reference'),
              _t(faqs, 'FAQs',
                  lines: 3, hint: 'One per line:  question :: answer'),
              _t(images, 'Image URLs', lines: 2, hint: 'One per line'),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Save'),
          ),
        ],
      );
}

Future<Map<String, dynamic>?> showJsonEditor(
  BuildContext context,
  String title,
  Map<String, dynamic> initial,
) async {
  final c =
      TextEditingController(text: manualJsonEncode(initial, indent: true));
  String? err;
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient:
                  LinearGradient(colors: [AppColors.teal, AppColors.mint]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.data_object_rounded,
                size: 22, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title)),
        ]),
        content: SizedBox(
          width: 640,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (err != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.high.withOpacity(.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.high.withOpacity(.3)),
                ),
                child: Row(children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 16, color: AppColors.high),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(err!,
                          style: const TextStyle(
                              color: AppColors.high, fontSize: 12))),
                ]),
              ),
            TextField(
              controller: c,
              maxLines: 18,
              style: const TextStyle(
                  fontFamily: 'monospace', fontSize: 12.5, height: 1.55),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton.icon(
            onPressed: () {
              try {
                Navigator.pop(ctx, manualJsonParseObject(c.text));
              } on FormatException catch (e) {
                setS(() => err = 'Invalid JSON: ${e.message}');
              }
            },
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
