import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'config.dart';

typedef M = Map<String, dynamic>;
M asMap(dynamic x) => Map<String, dynamic>.from((x ?? {}) as Map);
List<M> asList(dynamic x) => ((x ?? []) as List).map((e) => asMap(e)).toList();

DateTime? _parse(String? s) => s == null ? null : DateTime.tryParse(s);
/// Slot/appointment dates are stored at UTC midnight: format in UTC so the day never shifts.
String fmtDay(String? iso) { final d = _parse(iso); return d == null ? '-' : DateFormat('EEE, d MMM y').format(d.toUtc()); }
String fmtDate(String? iso) { final d = _parse(iso); return d == null ? '-' : DateFormat('d MMM y').format(d.toLocal()); }
String fmtDateTime(String? iso) { final d = _parse(iso); return d == null ? '-' : DateFormat('d MMM y, HH:mm').format(d.toLocal()); }
String fmtTime(String? iso) { final d = _parse(iso); return d == null ? '' : DateFormat('HH:mm').format(d.toLocal()); }
String timeAgo(String? iso) {
  final d = _parse(iso)?.toLocal();
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return fmtDate(iso);
}
int? ageFrom(String? dob) {
  final d = _parse(dob);
  if (d == null) return null;
  final n = DateTime.now();
  return n.year - d.year - ((n.month < d.month || (n.month == d.month && n.day < d.day)) ? 1 : 0);
}
String pct(num? v) => v == null ? '-' : '${(v * 100).toStringAsFixed(1)}%';
String cap(String? s) => (s == null || s.isEmpty) ? '' : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');
String firstName(String? n) => (n ?? '').trim().split(' ').first;
String initials(String? n) {
  final parts = (n ?? '?').trim().split(RegExp(r'\s+'));
  return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
}

Future<void> openUrl(String? path) async {
  if (path == null || path.isEmpty) return;
  await launchUrl(Uri.parse(Config.url(path)), mode: LaunchMode.externalApplication);
}

void snack(BuildContext c, String msg, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? Colors.red.shade700 : null));
}

/// Runs an API action, shows success/error snackbars. Returns true on success.
Future<bool> act(BuildContext context, Future<void> Function() fn, {String? ok}) async {
  try {
    await fn();
    if (ok != null && context.mounted) snack(context, ok);
    return true;
  } catch (e) {
    if (context.mounted) snack(context, errMsg(e), error: true);
    return false;
  }
}
