import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/helpers.dart';
import '../../core/theme.dart';
import '../../shared/paged_list.dart';
import '../../shared/widgets.dart';
import '../common/common_pages.dart' show confirm;

// ======================================================= dashboard
class DoctorDashboard extends ConsumerWidget {
  const DoctorDashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user!;
    return Fetch(
        path: '/dashboard',
        builder: (c, d, reload) {
          final today = asList(d['todayAppointments']),
              pending = asList(d['pendingList']),
              notifs = asList(d['notifications']);
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: StaggerView(children: [
              GradientBanner(
                title: 'Good day, Dr. ${firstName(user['fullName'])}',
                icon: Icons.medical_services_rounded,
                subtitle:
                    '${d['pendingReviews'] ?? 0} AI case(s) are waiting for your review. AI assists, you decide.',
                actions: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.tealDark,
                    ),
                    onPressed: () => context.go('/doctor/reviews'),
                    icon: const Icon(Icons.fact_check_rounded),
                    label: const Text('Review AI cases'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              StatGrid(maxCols: 5, children: [
                StatCard(
                  title: "Today's appointments",
                  value: '${today.length}',
                  icon: Icons.today_rounded,
                  onTap: () => context.go('/doctor/appointments'),
                ),
                StatCard(
                  title: 'Pending AI reviews',
                  value: '${d['pendingReviews'] ?? 0}',
                  icon: Icons.pending_actions_rounded,
                  color: AppColors.medium,
                  onTap: () => context.go('/doctor/reviews'),
                ),
                StatCard(
                  title: 'Patients',
                  value: '${d['patients'] ?? 0}',
                  icon: Icons.groups_rounded,
                  color: AppColors.indigo,
                ),
                StatCard(
                  title: 'Completed cases',
                  value: '${d['completedCases'] ?? 0}',
                  icon: Icons.task_alt_rounded,
                  color: AppColors.low,
                ),
                StatCard(
                  title: 'Unread messages',
                  value: '${d['unreadMessages'] ?? 0}',
                  icon: Icons.chat_bubble_rounded,
                  color: AppColors.unknown,
                  onTap: () => context.go('/chat'),
                ),
              ]),
              const SizedBox(height: 20),
              TwoCol(
                left: Panel(
                  title: "Today's appointments",
                  icon: Icons.event_rounded,
                  child: today.isEmpty
                      ? const EmptyState('No appointments today',
                          icon: Icons.event_available_rounded)
                      : Column(children: [
                          for (final a in today)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: ApptTile(a, showPatient: true),
                            ),
                        ]),
                ),
                right: Column(children: [
                  Panel(
                    title: 'Pending AI reviews',
                    icon: Icons.fact_check_rounded,
                    trailing: TextButton(
                      onPressed: () => context.go('/doctor/reviews'),
                      child: const Text('View all'),
                    ),
                    child: pending.isEmpty
                        ? const EmptyState('All caught up',
                            icon: Icons.done_all_rounded)
                        : Column(children: [
                            for (final p in pending)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: PredTile(p, showPatient: true),
                              ),
                          ]),
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    title: 'Notifications',
                    icon: Icons.notifications_rounded,
                    trailing: TextButton(
                      onPressed: () => context.go('/notifications'),
                      child: const Text('View all'),
                    ),
                    child: notifs.isEmpty
                        ? const EmptyState('No notifications')
                        : Column(children: [
                            for (final n in notifs)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: const Icon(Icons.circle,
                                    size: 9, color: AppColors.teal),
                                title: Text(n['title'] ?? ''),
                                subtitle: Text(n['message'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                trailing: Text(timeAgo(n['createdAt']),
                                    style: const TextStyle(fontSize: 11)),
                              ),
                          ]),
                  ),
                ]),
              ),
            ]),
          );
        });
  }
}

// ======================================================= AI review queue
class ReviewsPage extends StatelessWidget {
  const ReviewsPage({super.key});
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'AI Review Queue',
        subtitle:
            'Confirm, modify or reject AI predictions. Your decision becomes the final record.',
        actions: const [ExportBtn()],
        child: PagedList(
          path: '/predictions',
          filters: const ['pending', 'reviewed'],
          filterKey: 'reviewStatus',
          initialFilter: 'pending',
          emptyText: 'No cases in this list',
          emptyIcon: Icons.fact_check_outlined,
          itemBuilder: (c, p, r) => PredTile(p, showPatient: true),
        ),
      );
}

class ExportBtn extends ConsumerWidget {
  const ExportBtn({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => OutlinedButton.icon(
        onPressed: () => act(context, () async {
          final r = await ref.dio
              .get('/export/predictions', queryParameters: {'format': 'xlsx'});
          await openUrl(r.data['url']);
        }, ok: 'Export ready'),
        icon: const Icon(Icons.download_rounded),
        label: const Text('Export Excel'),
      );
}

// ======================================================= availability slots
class SlotsPage extends ConsumerStatefulWidget {
  const SlotsPage({super.key});
  @override
  ConsumerState<SlotsPage> createState() => _SlotsState();
}

class _SlotsState extends ConsumerState<SlotsPage> {
  final _list = GlobalKey<PagedListState>();
  DateTime? date;
  TimeOfDay start = const TimeOfDay(hour: 10, minute: 0),
      end = const TimeOfDay(hour: 10, minute: 30);

  String _t(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _add() async {
    if (date == null) {
      snack(context, 'Pick a date first', error: true);
      return;
    }
    final d =
        '${date!.year}-${date!.month.toString().padLeft(2, '0')}-${date!.day.toString().padLeft(2, '0')}';
    final ok = await act(
        context,
        () => ref.dio.post('/slots',
            data: {'date': d, 'startTime': _t(start), 'endTime': _t(end)}),
        ok: 'Slot added');
    if (ok) _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'My Availability',
        subtitle: 'Create time slots that patients can book',
        child: Column(children: [
          AppCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now().add(const Duration(days: 1)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (d != null) setState(() => date = d);
                  },
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: Text(date == null
                      ? 'Pick date'
                      : fmtDay(DateTime(date!.year, date!.month, date!.day)
                          .toIso8601String())),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(
                        context: context, initialTime: start);
                    if (t != null) setState(() => start = t);
                  },
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text('From ${_t(start)}'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(
                        context: context, initialTime: end);
                    if (t != null) setState(() => end = t);
                  },
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text('To ${_t(end)}'),
                ),
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: const Text('Add slot'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: PagedList(
              key: _list,
              path: '/slots/mine',
              limit: 15,
              emptyText: 'No upcoming slots. Add your availability above.',
              emptyIcon: Icons.event_busy_rounded,
              itemBuilder: (c, s, reload) => AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  const Icon(Icons.access_time_filled_rounded,
                      color: AppColors.teal),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${fmtDay(s['date'])}   •   ${s['startTime']} - ${s['endTime']}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  s['isBooked'] == true
                      ? const Pill('Booked', AppColors.medium)
                      : const Pill('Free', AppColors.low),
                  if (s['isBooked'] != true)
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        if (await confirm(c, 'Delete this slot?')) {
                          await act(
                              c, () => ref.dio.delete('/slots/${s['_id']}'));
                          reload();
                        }
                      },
                    ),
                ]),
              ),
            ),
          ),
        ]),
      );
}

// ======================================================= unknown disease queue (doctor contributes, admin verifies)
class UnknownPage extends ConsumerWidget {
  const UnknownPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).role;
    return PageFrame(
      title: 'Unknown Disease Queue',
      subtitle: role == 'admin'
          ? 'Verify doctor-proposed diseases. Approved cases join the knowledge base and next training dataset.'
          : 'Low-confidence cases. Propose a new disease with reference images and notes.',
      child: PagedList(
        path: '/unknown',
        filters: const ['pending', 'approved', 'modified', 'rejected'],
        filterKey: 'status',
        initialFilter: 'pending',
        emptyText: 'No cases in this list',
        emptyIcon: Icons.help_center_outlined,
        itemBuilder: (c, u, reload) {
          final pd = u['proposedDisease'] is Map
              ? asMap(u['proposedDisease'])
              : <String, dynamic>{};
          final pred = u['prediction'] is Map
              ? asMap(u['prediction'])
              : <String, dynamic>{};
          final top = u['aiOutput'] is List ? asList(u['aiOutput']) : <M>[];
          return AppCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NetImage(u['imageUrl'], width: 110, height: 110),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Text('Unknown case',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(width: 10),
                      StatusChip(u['status']),
                      const Spacer(),
                      Text(timeAgo(u['createdAt']),
                          style: TextStyle(
                              color: Theme.of(c).hintColor, fontSize: 12)),
                    ]),
                    const SizedBox(height: 6),
                    KV('Symptoms', u['symptoms']),
                    KV(
                        'AI output',
                        top.isEmpty
                            ? '-'
                            : top
                                .map((t) =>
                                    '${t['name']} ${pct(t['confidence'] as num?)}')
                                .join(', ')),
                    KV('Doctor comments', u['doctorComments']),
                    if (pd['name'] != null)
                      KV('Proposed disease',
                          '${pd['name']}${(pd['description'] ?? '').toString().isEmpty ? '' : ' - ${pd['description']}'}'),
                    if (List.from(pd['referenceImages'] ?? []).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          children: [
                            for (final i
                                in List<String>.from(pd['referenceImages']))
                              NetImage(i, width: 48, height: 48, radius: 8),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (pred['_id'] != null)
                        OutlinedButton.icon(
                          onPressed: () => c.go('/prediction/${pred['_id']}'),
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Open case'),
                        ),
                      if (role == 'doctor' && u['status'] == 'pending')
                        FilledButton.icon(
                          onPressed: () async {
                            if (await showDialog<bool>(
                                    context: c,
                                    builder: (_) => _ContributeDialog(
                                        caseId: u['_id'], existing: pd)) ==
                                true) reload();
                          },
                          icon: const Icon(Icons.add_circle_outline_rounded),
                          label: Text(pd['name'] == null
                              ? 'Contribute new disease'
                              : 'Edit proposal'),
                        ),
                      if (role == 'admin' && u['status'] == 'pending') ...[
                        FilledButton.icon(
                          onPressed: () async {
                            if (await showDialog<bool>(
                                    context: c,
                                    builder: (_) =>
                                        _VerifyDialog(caseData: u)) ==
                                true) reload();
                          },
                          icon: const Icon(Icons.rule_rounded),
                          label: const Text('Review / verify'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red),
                          onPressed: () async {
                            await act(
                                c,
                                () => ref.dio.patch(
                                    '/unknown/${u['_id']}/verify',
                                    data: {'status': 'rejected'}),
                                ok: 'Rejected');
                            reload();
                          },
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Reject'),
                        ),
                      ],
                    ]),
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

class _ContributeDialog extends ConsumerStatefulWidget {
  final String caseId;
  final M existing;
  const _ContributeDialog({required this.caseId, required this.existing});
  @override
  ConsumerState<_ContributeDialog> createState() => _ContributeState();
}

class _ContributeState extends ConsumerState<_ContributeDialog> {
  late final name = TextEditingController(text: widget.existing['name']),
      desc = TextEditingController(text: widget.existing['description']),
      notes = TextEditingController(text: widget.existing['notes']),
      comments = TextEditingController(text: widget.existing['comments']);
  List<PlatformFile> files = [];

  Future<void> _pick() async {
    final r = await FilePicker.platform
        .pickFiles(type: FileType.image, allowMultiple: true, withData: true);
    if (r != null) setState(() => files = r.files.take(3).toList());
  }

  Future<void> _save() async {
    if (name.text.trim().length < 2) {
      snack(context, 'Disease name is required', error: true);
      return;
    }
    final ok = await act(
        context,
        () => ref.dio.patch('/unknown/${widget.caseId}/contribute',
            data: FormData.fromMap({
              'name': name.text.trim(),
              'description': desc.text.trim(),
              'notes': notes.text.trim(),
              'comments': comments.text.trim(),
              'referenceImages': [
                for (final f in files)
                  if (f.bytes != null)
                    MultipartFile.fromBytes(f.bytes!, filename: f.name),
              ],
            })),
        ok: 'Submitted for admin verification');
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Contribute a new disease'),
        content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
                child: Column(children: [
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Disease name')),
              const SizedBox(height: 12),
              TextField(
                  controller: desc,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 12),
              TextField(
                  controller: notes,
                  minLines: 2,
                  maxLines: 4,
                  decoration:
                      const InputDecoration(labelText: 'Medical notes')),
              const SizedBox(height: 12),
              TextField(
                  controller: comments,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Comments on this case')),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _pick,
                  icon: const Icon(Icons.add_photo_alternate_rounded),
                  label: Text(files.isEmpty
                      ? 'Add reference images (max 3)'
                      : '${files.length} image(s) selected'),
                ),
              ),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(onPressed: _save, child: const Text('Submit')),
        ],
      );
}

class _VerifyDialog extends ConsumerStatefulWidget {
  final M caseData;
  const _VerifyDialog({required this.caseData});
  @override
  ConsumerState<_VerifyDialog> createState() => _VerifyState();
}

class _VerifyState extends ConsumerState<_VerifyDialog> {
  late final pd = widget.caseData['proposedDisease'] is Map
      ? asMap(widget.caseData['proposedDisease'])
      : <String, dynamic>{};
  late final name = TextEditingController(text: pd['name']),
      desc = TextEditingController(text: pd['description']);
  String risk = 'medium';

  Future<void> _go(String status) async {
    final ok = await act(
        context,
        () => ref.dio.patch('/unknown/${widget.caseData['_id']}/verify', data: {
              'status': status,
              'name': name.text.trim(),
              'description': desc.text.trim(),
              'riskLevel': risk,
            }),
        ok: status == 'rejected'
            ? 'Rejected'
            : 'Approved: added to knowledge base and training dataset');
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Verify proposed disease'),
        content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
                child: Column(children: [
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Disease name')),
              const SizedBox(height: 12),
              TextField(
                  controller: desc,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 12),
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
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          OutlinedButton(
              onPressed: () => _go('rejected'), child: const Text('Reject')),
          OutlinedButton(
              onPressed: () => _go('modified'),
              child: const Text('Approve with changes')),
          FilledButton(
              onPressed: () => _go('approved'), child: const Text('Approve')),
        ],
      );
}
