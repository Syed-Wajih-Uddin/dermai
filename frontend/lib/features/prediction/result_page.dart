import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/config.dart';
import '../../core/helpers.dart';
import '../../core/theme.dart';
import '../../shared/paged_list.dart';
import '../../shared/widgets.dart';

const _camGradient = LinearGradient(
  colors: [
    Color(0xFF000080),
    Color(0xFF0000FF),
    Color(0xFF00FFFF),
    Color(0xFF00FF00),
    Color(0xFFFFFF00),
    Color(0xFFFF7F00),
    Color(0xFFFF0000),
    Color(0xFF800000),
  ],
);

class ResultPage extends ConsumerStatefulWidget {
  final String id;
  const ResultPage({super.key, required this.id});
  @override
  ConsumerState<ResultPage> createState() => _ResultState();
}

class _ResultState extends ConsumerState<ResultPage> {
  String view = 'compare';
  final Map<String, String> aiText = {};
  String? aiBusy;

  static const patientTasks = {
    'explain': 'Simple explanation',
    'faq': 'FAQs',
    'terms': 'Medical terms',
    'lifestyle': 'Lifestyle tips',
    'precautions': 'Precautions',
  };
  static const doctorTasks = {
    'summary': 'Case summary',
    'notes': 'Clinical notes',
    'soap': 'SOAP notes',
    'differential': 'Differential suggestions',
    'report': 'Report draft',
  };

  Future<void> _assist(String task) async {
    setState(() => aiBusy = task);
    await act(context, () async {
      final r = await ref.dio
          .post('/predictions/${widget.id}/assist', data: {'task': task});
      aiText[task] = r.data['text'];
    });
    if (mounted) setState(() => aiBusy = null);
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).role ?? 'patient';
    final backPath = role == 'patient'
        ? '/patient/history'
        : role == 'doctor'
            ? '/doctor/reviews'
            : '/admin';
    final theme = Theme.of(context);

    return PageFrame(
      title: 'AI Analysis Result',
      scroll: true,
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.go(backPath),
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
          label: const Text('Back'),
        ),
      ],
      child: Fetch(
          path: '/predictions/${widget.id}',
          builder: (c, d, reload) {
            final p = asMap(d['data']);
            final disease = d['disease'] == null ? null : asMap(d['disease']);
            final review = d['review'] == null ? null : asMap(d['review']);
            final rx = asList(d['prescriptions']);
            final unknown = p['isUnknown'] == true;
            final risk = p['riskLevel'] as String?;
            final color = AppColors.risk(risk);
            final patient =
                p['patient'] is Map ? asMap(p['patient']) : <String, dynamic>{};
            final tasks = role == 'patient'
                ? patientTasks
                : role == 'doctor'
                    ? doctorTasks
                    : <String, String>{};
            final heat = p['gradcamUrl'] as String?;
            final confidence = ((p['confidence'] ?? 0) as num).toDouble();

            Widget framedImage(String label, String? path,
                {bool isHeat = false}) {
              return Column(children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: isHeat
                          ? const LinearGradient(colors: [
                              Color(0xFF00FF00),
                              Color(0xFFFFFF00),
                              Color(0xFFFF0000),
                            ])
                          : LinearGradient(colors: [
                              AppColors.teal.withOpacity(.4),
                              AppColors.tealDark.withOpacity(.2),
                            ]),
                      boxShadow: isHeat
                          ? [
                              BoxShadow(
                                color: const Color(0xFFFF0000).withOpacity(.15),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15.5),
                      child: Stack(fit: StackFit.expand, children: [
                        if (isHeat)
                          _GradCamComposite(
                            imageUrl: p['imageUrl'] as String?,
                            heatUrl: path,
                          )
                        else
                          NetImage(path, radius: 0),
                        if (isHeat)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(.75),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: Colors.white.withOpacity(.25)),
                              ),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.auto_awesome_rounded,
                                        size: 12, color: Colors.white),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${(confidence * 100).toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.2),
                                    ),
                                  ]),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isHeat ? const Color(0xFFFF7F00) : AppColors.teal,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (isHeat
                                  ? const Color(0xFFFF7F00)
                                  : AppColors.teal)
                              .withOpacity(.5),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                        color: theme.hintColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ]),
              ]);
            }

            final imageBody = AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey('$view${heat != null}'),
                child: (view == 'original' || heat == null)
                    ? framedImage('Original image', p['imageUrl'])
                    : view == 'heat'
                        ? framedImage('Grad-CAM attention heatmap', heat,
                            isHeat: true)
                        : AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: const LinearGradient(colors: [
                                  Color(0xFF00FF00),
                                  Color(0xFFFFFF00),
                                  Color(0xFFFF0000),
                                ]),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15.5),
                                child: CompareSlider(
                                  before: NetImage(p['imageUrl'], radius: 0),
                                  after: _GradCamComposite(
                                    imageUrl: p['imageUrl'] as String?,
                                    heatUrl: heat,
                                  ),
                                  beforeLabel: 'Original',
                                  afterLabel: 'Grad-CAM',
                                ),
                              ),
                            ),
                          ),
              ),
            );

            return Column(
                children: stagger([
              // ── Image + Prediction ─────────────────────────────────
              TwoCol(
                leftFlex: 6,
                rightFlex: 5,
                left: Panel(
                  title: 'Image & Explainable AI',
                  icon: Icons.visibility_rounded,
                  trailing: heat == null
                      ? null
                      : SegmentedButton<String>(
                          showSelectedIcon: false,
                          style: const ButtonStyle(
                              visualDensity: VisualDensity.compact),
                          segments: const [
                            ButtonSegment(
                                value: 'original',
                                label: Text('Original'),
                                icon: Icon(Icons.image_rounded, size: 15)),
                            ButtonSegment(
                                value: 'heat',
                                label: Text('Heatmap'),
                                icon: Icon(Icons.local_fire_department_rounded,
                                    size: 15)),
                            ButtonSegment(
                                value: 'compare',
                                label: Text('Compare'),
                                icon: Icon(Icons.compare_rounded, size: 15)),
                          ],
                          selected: {view},
                          onSelectionChanged: (s) =>
                              setState(() => view = s.first),
                        ),
                  child: Column(children: [
                    imageBody,
                    if (heat != null) ...[
                      const SizedBox(height: 16),
                      _GradCamLegend(),
                    ],
                  ]),
                ),
                right: Panel(
                  title: 'AI Prediction',
                  icon: Icons.biotech_rounded,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (p['highRiskAlert'] == true)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                AppColors.high.withOpacity(.15),
                                AppColors.high.withOpacity(.04),
                              ]),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: AppColors.high.withOpacity(.4)),
                              boxShadow: [
                                BoxShadow(
                                    color: AppColors.high.withOpacity(.15),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4))
                              ],
                            ),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const PulseDot(
                                      color: AppColors.high, size: 10),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: AppColors.high.withOpacity(.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                        Icons.warning_amber_rounded,
                                        color: AppColors.high,
                                        size: 16),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text('Safety Alert',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12.5,
                                                  color: AppColors.high)),
                                          const SizedBox(height: 4),
                                          Text(
                                            'The AI estimates a combined ${pct(p['malignantProbability'] as num?)} chance of a serious lesion type (melanoma or basal cell carcinoma). Please see a dermatologist soon, whatever the top prediction is.',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w500,
                                                fontSize: 12.5,
                                                height: 1.45),
                                          ),
                                        ]),
                                  ),
                                ]),
                          ),
                        if (unknown)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                AppColors.unknown.withOpacity(.16),
                                AppColors.unknown.withOpacity(.04),
                              ]),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: AppColors.unknown.withOpacity(.35)),
                            ),
                            child: const Row(children: [
                              Icon(Icons.help_outline_rounded,
                                  color: AppColors.unknown, size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Unknown case. Doctor review required.',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                      height: 1.4),
                                ),
                              ),
                            ]),
                          ),
                        if (p['demoModel'] == true)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                Colors.red.withOpacity(.12),
                                Colors.red.withOpacity(.03),
                              ]),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: Colors.red.withOpacity(.25)),
                            ),
                            child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.info_outline_rounded,
                                      color: Colors.red, size: 16),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'DEMO MODEL: this result is placeholder output, not a real prediction.',
                                      style: TextStyle(
                                          color: Colors.red,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                          height: 1.4),
                                    ),
                                  ),
                                ]),
                          ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                              color.withOpacity(.14),
                              color.withOpacity(.03),
                            ]),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: color.withOpacity(.22)),
                          ),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Predicted disease',
                                    style: TextStyle(
                                        color: theme.hintColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5)),
                                const SizedBox(height: 4),
                                Text(
                                  p['predictedDisease'] ?? '-',
                                  style:
                                      theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ]),
                        ),
                        const SizedBox(height: 16),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ConfidenceRing(value: confidence, color: color),
                              const SizedBox(width: 18),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    _labelWithIcon(theme, 'Risk level',
                                        Icons.shield_outlined),
                                    const SizedBox(height: 6),
                                    RiskChip(risk),
                                    const SizedBox(height: 12),
                                    _labelWithIcon(theme, 'Doctor review',
                                        Icons.fact_check_outlined),
                                    const SizedBox(height: 6),
                                    StatusChip(p['reviewStatus']),
                                  ])),
                            ]),
                        const SizedBox(height: 20),
                        Row(children: [
                          Icon(Icons.bar_chart_rounded,
                              size: 15, color: theme.hintColor),
                          const SizedBox(width: 6),
                          Text(
                              unknown
                                  ? 'Closest matches (low confidence)'
                                  : 'Other possibilities',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13)),
                        ]),
                        const SizedBox(height: 10),
                        for (final t in asList(p['topPredictions']))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(children: [
                              Expanded(
                                flex: 4,
                                child: Text(
                                  t['disease'] ?? '',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 5,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween<double>(
                                        begin: 0.0,
                                        end: ((t['confidence'] ?? 0) as num)
                                            .toDouble()),
                                    duration:
                                        const Duration(milliseconds: 1000),
                                    curve: Curves.easeOutCubic,
                                    builder: (_, v, __) => ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        minHeight: 8,
                                        value: v,
                                        color: color,
                                        backgroundColor: color.withOpacity(.12),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                    color: color.withOpacity(.12),
                                    borderRadius: BorderRadius.circular(5)),
                                child: Text(
                                  pct(t['confidence'] as num?),
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: color),
                                ),
                              ),
                            ]),
                          ),
                        if (p['modelVersion'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(children: [
                              Icon(Icons.memory_rounded,
                                  size: 12, color: theme.hintColor),
                              const SizedBox(width: 4),
                              Text('Model: ${p['modelVersion']}',
                                  style: TextStyle(
                                      color: theme.hintColor, fontSize: 11.5)),
                            ]),
                          ),
                      ]),
                ),
              ),
              const SizedBox(height: 16),

              if (review != null) ...[
                Panel(
                  title: role == 'patient'
                      ? "Your doctor's decision (final)"
                      : 'Doctor decision (final medical record)',
                  icon: Icons.verified_rounded,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                  colors: [AppColors.mint, AppColors.teal]),
                            ),
                            child: Avatar(
                                name: asMap(review['doctor'])['fullName'],
                                radius: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Dr. ${asMap(review['doctor'])['fullName']}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5),
                                  ),
                                  if (review['createdAt'] != null)
                                    Text(fmtDate(review['createdAt']),
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: theme.hintColor)),
                                ]),
                          ),
                          Pill(
                              cap(review['action']),
                              AppColors.status(review['action'] == 'rejected'
                                  ? 'rejected'
                                  : 'approved')),
                        ]),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.hintColor.withOpacity(.05),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(children: [
                            if (review['finalDiagnosis'] != null)
                              _infoRow(
                                  theme,
                                  'Diagnosis',
                                  review['finalDiagnosis'],
                                  Icons.biotech_rounded),
                            if ((review['labTest'] ?? '').toString().isNotEmpty)
                              _infoRow(theme, 'Lab test', review['labTest'],
                                  Icons.science_rounded),
                            if ((review['notes'] ?? '').toString().isNotEmpty)
                              _infoRow(theme, 'Notes', review['notes'],
                                  Icons.notes_rounded),
                            if (review['followUpDate'] != null)
                              _infoRow(
                                  theme,
                                  'Follow-up',
                                  fmtDate(review['followUpDate']),
                                  Icons.event_repeat_rounded),
                          ]),
                        ),
                      ]),
                ),
                const SizedBox(height: 16),
              ],

              if (rx.isNotEmpty) ...[
                Panel(
                  title: 'Prescriptions',
                  icon: Icons.medication_rounded,
                  child: Column(children: [
                    for (final r in rx)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                            AppColors.teal.withOpacity(.08),
                            AppColors.mint.withOpacity(.02),
                          ]),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.teal.withOpacity(.14)),
                        ),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                      color: AppColors.teal.withOpacity(.14),
                                      borderRadius: BorderRadius.circular(8)),
                                  child: const Icon(
                                      Icons.medication_liquid_rounded,
                                      size: 16,
                                      color: AppColors.teal),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Dr. ${asMap(r['doctor'])['fullName']}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13),
                                        ),
                                        Text(fmtDate(r['createdAt']),
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: theme.hintColor)),
                                      ]),
                                ),
                                FilledButton.tonalIcon(
                                    onPressed: () => openUrl(r['pdfUrl']),
                                    icon: const Icon(
                                        Icons.picture_as_pdf_rounded,
                                        size: 16),
                                    label: const Text('PDF')),
                              ]),
                              if (asList(r['medicines']).isNotEmpty) ...[
                                const SizedBox(height: 10),
                                const Divider(height: 1),
                                const SizedBox(height: 10),
                                for (final m in asList(r['medicines']))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            margin:
                                                const EdgeInsets.only(top: 6),
                                            width: 5,
                                            height: 5,
                                            decoration: const BoxDecoration(
                                                color: AppColors.teal,
                                                shape: BoxShape.circle),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${m['name']}  —  ${m['dosage']}, ${m['frequency']}, ${m['duration']}${(m['instructions'] ?? '').toString().isEmpty ? '' : '  (${m['instructions']})'}',
                                              style: const TextStyle(
                                                  fontSize: 12.5, height: 1.5),
                                            ),
                                          ),
                                        ]),
                                  ),
                              ],
                            ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 16),
              ],

              TwoCol(
                left: Column(children: [
                  Panel(
                    title: 'Why did the AI say this? (XAI)',
                    icon: Icons.psychology_alt_rounded,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [
                          AppColors.indigo.withOpacity(.08),
                          AppColors.unknown.withOpacity(.02),
                        ]),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.indigo.withOpacity(.12)),
                      ),
                      child: Text(
                        p['xaiExplanation'] ?? 'No explanation available.',
                        style: const TextStyle(height: 1.55, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    title: 'Reported symptoms',
                    icon: Icons.assignment_rounded,
                    child: Column(children: [
                      _infoRow(theme, 'Symptoms', p['symptoms'],
                          Icons.sick_outlined),
                      _infoRow(theme, 'Duration', p['duration'],
                          Icons.schedule_rounded),
                      _infoRow(theme, 'Body location', p['bodyLocation'],
                          Icons.accessibility_new_rounded),
                      _infoRow(
                          theme,
                          'Pain level',
                          p['painLevel'] == null
                              ? null
                              : '${p['painLevel']} / 10',
                          Icons.speed_rounded),
                      _infoRow(
                          theme,
                          'Itching',
                          p['itching'] == true ? 'Yes' : 'No',
                          Icons.healing_rounded),
                      _infoRow(theme, 'Previous history', p['previousHistory'],
                          Icons.history_rounded),
                    ]),
                  ),
                  if (role != 'patient' && patient.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Panel(
                      title: 'Patient information',
                      icon: Icons.person_rounded,
                      child: Column(children: [
                        _infoRow(theme, 'Name', patient['fullName'],
                            Icons.badge_outlined),
                        _infoRow(theme, 'Gender', cap(patient['gender']),
                            Icons.wc_rounded),
                        _infoRow(
                            theme,
                            'Age',
                            ageFrom(patient['dateOfBirth'])?.toString(),
                            Icons.cake_outlined),
                        _infoRow(
                            theme,
                            'Allergies',
                            List<String>.from(patient['allergies'] ?? [])
                                .join(', '),
                            Icons.warning_amber_rounded),
                        _infoRow(
                            theme,
                            'Medical history',
                            List<String>.from(patient['medicalHistory'] ?? [])
                                .join(', '),
                            Icons.history_edu_rounded),
                      ]),
                    ),
                  ],
                ]),
                right: Column(children: [
                  if (role != 'admin')
                    Panel(
                      title: role == 'patient'
                          ? 'AI assistant (Qwen)'
                          : 'AI assistant for clinicians (Qwen)',
                      icon: Icons.smart_toy_rounded,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (role == 'patient' &&
                                (p['qwenExplanation'] ?? '')
                                    .toString()
                                    .isNotEmpty &&
                                !aiText.containsKey('explain'))
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [
                                    AppColors.teal.withOpacity(.08),
                                    AppColors.indigo.withOpacity(.03),
                                  ]),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: AppColors.teal.withOpacity(.14)),
                                ),
                                child: MarkdownBody(
                                    data: p['qwenExplanation'],
                                    selectable: true),
                              ),
                            if (role == 'doctor')
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.info_outline_rounded,
                                          size: 14, color: theme.hintColor),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Draft text to edit. It never replaces your clinical judgement.',
                                          style: TextStyle(
                                              color: theme.hintColor,
                                              fontSize: 12.5,
                                              height: 1.4),
                                        ),
                                      ),
                                    ]),
                              ),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final e in tasks.entries)
                                ActionChip(
                                    avatar: aiBusy == e.key
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2))
                                        : const Icon(Icons.auto_awesome_rounded,
                                            size: 16),
                                    label: Text(e.value),
                                    onPressed: aiBusy == null
                                        ? () => _assist(e.key)
                                        : null),
                            ]),
                            for (final e in aiText.entries) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [
                                    AppColors.indigo.withOpacity(.08),
                                    AppColors.unknown.withOpacity(.02),
                                  ]),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: AppColors.indigo.withOpacity(.14)),
                                ),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                              color: AppColors.indigo
                                                  .withOpacity(.14),
                                              borderRadius:
                                                  BorderRadius.circular(6)),
                                          child: const Icon(
                                              Icons.auto_awesome_rounded,
                                              size: 13,
                                              color: AppColors.indigo),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(tasks[e.key] ?? e.key,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13)),
                                      ]),
                                      const SizedBox(height: 8),
                                      MarkdownBody(
                                          data: e.value, selectable: true),
                                    ]),
                              ),
                            ],
                            const SizedBox(height: 12),
                            const Disclaimer(),
                          ]),
                    ),
                  if (disease != null && !unknown) ...[
                    const SizedBox(height: 16),
                    Panel(
                      title: 'About ${disease['name']}',
                      icon: Icons.menu_book_rounded,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((disease['description'] ?? '')
                                .toString()
                                .isNotEmpty)
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.hintColor.withOpacity(.04),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(disease['description'] ?? '',
                                    style: const TextStyle(
                                        fontSize: 13, height: 1.55)),
                              ),
                            _list(theme, 'Possible causes', disease['causes'],
                                Icons.science_outlined, AppColors.indigo),
                            _list(theme, 'Symptoms', disease['symptoms'],
                                Icons.sick_outlined, AppColors.medium),
                            _list(
                                theme,
                                'General care advice',
                                disease['careAdvice'],
                                Icons.healing_rounded,
                                AppColors.low),
                            if ((disease['treatmentInfo'] ?? '')
                                .toString()
                                .isNotEmpty) ...[
                              const SizedBox(height: 14),
                              _sectionHeader(
                                  theme,
                                  'Treatment information',
                                  Icons.medical_information_outlined,
                                  AppColors.teal),
                              const SizedBox(height: 6),
                              Text(disease['treatmentInfo'],
                                  style: const TextStyle(
                                      fontSize: 13, height: 1.55)),
                            ],
                            if (asList(disease['faqs']).isNotEmpty) ...[
                              const SizedBox(height: 14),
                              _sectionHeader(
                                  theme,
                                  'FAQs',
                                  Icons.help_outline_rounded,
                                  AppColors.unknown),
                              for (final f in asList(disease['faqs']))
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.unknown.withOpacity(.04),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: AppColors.unknown
                                              .withOpacity(.08)),
                                    ),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Q: ${f['question']}',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: AppColors.unknown)),
                                          const SizedBox(height: 4),
                                          Text('A: ${f['answer']}',
                                              style: const TextStyle(
                                                  fontSize: 12.5, height: 1.5)),
                                        ]),
                                  ),
                                ),
                            ],
                          ]),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Panel(
                    title: 'Doctor recommendation',
                    icon: Icons.local_hospital_rounded,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                (risk == 'high'
                                        ? AppColors.high
                                        : risk == 'medium'
                                            ? AppColors.medium
                                            : AppColors.low)
                                    .withOpacity(.1),
                                (risk == 'high'
                                        ? AppColors.high
                                        : risk == 'medium'
                                            ? AppColors.medium
                                            : AppColors.low)
                                    .withOpacity(.02),
                              ]),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (risk == 'high'
                                        ? AppColors.high
                                        : risk == 'medium'
                                            ? AppColors.medium
                                            : AppColors.low)
                                    .withOpacity(.2),
                              ),
                            ),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    unknown
                                        ? Icons.help_outline_rounded
                                        : risk == 'high'
                                            ? Icons.warning_amber_rounded
                                            : risk == 'medium'
                                                ? Icons.info_outline_rounded
                                                : Icons
                                                    .check_circle_outline_rounded,
                                    color: unknown
                                        ? AppColors.unknown
                                        : risk == 'high'
                                            ? AppColors.high
                                            : risk == 'medium'
                                                ? AppColors.medium
                                                : AppColors.low,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      unknown
                                          ? 'The AI is not confident about this image. A dermatologist must review it before any conclusion is drawn.'
                                          : risk == 'high'
                                              ? 'This pattern can be associated with a serious condition. Please see a dermatologist as soon as possible.'
                                              : risk == 'medium'
                                                  ? 'Please arrange a dermatologist review in the coming weeks to confirm and plan follow-up.'
                                                  : 'This is usually low risk, but have it checked if it changes in size, colour or shape, or if it bleeds or hurts.',
                                      style: const TextStyle(
                                          fontSize: 13, height: 1.55),
                                    ),
                                  ),
                                ]),
                          ),
                          if (role == 'patient') ...[
                            const SizedBox(height: 14),
                            Wrap(spacing: 10, runSpacing: 10, children: [
                              FilledButton.icon(
                                  onPressed: () => c.go('/patient/doctors'),
                                  icon: const Icon(
                                      Icons.medical_services_rounded,
                                      size: 18),
                                  label: const Text('Book a dermatologist')),
                              OutlinedButton.icon(
                                  onPressed: () => act(c, () async {
                                        final r = await ref.dio.post(
                                            '/predictions/${widget.id}/report');
                                        await openUrl(r.data['url']);
                                      }, ok: 'Report ready'),
                                  icon: const Icon(Icons.picture_as_pdf_rounded,
                                      size: 18),
                                  label: const Text('Download report (PDF)')),
                            ]),
                          ],
                          if (role != 'patient')
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: OutlinedButton.icon(
                                  onPressed: () => act(c, () async {
                                        final r = await ref.dio.post(
                                            '/predictions/${widget.id}/report');
                                        await openUrl(r.data['url']);
                                      }, ok: 'Report ready'),
                                  icon: const Icon(Icons.picture_as_pdf_rounded,
                                      size: 18),
                                  label:
                                      const Text('Export case report (PDF)')),
                            ),
                        ]),
                  ),
                ]),
              ),

              if (role == 'doctor') ...[
                const SizedBox(height: 16),
                _ReviewForm(p: p, patient: patient, onDone: reload),
              ],
              const SizedBox(height: 16),
              const Disclaimer(),
              const SizedBox(height: 8),
            ], stepMs: 110));
          }),
    );
  }

  Widget _labelWithIcon(ThemeData theme, String label, IconData icon) =>
      Row(children: [
        Icon(icon, size: 13, color: theme.hintColor),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: 12,
                color: theme.hintColor,
                fontWeight: FontWeight.w600)),
      ]);

  Widget _infoRow(
          ThemeData theme, String label, dynamic value, IconData icon) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 14, color: theme.hintColor),
          const SizedBox(width: 10),
          SizedBox(
            width: 100,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: theme.hintColor,
                    fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(
              (value ?? '—').toString().trim().isEmpty ? '—' : value.toString(),
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.5),
            ),
          ),
        ]),
      );

  Widget _sectionHeader(
          ThemeData theme, String title, IconData icon, Color tone) =>
      Row(children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
              color: tone.withOpacity(.12),
              borderRadius: BorderRadius.circular(6)),
          child: Icon(icon, size: 13, color: tone),
        ),
        const SizedBox(width: 8),
        Text(title,
            style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]);

  Widget _list(
      ThemeData theme, String title, dynamic items, IconData icon, Color tone) {
    final l = List<String>.from(items ?? []);
    if (l.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionHeader(theme, title, icon, tone),
        const SizedBox(height: 6),
        for (final i in l)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                margin: const EdgeInsets.only(top: 7, right: 8),
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
              ),
              Expanded(
                  child: Text(i,
                      style: const TextStyle(fontSize: 13, height: 1.5))),
            ]),
          ),
      ]),
    );
  }
}

/// Composites the Grad-CAM heatmap over the original image.
/// Handles transparent PNGs (heat blobs only), opaque composites (photo+heat
/// baked in), and both relative (`/uploads/x.png`) and absolute (`http://…`) URLs.
class _GradCamComposite extends StatelessWidget {
  final String? imageUrl;
  final String? heatUrl;
  const _GradCamComposite({required this.imageUrl, required this.heatUrl});

  String? _resolve(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return Config.url(url);
  }

  @override
  Widget build(BuildContext context) {
    final img = _resolve(imageUrl);
    final heat = _resolve(heatUrl);

    if (heat == null) {
      return NetImage(imageUrl, radius: 0);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (img != null)
          Image.network(
            img,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => NetImage(imageUrl, radius: 0),
          )
        else
          NetImage(imageUrl, radius: 0),
        Image.network(
          heat,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Container(
              color: Colors.black.withOpacity(.05),
              alignment: Alignment.center,
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: progress.expectedTotalBytes != null
                      ? progress.cumulativeBytesLoaded /
                          progress.expectedTotalBytes!
                      : null,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _GradCamLegend extends StatelessWidget {
  const _GradCamLegend();

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hint.withOpacity(.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hint.withOpacity(.08)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.lightbulb_outline_rounded, size: 16, color: hint),
          const SizedBox(width: 8),
          const Text('Attention map',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.teal.withOpacity(.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text('Grad-CAM',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.teal,
                    letterSpacing: 0.3)),
          ),
        ]),
        const SizedBox(height: 10),
        Container(
          height: 12,
          decoration: BoxDecoration(
            gradient: _camGradient,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Text('Low attention',
              style: TextStyle(
                  fontSize: 10.5, color: hint, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text('High attention',
              style: TextStyle(
                  fontSize: 10.5, color: hint, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 10),
        Text(
          'Warm colours (yellow → red) mark the pixels the AI weighed most heavily when making this prediction. Cool colours (blue) had little influence. The white box highlights the model\'s primary focus region.',
          style: TextStyle(color: hint, fontSize: 11.5, height: 1.55),
        ),
      ]),
    );
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  final M p, patient;
  final VoidCallback onDone;
  const _ReviewForm(
      {required this.p, required this.patient, required this.onDone});
  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  static const actions = {
    'confirmed': (Icons.check_circle_rounded, 'Confirm AI diagnosis'),
    'modified': (Icons.edit_rounded, 'Modify diagnosis'),
    'rejected': (Icons.cancel_rounded, 'Reject AI prediction'),
    'request_image': (Icons.add_a_photo_rounded, 'Request another image'),
    'lab_test': (Icons.science_rounded, 'Recommend lab test'),
  };
  String action = 'confirmed';
  DateTime? followUp;
  bool busy = false;
  List<String> names = [];
  final diag = TextEditingController(),
      notes = TextEditingController(),
      lab = TextEditingController();

  @override
  void initState() {
    super.initState();
    ref.dio.get('/diseases', queryParameters: {'limit': 100}).then((r) {
      if (mounted)
        setState(() => names =
            asList(r.data['data']).map((e) => e['name'] as String).toList());
    }).catchError((_) {});
  }

  Future<void> _submit() async {
    setState(() => busy = true);
    final ok = await act(
        context,
        () => ref.dio.post('/predictions/${widget.p['_id']}/review', data: {
              'action': action,
              if (action == 'modified') 'finalDiagnosis': diag.text.trim(),
              'notes': notes.text.trim(),
              if (action == 'lab_test') 'labTest': lab.text.trim(),
              if (followUp != null) 'followUpDate': followUp!.toIso8601String(),
            }),
        ok: 'Decision saved and patient notified');
    if (mounted) setState(() => busy = false);
    if (ok) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final reviewed = widget.p['reviewStatus'] == 'reviewed';
    return Panel(
      title: 'Your review',
      icon: Icons.rate_review_rounded,
      trailing: Wrap(spacing: 8, children: [
        OutlinedButton.icon(
            onPressed: () async {
              if (await showDialog<bool>(
                      context: context,
                      builder: (_) =>
                          _RxDialog(predictionId: widget.p['_id'])) ==
                  true) widget.onDone();
            },
            icon: const Icon(Icons.medication_rounded, size: 18),
            label: const Text('Write prescription')),
        OutlinedButton.icon(
            onPressed: () async {
              try {
                final r = await ref.dio.post('/chat/rooms',
                    data: {'userId': widget.patient['_id']});
                if (mounted) context.go('/chat?room=${r.data['data']['_id']}');
              } catch (e) {
                if (mounted) snack(context, errMsg(e), error: true);
              }
            },
            icon: const Icon(Icons.chat_rounded, size: 18),
            label: const Text('Message patient')),
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (reviewed)
          Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: AppColors.low.withOpacity(.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.low.withOpacity(.2))),
              child: const Row(children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: AppColors.low),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'This case was already reviewed. A new submission adds a newer decision to the record.',
                      style: TextStyle(fontSize: 12.5, height: 1.4)),
                ),
              ])),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: AppColors.teal.withOpacity(.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.teal.withOpacity(.14))),
          child: Row(children: [
            const Icon(Icons.biotech_rounded, size: 16, color: AppColors.teal),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  'AI says: ${widget.p['predictedDisease']} (${pct(widget.p['confidence'] as num?)}). The final decision is yours.',
                  style: TextStyle(
                      color: Theme.of(context).hintColor, fontSize: 12.5)),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in actions.entries)
            ChoiceChip(
                avatar: Icon(e.value.$1, size: 18),
                label: Text(e.value.$2),
                selected: action == e.key,
                onSelected: (_) => setState(() => action = e.key))
        ]),
        const SizedBox(height: 14),
        if (action == 'modified')
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Autocomplete<String>(
                optionsBuilder: (v) => names.where(
                    (n) => n.toLowerCase().contains(v.text.toLowerCase())),
                onSelected: (s) => diag.text = s,
                fieldViewBuilder: (c, ctrl, focus, _) => TextField(
                    controller: ctrl,
                    focusNode: focus,
                    onChanged: (v) => diag.text = v,
                    decoration: const InputDecoration(
                        labelText: 'Correct diagnosis',
                        helperText:
                            'Pick from the knowledge base or type a new disease name',
                        prefixIcon: Icon(Icons.biotech_rounded))),
              )),
        if (action == 'lab_test')
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                  controller: lab,
                  decoration: const InputDecoration(
                      labelText:
                          'Laboratory test (e.g. skin biopsy, fungal culture)',
                      prefixIcon: Icon(Icons.science_rounded)))),
        TextField(
            controller: notes,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Medical notes')),
        const SizedBox(height: 12),
        Row(children: [
          OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now().add(const Duration(days: 14)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)));
                if (d != null) setState(() => followUp = d);
              },
              icon: const Icon(Icons.event_repeat_rounded, size: 18),
              label: Text(followUp == null
                  ? 'Schedule follow-up'
                  : 'Follow-up: ${fmtDate(followUp!.toIso8601String())}')),
          if (followUp != null)
            IconButton(
                onPressed: () => setState(() => followUp = null),
                icon: const Icon(Icons.close_rounded)),
          const Spacer(),
          FilledButton.icon(
              onPressed: busy ? null : _submit,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, size: 18),
              label: const Text('Submit decision')),
        ]),
      ]),
    );
  }
}

class _Med {
  final name = TextEditingController(),
      dosage = TextEditingController(),
      freq = TextEditingController(),
      duration = TextEditingController(),
      instr = TextEditingController();
  Map<String, dynamic> toJson() => {
        'name': name.text.trim(),
        'dosage': dosage.text.trim(),
        'frequency': freq.text.trim(),
        'duration': duration.text.trim(),
        'instructions': instr.text.trim()
      };
}

class _RxDialog extends ConsumerStatefulWidget {
  final String predictionId;
  const _RxDialog({required this.predictionId});
  @override
  ConsumerState<_RxDialog> createState() => _RxState();
}

class _RxState extends ConsumerState<_RxDialog> {
  final meds = [_Med()];
  final notes = TextEditingController();
  DateTime? followUp;

  Future<void> _save() async {
    final list = meds.map((m) => m.toJson()).toList();
    if (list.any((m) =>
        m['name'].isEmpty ||
        m['dosage'].isEmpty ||
        m['frequency'].isEmpty ||
        m['duration'].isEmpty)) {
      snack(context, 'Fill medicine, dosage, frequency and duration',
          error: true);
      return;
    }
    final ok = await act(
        context,
        () => ref.dio.post('/prescriptions', data: {
              'predictionId': widget.predictionId,
              'medicines': list,
              'notes': notes.text.trim(),
              if (followUp != null) 'followUpDate': followUp!.toIso8601String()
            }),
        ok: 'Prescription created (PDF ready)');
    if (ok && mounted) Navigator.pop(context, true);
  }

  Widget _f(TextEditingController c, String l, double w) => SizedBox(
      width: w,
      child: TextField(
          controller: c,
          decoration: InputDecoration(labelText: l, isDense: true)));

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
            child: const Icon(Icons.medication_rounded,
                size: 22, color: Colors.white),
          ),
          const SizedBox(width: 12),
          const Text('New prescription'),
        ]),
        content: SizedBox(
            width: 660,
            child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  for (int i = 0; i < meds.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [
                          AppColors.teal.withOpacity(.05),
                          AppColors.mint.withOpacity(.01)
                        ]),
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(children: [
                        Row(children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                                color: AppColors.teal.withOpacity(.14),
                                borderRadius: BorderRadius.circular(6)),
                            child: const Icon(Icons.medication_liquid_rounded,
                                size: 13, color: AppColors.teal),
                          ),
                          const SizedBox(width: 8),
                          Text('Medicine ${i + 1}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13)),
                          const Spacer(),
                          if (meds.length > 1)
                            IconButton(
                                onPressed: () =>
                                    setState(() => meds.removeAt(i)),
                                icon: const Icon(Icons.delete_outline,
                                    color: AppColors.high, size: 20)),
                        ]),
                        const SizedBox(height: 10),
                        Wrap(spacing: 10, runSpacing: 10, children: [
                          _f(meds[i].name, 'Medicine name', 280),
                          _f(meds[i].dosage, 'Dosage', 140),
                          _f(meds[i].freq, 'Frequency', 160),
                          _f(meds[i].duration, 'Duration', 140),
                          _f(meds[i].instr, 'Instructions', 420)
                        ]),
                      ]),
                    ),
                  TextButton.icon(
                      onPressed: () => setState(() => meds.add(_Med())),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add medicine')),
                  const SizedBox(height: 8),
                  TextField(
                      controller: notes,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Additional notes')),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                            context: context,
                            initialDate:
                                DateTime.now().add(const Duration(days: 14)),
                            firstDate: DateTime.now(),
                            lastDate:
                                DateTime.now().add(const Duration(days: 730)));
                        if (d != null) setState(() => followUp = d);
                      },
                      icon: const Icon(Icons.event_repeat_rounded, size: 18),
                      label: Text(followUp == null
                          ? 'Follow-up date'
                          : fmtDate(followUp!.toIso8601String()))),
                ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('Create prescription'))
        ],
      );
}
