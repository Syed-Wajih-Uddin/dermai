import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/helpers.dart';
import '../../core/theme.dart';
import '../../shared/paged_list.dart';
import '../../shared/widgets.dart';
import '../common/common_pages.dart' show confirm;

// ======================================================= export menu
class ExportMenu extends ConsumerWidget {
  final String source;
  final String label;
  const ExportMenu(this.source, {super.key, this.label = 'Export'});
  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
        tooltip: 'Export data',
        onSelected: (f) => act(context, () async {
          final r = await ref.dio
              .get('/export/$source', queryParameters: {'format': f});
          await openUrl(r.data['url']);
        }, ok: 'Export ready'),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'pdf',
            child: ListTile(
              leading:
                  Icon(Icons.picture_as_pdf_rounded, color: AppColors.high),
              title: Text('PDF'),
              dense: true,
            ),
          ),
          PopupMenuItem(
            value: 'xlsx',
            child: ListTile(
              leading: Icon(Icons.table_view_rounded, color: AppColors.low),
              title: Text('Excel (.xlsx)'),
              dense: true,
            ),
          ),
          PopupMenuItem(
            value: 'csv',
            child: ListTile(
              leading: Icon(Icons.description_rounded, color: AppColors.indigo),
              title: Text('CSV'),
              dense: true,
            ),
          ),
        ],
        child: IgnorePointer(
          child: OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(label),
          ),
        ),
      );
}

// ======================================================= shared metric widgets
class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final card = Theme.of(context).cardColor;
    final numeric = int.tryParse(value);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withOpacity(.14)),
            boxShadow: [
              BoxShadow(
                  color: color.withOpacity(.06),
                  blurRadius: 22,
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Stack(children: [
            Positioned(
              top: -30,
              right: -30,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                      colors: [color.withOpacity(.16), Colors.transparent]),
                ),
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color.withOpacity(.22), color.withOpacity(.06)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const Spacer(),
                if (onTap != null)
                  Icon(Icons.arrow_outward_rounded,
                      size: 16, color: hint.withOpacity(.45)),
              ]),
              const SizedBox(height: 16),
              if (numeric != null)
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: numeric),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => Text(
                    '$v',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                      letterSpacing: -1,
                      height: 1,
                    ),
                  ),
                )
              else
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 26,
                    letterSpacing: -0.8,
                    height: 1,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                    fontSize: 12.5, color: hint, fontWeight: FontWeight.w500),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  final List<Widget> children;
  const _MetricGrid({required this.children});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final cols = width < 560 ? 2 : (width < 900 ? 4 : 4);
      const spacing = 14.0;
      final itemWidth = (width - spacing * (cols - 1)) / cols;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final child in children)
            SizedBox(width: itemWidth, child: child),
        ],
      );
    });
  }
}

// ======================================================= dashboard
class PatientDashboard extends ConsumerWidget {
  const PatientDashboard({super.key});
  static const tips = [
    (
      Icons.wb_sunny_rounded,
      'Use broad-spectrum SPF 30+ sunscreen daily and reapply every 2 hours outdoors.',
      AppColors.medium
    ),
    (
      Icons.search_rounded,
      'Check your skin monthly using the ABCDE rule: Asymmetry, Border, Colour, Diameter, Evolving.',
      AppColors.teal
    ),
    (
      Icons.water_drop_rounded,
      'Keep skin moisturised and avoid very hot showers to protect the skin barrier.',
      Color(0xFF0EA5E9)
    ),
    (
      Icons.camera_alt_rounded,
      'Take clear, well-lit close-up photos of any lesion to track changes over time.',
      AppColors.indigo
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user!;
    return Fetch(
        path: '/dashboard',
        builder: (c, d, reload) {
          final appts = asList(d['appointments']),
              preds = asList(d['predictions']),
              notifs = asList(d['notifications']),
              reports = asList(d['reports']);
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: StaggerView(children: [
              GradientBanner(
                title: 'Hello, ${firstName(user['fullName'])}',
                subtitle:
                    'Worried about a spot or mole? Get an instant AI check, then let a dermatologist confirm.',
                icon: Icons.waving_hand_rounded,
                actions: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.tealDark,
                    ),
                    onPressed: () => context.go('/patient/scan'),
                    icon: const Icon(Icons.document_scanner_rounded, size: 18),
                    label: const Text('Start AI skin scan'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                    ),
                    onPressed: () => context.go('/patient/doctors'),
                    icon: const Icon(Icons.medical_services_rounded, size: 18),
                    label: const Text('Find a doctor'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _MetricGrid(children: [
                _MetricCard(
                  title: 'Upcoming appointments',
                  value: '${appts.length}',
                  icon: Icons.event_available_rounded,
                  color: AppColors.teal,
                  onTap: () => context.go('/patient/appointments'),
                ),
                _MetricCard(
                  title: 'Recent predictions',
                  value: '${preds.length}',
                  icon: Icons.document_scanner_rounded,
                  color: AppColors.indigo,
                  onTap: () => context.go('/patient/history'),
                ),
                _MetricCard(
                  title: 'Reports generated',
                  value: '${d['reportsCount'] ?? 0}',
                  icon: Icons.description_rounded,
                  color: AppColors.medium,
                ),
                _MetricCard(
                  title: 'Unread messages',
                  value: '${d['unreadMessages'] ?? 0}',
                  icon: Icons.chat_bubble_rounded,
                  color: AppColors.low,
                  onTap: () => context.go('/chat'),
                ),
              ]),
              const SizedBox(height: 20),
              TwoCol(
                left: Column(children: [
                  Panel(
                    title: 'Upcoming appointments',
                    icon: Icons.event_rounded,
                    trailing: TextButton.icon(
                      onPressed: () => context.go('/patient/appointments'),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('View all'),
                    ),
                    child: appts.isEmpty
                        ? const EmptyState('No upcoming appointments',
                            icon: Icons.event_busy_rounded)
                        : Column(children: [
                            for (final a in appts)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: ApptTile(a)),
                          ]),
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    title: 'Recent predictions',
                    icon: Icons.biotech_rounded,
                    trailing: TextButton.icon(
                      onPressed: () => context.go('/patient/history'),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('View all'),
                    ),
                    child: preds.isEmpty
                        ? const EmptyState(
                            'No scans yet. Try your first AI skin scan.',
                            icon: Icons.document_scanner_outlined)
                        : Column(children: [
                            for (final p in preds)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: PredTile(p)),
                          ]),
                  ),
                ]),
                right: Column(children: [
                  Panel(
                    title: 'Notifications',
                    icon: Icons.notifications_rounded,
                    trailing: TextButton.icon(
                      onPressed: () => context.go('/notifications'),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('View all'),
                    ),
                    child: notifs.isEmpty
                        ? const EmptyState('No notifications',
                            icon: Icons.notifications_off_outlined)
                        : Column(children: [
                            for (final n in notifs)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        margin: const EdgeInsets.only(top: 6),
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: AppColors.teal,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                                color: AppColors.teal
                                                    .withOpacity(.5),
                                                blurRadius: 6)
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(children: [
                                                Expanded(
                                                  child: Text(
                                                    n['title'] ?? '',
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 13),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Text(
                                                  timeAgo(n['createdAt']),
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: Theme.of(c)
                                                          .hintColor),
                                                ),
                                              ]),
                                              const SizedBox(height: 2),
                                              Text(
                                                n['message'] ?? '',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        Theme.of(c).hintColor,
                                                    height: 1.4),
                                              ),
                                            ]),
                                      ),
                                    ]),
                              ),
                          ]),
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    title: 'My reports',
                    icon: Icons.description_rounded,
                    child: reports.isEmpty
                        ? const EmptyState(
                            'No reports yet. Open a result and tap "Download report".',
                            icon: Icons.description_outlined)
                        : Column(children: [
                            for (final r in reports)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: AppColors.high.withOpacity(.1),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: const Icon(
                                        Icons.picture_as_pdf_rounded,
                                        color: AppColors.high,
                                        size: 18),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r['title'] ?? 'Report',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12.5),
                                          ),
                                          Text(
                                            fmtDate(r['createdAt']),
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Theme.of(c).hintColor),
                                          ),
                                        ]),
                                  ),
                                  IconButton(
                                    tooltip: 'Download',
                                    icon: const Icon(Icons.download_rounded,
                                        size: 20),
                                    onPressed: () => openUrl(r['fileUrl']),
                                  ),
                                ]),
                              ),
                          ]),
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    title: 'Health tips',
                    icon: Icons.tips_and_updates_rounded,
                    child: Column(children: [
                      for (final t in tips)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        t.$3.withOpacity(.18),
                                        t.$3.withOpacity(.04)
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(t.$1, color: t.$3, size: 17),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    t.$2,
                                    style: const TextStyle(
                                        fontSize: 12.5, height: 1.5),
                                  ),
                                ),
                              ]),
                        ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              const Disclaimer(),
            ]),
          );
        });
  }
}

// ======================================================= AI scan
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({super.key});
  @override
  ConsumerState<ScanPage> createState() => _ScanState();
}

class _ScanState extends ConsumerState<ScanPage> {
  XFile? file;
  Uint8List? bytes;
  bool busy = false;
  final symptoms = TextEditingController(), history = TextEditingController();
  String duration = '1-4 weeks', location = 'Arm';
  double pain = 0;
  bool itching = false;
  static const durations = [
    'Less than a week',
    '1-4 weeks',
    '1-6 months',
    '6-12 months',
    'More than a year'
  ];
  static const locations = [
    'Face',
    'Scalp',
    'Neck',
    'Chest',
    'Back',
    'Abdomen',
    'Arm',
    'Hand',
    'Leg',
    'Foot',
    'Other'
  ];

  Future<void> _pick(ImageSource s) async {
    final f = await ImagePicker()
        .pickImage(source: s, maxWidth: 1600, imageQuality: 92);
    if (f != null) {
      final b = await f.readAsBytes();
      setState(() {
        file = f;
        bytes = b;
      });
    }
  }

  Future<void> _submit() async {
    if (bytes == null) {
      snack(context, 'Please select a skin image first', error: true);
      return;
    }
    setState(() => busy = true);
    try {
      final r = await ref.dio.post('/predictions',
          data: FormData.fromMap({
            'image': MultipartFile.fromBytes(bytes!, filename: file!.name),
            'symptoms': symptoms.text.trim(),
            'duration': duration,
            'bodyLocation': location,
            'painLevel': pain.round().toString(),
            'itching': itching.toString(),
            'previousHistory': history.text.trim(),
          }));
      if (mounted) context.go('/prediction/${r.data['data']['_id']}');
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      PageFrame(
        title: 'AI Skin Scan',
        subtitle: 'Upload a clear photo and tell us about your symptoms',
        scroll: true,
        child: Column(children: [
          TwoCol(
            leftFlex: 5,
            rightFlex: 6,
            left: Panel(
              title: '1. Skin image',
              icon: Icons.photo_camera_rounded,
              child: Column(children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.teal.withOpacity(.08),
                          AppColors.mint.withOpacity(.03)
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.teal.withOpacity(.35), width: 1.5),
                    ),
                    child: bytes == null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [
                                      AppColors.teal,
                                      AppColors.mint
                                    ]),
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [
                                      BoxShadow(
                                          color:
                                              AppColors.teal.withOpacity(.35),
                                          blurRadius: 20)
                                    ],
                                  ),
                                  child: const Icon(Icons.cloud_upload_rounded,
                                      size: 34, color: Colors.white),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                    'Choose a photo of the affected area',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5)),
                                const SizedBox(height: 4),
                                Text('JPG, PNG or WEBP, max 5 MB',
                                    style: TextStyle(
                                        color: Theme.of(context).hintColor,
                                        fontSize: 12)),
                              ])
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.memory(bytes!, fit: BoxFit.cover),
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 18),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded, size: 18),
                      label: const Text('Camera'),
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      AppColors.indigo.withOpacity(.1),
                      AppColors.indigo.withOpacity(.03)
                    ]),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: AppColors.indigo.withOpacity(.15)),
                  ),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.lightbulb_outline_rounded,
                            size: 16, color: AppColors.indigo),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Tips: good natural light, close-up and in focus, no filters, include a coin or ruler for scale if possible.',
                            style: TextStyle(fontSize: 12, height: 1.5),
                          ),
                        ),
                      ]),
                ),
              ]),
            ),
            right: Panel(
              title: '2. Symptoms & history',
              icon: Icons.assignment_rounded,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: symptoms,
                      minLines: 3,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Describe your symptoms',
                        hintText: 'Colour changes, bleeding, growth, ...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: duration,
                          decoration:
                              const InputDecoration(labelText: 'Duration'),
                          items: [
                            for (final d in durations)
                              DropdownMenuItem(value: d, child: Text(d))
                          ],
                          onChanged: (v) => setState(() => duration = v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: location,
                          decoration:
                              const InputDecoration(labelText: 'Body location'),
                          items: [
                            for (final d in locations)
                              DropdownMenuItem(value: d, child: Text(d))
                          ],
                          onChanged: (v) => setState(() => location = v!),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    Row(children: [
                      const Icon(Icons.speed_rounded, size: 16),
                      const SizedBox(width: 8),
                      Text('Pain level: ${pain.round()} / 10',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                    ]),
                    Slider(
                      value: pain,
                      min: 0,
                      max: 10,
                      divisions: 10,
                      label: '${pain.round()}',
                      onChanged: (v) => setState(() => pain = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Itching',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                      subtitle: const Text('Is the area itchy?',
                          style: TextStyle(fontSize: 12)),
                      value: itching,
                      onChanged: (v) => setState(() => itching = v),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: history,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Previous medical history (optional)',
                        hintText:
                            'Skin conditions, family history of skin cancer, ...',
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: busy ? null : AppColors.gradient,
                          color: busy ? Theme.of(context).disabledColor : null,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: busy
                              ? null
                              : [
                                  BoxShadow(
                                      color: AppColors.teal.withOpacity(.35),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6))
                                ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: busy ? null : _submit,
                            child: Center(
                              child: busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                          Icon(Icons.auto_awesome_rounded,
                                              color: Colors.white, size: 18),
                                          SizedBox(width: 8),
                                          Text('Analyze with AI',
                                              style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                  letterSpacing: 0.2)),
                                        ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
            ),
          ),
          const SizedBox(height: 14),
          const Disclaimer(),
        ]),
      ),
      if (busy && bytes != null)
        Positioned.fill(child: _ScanningOverlay(bytes: bytes!)),
    ]);
  }
}

class _ScanningOverlay extends StatefulWidget {
  final Uint8List bytes;
  const _ScanningOverlay({required this.bytes});
  @override
  State<_ScanningOverlay> createState() => _ScanningOverlayState();
}

class _ScanningOverlayState extends State<_ScanningOverlay> {
  static const steps = [
    (Icons.image_search_rounded, 'Validating and preprocessing the image'),
    (Icons.memory_rounded, 'Running EfficientNetB0 inference'),
    (Icons.visibility_rounded, 'Generating the Grad-CAM attention map'),
    (Icons.smart_toy_rounded, 'Writing a plain-language explanation'),
  ];
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 2400), (_) {
      if (mounted) setState(() => _i = (_i + 1) % steps.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _corner(Alignment alignment) {
    const size = 22.0;
    const thickness = 2.5;
    final color = AppColors.mint;
    final top = alignment.y < 0;
    final left = alignment.x < 0;
    return Align(
      alignment: alignment,
      child: Container(
        width: size + 6,
        height: size + 6,
        padding: const EdgeInsets.all(3),
        child: Stack(children: [
          Positioned(
            top: top ? 0 : null,
            bottom: top ? null : 0,
            left: left ? 0 : null,
            right: left ? null : 0,
            child: Container(
              width: size,
              height: thickness,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Positioned(
            top: top ? 0 : null,
            bottom: top ? null : 0,
            left: left ? 0 : null,
            right: left ? null : 0,
            child: Container(
              width: thickness,
              height: size,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(2)),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withOpacity(.78),
        child: Center(
          child: FadeSlideIn(
            child: AppCard(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                          colors: [AppColors.teal, AppColors.mint]),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.teal.withOpacity(.45),
                            blurRadius: 24,
                            spreadRadius: 2)
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: SizedBox(
                        width: 300,
                        height: 300,
                        child: Stack(fit: StackFit.expand, children: [
                          Image.memory(widget.bytes, fit: BoxFit.cover),
                          const ScanOverlay(),
                          _corner(Alignment.topLeft),
                          _corner(Alignment.topRight),
                          _corner(Alignment.bottomLeft),
                          _corner(Alignment.bottomRight),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int j = 0; j < steps.length; j++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: j == _i ? 22 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: j == _i
                                ? AppColors.teal
                                : AppColors.teal.withOpacity(.22),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (w, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0, .4), end: Offset.zero)
                            .animate(a),
                        child: w,
                      ),
                    ),
                    child: Row(
                      key: ValueKey(_i),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                                colors: [AppColors.teal, AppColors.mint]),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                  color: AppColors.teal.withOpacity(.35),
                                  blurRadius: 10)
                            ],
                          ),
                          child:
                              Icon(steps[_i].$1, color: Colors.white, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            steps[_i].$2,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: const LinearProgressIndicator(minHeight: 6),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

// ======================================================= history
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'My Results',
        subtitle: 'All your AI predictions and doctor reviews',
        actions: [
          const ExportMenu('predictions'),
          FilledButton.icon(
            onPressed: () => context.go('/patient/scan'),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New scan'),
          ),
        ],
        child: PagedList(
          path: '/predictions',
          emptyText: 'No predictions yet',
          emptyIcon: Icons.document_scanner_outlined,
          itemBuilder: (c, p, r) => PredTile(p),
        ),
      );
}

// ======================================================= doctors search + booking
class DoctorsPage extends ConsumerWidget {
  const DoctorsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => PageFrame(
        title: 'Find a Dermatologist',
        subtitle: 'Browse verified doctors and book an appointment',
        child: PagedList(
          path: '/doctors',
          searchable: true,
          searchHint: 'Search doctors by name',
          emptyText: 'No doctors found',
          emptyIcon: Icons.person_search_rounded,
          itemBuilder: (c, d, r) {
            final p = d['profile'] == null
                ? <String, dynamic>{}
                : asMap(d['profile']);
            return AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Stack(children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                                colors: [AppColors.mint, AppColors.teal]),
                          ),
                          child: Avatar(
                              url: d['profilePicture'],
                              name: d['fullName'],
                              radius: 32),
                        ),
                        if (d['isOnline'] == true)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: AppColors.low,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Theme.of(c).cardColor, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                      color: AppColors.low.withOpacity(.5),
                                      blurRadius: 6)
                                ],
                              ),
                            ),
                          ),
                      ]),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: Text(
                                    'Dr. ${d['fullName']}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        letterSpacing: -0.2),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.verified_rounded,
                                    color: AppColors.teal, size: 18),
                                if (d['isOnline'] == true) ...[
                                  const SizedBox(width: 8),
                                  const Pill('Online', AppColors.low),
                                ],
                              ]),
                              const SizedBox(height: 3),
                              Text(
                                p['specialization'] ?? 'Dermatologist',
                                style: const TextStyle(
                                    color: AppColors.teal,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${p['qualification'] ?? ''}  •  ${p['experienceYears'] ?? 0} yrs experience',
                                style: TextStyle(
                                    color: Theme.of(c).hintColor, fontSize: 12),
                              ),
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => showDialog(
                              context: c,
                              builder: (_) => BookDialog(doctor: d)),
                          icon: const Icon(Icons.event_rounded, size: 18),
                          label: const Text('Book'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => showDialog(
                              context: c,
                              builder: (_) => DoctorProfileDialog(doctor: d)),
                          icon: const Icon(Icons.badge_outlined, size: 18),
                          label: const Text('Profile'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              final r = await ref.dio.post('/chat/rooms',
                                  data: {'userId': d['_id']});
                              if (c.mounted)
                                c.go('/chat?room=${r.data['data']['_id']}');
                            } catch (e) {
                              if (c.mounted) snack(c, errMsg(e), error: true);
                            }
                          },
                          icon: const Icon(Icons.chat_bubble_outline, size: 18),
                          label: const Text('Message'),
                        ),
                      ),
                    ]),
                  ]),
            );
          },
        ),
      );
}

class SlotPicker extends StatelessWidget {
  final String doctorId;
  final String? selected;
  final ValueChanged<String> onPick;
  const SlotPicker(
      {super.key,
      required this.doctorId,
      required this.selected,
      required this.onPick});
  @override
  Widget build(BuildContext context) => Fetch(
        path: '/doctors/$doctorId/slots',
        builder: (c, d, reload) {
          final slots = asList(d['data']);
          if (slots.isEmpty) {
            return const EmptyState('This doctor has no free slots right now',
                icon: Icons.event_busy_rounded);
          }
          final byDay = <String, List<M>>{};
          for (final s in slots) {
            byDay.putIfAbsent(fmtDay(s['date']), () => []).add(s);
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in byDay.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: Row(children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: AppColors.teal.withOpacity(.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.event_rounded,
                            size: 13, color: AppColors.teal),
                      ),
                      const SizedBox(width: 8),
                      Text(e.key,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  ),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in e.value)
                      ChoiceChip(
                        label: Text('${s['startTime']} - ${s['endTime']}'),
                        selected: selected == s['_id'],
                        onSelected: (_) => onPick(s['_id']),
                      ),
                  ]),
                ],
              ]);
        },
      );
}

class BookDialog extends ConsumerStatefulWidget {
  final M doctor;
  const BookDialog({super.key, required this.doctor});
  @override
  ConsumerState<BookDialog> createState() => _BookState();
}

class _BookState extends ConsumerState<BookDialog> {
  String? slot, prediction;
  final reason = TextEditingController();
  List<M> preds = [];

  @override
  void initState() {
    super.initState();
    ref.dio.get('/predictions', queryParameters: {'limit': 20}).then((r) {
      if (mounted) setState(() => preds = asList(r.data['data']));
    }).catchError((_) {});
  }

  Future<void> _book() async {
    if (slot == null) {
      snack(context, 'Select a time slot', error: true);
      return;
    }
    final ok = await act(
      context,
      () => ref.dio.post('/appointments', data: {
        'slotId': slot,
        'reason': reason.text.trim(),
        if (prediction != null) 'predictionId': prediction,
      }),
      ok: 'Appointment requested. The doctor will confirm soon.',
    );
    if (ok && mounted) {
      Navigator.pop(context);
      context.go('/patient/appointments');
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.doctor;
    final p = doctor['profile'] == null
        ? <String, dynamic>{}
        : asMap(doctor['profile']);
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      title: Row(children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [AppColors.mint, AppColors.teal]),
          ),
          child: Avatar(
              url: doctor['profilePicture'],
              name: doctor['fullName'],
              radius: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Book appointment',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.teal)),
            Text(
              'Dr. ${doctor['fullName']}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              p['specialization'] ?? 'Dermatologist',
              style:
                  TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
            ),
          ]),
        ),
      ]),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 8),
            const Text('Choose a slot',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            SlotPicker(
                doctorId: doctor['_id'],
                selected: slot,
                onPick: (s) => setState(() => slot = s)),
            const SizedBox(height: 16),
            if (preds.isNotEmpty)
              DropdownButtonFormField<String>(
                value: prediction,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Attach an AI result (optional)'),
                items: [
                  for (final p in preds)
                    DropdownMenuItem(
                      value: p['_id'] as String,
                      child: Text(
                          '${p['predictedDisease']} - ${fmtDate(p['createdAt'])}',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => prediction = v),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Reason for visit'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton.icon(
          onPressed: _book,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Request appointment'),
        ),
      ],
    );
  }
}

// ======================================================= appointments
class AppointmentsPage extends ConsumerStatefulWidget {
  const AppointmentsPage({super.key});
  @override
  ConsumerState<AppointmentsPage> createState() => _ApptState();
}

class _ApptState extends ConsumerState<AppointmentsPage> {
  Future<void> _status(M a, String status, VoidCallback reload,
      {String? slotId}) async {
    await act(
      context,
      () => ref.dio.patch('/appointments/${a['_id']}/status', data: {
        'status': status,
        if (slotId != null) 'newSlotId': slotId,
      }),
      ok: 'Appointment $status',
    );
    reload();
  }

  Future<void> _reschedule(M a, VoidCallback reload) async {
    final doctorId = asMap(a['doctor'])['_id'] as String;
    String? chosen;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  AppColors.indigo.withOpacity(.18),
                  AppColors.indigo.withOpacity(.05)
                ]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.update_rounded,
                  size: 18, color: AppColors.indigo),
            ),
            const SizedBox(width: 12),
            const Text('Reschedule appointment'),
          ]),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: SlotPicker(
                  doctorId: doctorId,
                  selected: chosen,
                  onPick: (s) => setS(() => chosen = s)),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: chosen == null ? null : () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) await _status(a, 'rescheduled', reload, slotId: chosen);
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).role;
    final isDoctor = role == 'doctor';
    return PageFrame(
      title: 'Appointments',
      subtitle: isDoctor
          ? 'Review and manage patient requests'
          : 'Your booked consultations',
      actions: [
        const ExportMenu('appointments'),
        if (!isDoctor)
          FilledButton.icon(
            onPressed: () => context.go('/patient/doctors'),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Book'),
          ),
      ],
      child: PagedList(
        path: '/appointments',
        filters: const [
          'pending',
          'accepted',
          'rescheduled',
          'completed',
          'rejected',
          'cancelled'
        ],
        emptyText: 'No appointments found',
        emptyIcon: Icons.event_busy_rounded,
        itemBuilder: (c, a, reload) {
          final s = a['status'] as String;
          final open = ['pending', 'accepted', 'rescheduled'].contains(s);
          return ApptTile(a, showPatient: isDoctor, actions: [
            if (isDoctor && ['pending', 'rescheduled'].contains(s)) ...[
              FilledButton.icon(
                onPressed: () => _status(a, 'accepted', reload),
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Accept'),
              ),
              OutlinedButton.icon(
                style:
                    OutlinedButton.styleFrom(foregroundColor: AppColors.high),
                onPressed: () => _status(a, 'rejected', reload),
                icon: const Icon(Icons.close_rounded, size: 16),
                label: const Text('Reject'),
              ),
            ],
            if (isDoctor && s == 'accepted')
              FilledButton.tonalIcon(
                onPressed: () => _status(a, 'completed', reload),
                icon: const Icon(Icons.task_alt_rounded, size: 16),
                label: const Text('Mark completed'),
              ),
            if (isDoctor && a['prediction'] != null)
              OutlinedButton.icon(
                onPressed: () => c.go('/prediction/${a['prediction']}'),
                icon: const Icon(Icons.biotech_rounded, size: 16),
                label: const Text('View AI case'),
              ),
            if (open)
              OutlinedButton.icon(
                onPressed: () => _reschedule(a, reload),
                icon: const Icon(Icons.update_rounded, size: 16),
                label: const Text('Reschedule'),
              ),
            if (!isDoctor && open)
              OutlinedButton.icon(
                style:
                    OutlinedButton.styleFrom(foregroundColor: AppColors.high),
                onPressed: () async {
                  if (await confirm(c, 'Cancel this appointment?',
                      yes: 'Cancel appointment')) {
                    _status(a, 'cancelled', reload);
                  }
                },
                icon: const Icon(Icons.cancel_outlined, size: 16),
                label: const Text('Cancel'),
              ),
          ]);
        },
      ),
    );
  }
}

// ======================================================= doctor profile
class DoctorProfileDialog extends StatelessWidget {
  final M doctor;
  const DoctorProfileDialog({super.key, required this.doctor});

  @override
  Widget build(BuildContext context) {
    final p = doctor['profile'] == null
        ? <String, dynamic>{}
        : asMap(doctor['profile']);
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient:
                      LinearGradient(colors: [AppColors.mint, AppColors.teal]),
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.teal.withOpacity(.3), blurRadius: 14)
                  ],
                ),
                child: Avatar(
                    url: doctor['profilePicture'],
                    name: doctor['fullName'],
                    radius: 38),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dr. ${doctor['fullName']}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800, letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p['specialization'] ?? 'Dermatologist',
                        style: const TextStyle(
                            color: AppColors.teal,
                            fontWeight: FontWeight.w700,
                            fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        const Pill('Admin verified', AppColors.low,
                            icon: Icons.verified_rounded),
                        if (doctor['isOnline'] == true)
                          const Pill('Online now', AppColors.low),
                      ]),
                    ]),
              ),
            ]),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).hintColor.withOpacity(.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(children: [
                _infoRow(context, 'Qualification', p['qualification'],
                    Icons.school_outlined),
                _infoRow(context, 'Experience',
                    '${p['experienceYears'] ?? '-'} years', Icons.work_outline),
                _infoRow(context, 'Licence no.', p['licenseNumber'],
                    Icons.badge_outlined),
                _infoRow(
                  context,
                  'Consultation fee',
                  p['consultationFee'] == null
                      ? 'Not specified'
                      : '${p['consultationFee']}',
                  Icons.payments_outlined,
                ),
              ]),
            ),
            if ((p['bio'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: AppColors.teal.withOpacity(.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(Icons.person_outline_rounded,
                      size: 13, color: AppColors.teal),
                ),
                const SizedBox(width: 8),
                const Text('About',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
              const SizedBox(height: 6),
              Text(p['bio'],
                  style: const TextStyle(fontSize: 13, height: 1.55)),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.teal.withOpacity(.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.event_rounded,
                    size: 13, color: AppColors.teal),
              ),
              const SizedBox(width: 8),
              const Text('Upcoming availability',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
            const SizedBox(height: 4),
            SlotPicker(doctorId: doctor['_id'], selected: null, onPick: (_) {}),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
        FilledButton.icon(
          onPressed: () {
            Navigator.pop(context);
            showDialog(
                context: context, builder: (_) => BookDialog(doctor: doctor));
          },
          icon: const Icon(Icons.event_rounded, size: 18),
          label: const Text('Book appointment'),
        ),
      ],
    );
  }

  Widget _infoRow(
          BuildContext context, String label, dynamic value, IconData icon) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 14, color: Theme.of(context).hintColor),
          const SizedBox(width: 8),
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).hintColor,
                  fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value?.toString() ?? '—',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}
