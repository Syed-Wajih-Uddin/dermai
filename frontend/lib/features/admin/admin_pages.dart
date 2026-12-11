import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api.dart';
import '../../core/helpers.dart';
import '../../core/theme.dart';
import '../../shared/paged_list.dart';
import '../../shared/widgets.dart';
import '../common/common_pages.dart' show confirm;
import '../patient/patient_pages.dart' show ExportMenu;

const _palette = [
  AppColors.teal,
  AppColors.indigo,
  AppColors.medium,
  AppColors.high,
  AppColors.unknown,
  AppColors.low,
  Color(0xFF0EA5E9),
  Color(0xFFEC4899),
];

const _paletteGradients = <List<Color>>[
  [Color(0xFF14B8A6), Color(0xFF0E7C86)],
  [Color(0xFF818CF8), Color(0xFF4F46E5)],
  [Color(0xFFFBBF24), Color(0xFFF59E0B)],
  [Color(0xFFF87171), Color(0xFFDC2626)],
  [Color(0xFFA78BFA), Color(0xFF7C3AED)],
  [Color(0xFF4ADE80), Color(0xFF16A34A)],
  [Color(0xFF38BDF8), Color(0xFF0EA5E9)],
  [Color(0xFFF472B6), Color(0xFFEC4899)],
];

class _JsonParser {
  final String src;
  int pos = 0;
  _JsonParser(this.src);

  dynamic parse() {
    _ws();
    final v = _value();
    _ws();
    if (pos != src.length)
      throw FormatException('Unexpected trailing characters at $pos');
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
    if (!src.startsWith(s, pos)) throw FormatException('Expected "$s" at $pos');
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
      if (pos >= src.length || src[pos] != '"')
        throw FormatException('Expected string key at $pos');
      final k = _string();
      _ws();
      if (pos >= src.length || src[pos] != ':')
        throw FormatException('Expected ":" at $pos');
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
  if (v is! Map<String, dynamic>)
    throw const FormatException('Root must be a JSON object');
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

Future<Map<String, dynamic>?> showManualJsonEditor(
  BuildContext context,
  String title, [
  Map<String, dynamic> initial = const {},
]) {
  final controller =
      TextEditingController(text: manualJsonEncode(initial, indent: true));
  String? error;
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: _paletteGradients[0]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.data_object_rounded,
                size: 20, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title)),
        ]),
        content: SizedBox(
          width: 620,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (error != null)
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
                      child: Text(error!,
                          style: const TextStyle(
                              color: AppColors.high, fontSize: 12))),
                ]),
              ),
            TextField(
              controller: controller,
              minLines: 12,
              maxLines: 20,
              style: const TextStyle(
                  fontFamily: 'monospace', fontSize: 12.5, height: 1.55),
              decoration: const InputDecoration(hintText: '{ "key": "value" }'),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton.icon(
            onPressed: () {
              try {
                Navigator.pop(c, manualJsonParseObject(controller.text));
              } on FormatException catch (e) {
                setState(() => error = e.message);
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

// ========================= enhanced widgets

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String? caption;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final List<Map<String, dynamic>>? trend;
  final bool isNumeric;

  const _MetricCard({
    required this.title,
    required this.value,
    this.caption,
    required this.icon,
    required this.color,
    this.onTap,
    this.trend,
    this.isNumeric = false,
  });

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final card = Theme.of(context).cardColor;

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
                offset: const Offset(0, 8),
              ),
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
                    colors: [color.withOpacity(.16), Colors.transparent],
                  ),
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
                if (trend != null && trend!.length >= 2)
                  SizedBox(
                    width: 72,
                    height: 32,
                    child: _Sparkline(trend!, color),
                  ),
              ]),
              const SizedBox(height: 16),
              if (isNumeric)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: double.tryParse(value) ?? 0),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => Text(
                    v.toInt().toString(),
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
              if (caption != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withOpacity(.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    caption!,
                    style: TextStyle(
                        fontSize: 10.5,
                        color: color,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  final List<Widget> children;
  final int maxCols;
  const _MetricGrid({required this.children, this.maxCols = 3});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final cols = width < 560 ? 1 : (width < 900 ? 2 : maxCols);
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

class _ModelMetricBar extends StatelessWidget {
  final String label;
  final String value;
  final double progress;
  final Color color;
  const _ModelMetricBar({
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: Theme.of(context).hintColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
              fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
        ),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: progress),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => LinearProgressIndicator(
            value: v.clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: color.withOpacity(.1),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ),
    ]);
  }
}

// ========================= charts

class _LegendItem extends StatelessWidget {
  final String label;
  final num count;
  final num total;
  final List<Color> gradient;
  final Color color;
  const _LegendItem({
    required this.label,
    required this.count,
    required this.total,
    required this.gradient,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : (count / total).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradient),
              borderRadius: BorderRadius.circular(3),
              boxShadow: [
                BoxShadow(color: color.withOpacity(.4), blurRadius: 6)
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color.withOpacity(.12),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              minHeight: 3,
              backgroundColor: color.withOpacity(.1),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Donut extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  const _Donut(this.data);

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const SizedBox(
        height: 250,
        child: EmptyState('No predictions yet',
            icon: Icons.pie_chart_outline_rounded),
      );
    }
    final total = data.fold<num>(0, (s, e) => s + (e['count'] as num? ?? 0));
    final hint = Theme.of(context).hintColor;

    return SizedBox(
      height: 260,
      child: Row(children: [
        Expanded(
          child: Stack(alignment: Alignment.center, children: [
            Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: _palette[0].withOpacity(.18),
                      blurRadius: 36,
                      spreadRadius: 4),
                  BoxShadow(
                      color: _palette[1].withOpacity(.1),
                      blurRadius: 48,
                      spreadRadius: 2),
                ],
              ),
            ),
            PieChart(
              PieChartData(
                centerSpaceRadius: 66,
                sectionsSpace: 3,
                startDegreeOffset: -90,
                sections: [
                  for (int i = 0; i < data.length; i++)
                    PieChartSectionData(
                      value: (data[i]['count'] as num).toDouble(),
                      gradient: LinearGradient(
                        colors: _paletteGradients[i % _paletteGradients.length],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      radius: 68,
                      showTitle: ((data[i]['count'] as num) / total) > 0.08,
                      title:
                          '${(((data[i]['count'] as num) / total) * 100).toStringAsFixed(0)}%',
                      titleStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                        shadows: [
                          Shadow(
                              color: Colors.black.withOpacity(.4),
                              blurRadius: 6)
                        ],
                      ),
                      titlePositionPercentageOffset: 0.64,
                    ),
                ],
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: total.toInt()),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeOutCubic,
                builder: (_, value, __) => Text(
                  '$value',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 32,
                    letterSpacing: -1.2,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: hint.withOpacity(.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'TOTAL',
                  style: TextStyle(
                    fontSize: 9,
                    color: hint,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ]),
          ]),
        ),
        const SizedBox(width: 16),
        SizedBox(
          width: 200,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              for (int i = 0; i < data.length; i++)
                _LegendItem(
                  label: '${data[i]['label']}',
                  count: data[i]['count'] as num? ?? 0,
                  total: total,
                  gradient: _paletteGradients[i % _paletteGradients.length],
                  color: _palette[i % _palette.length],
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

FlTitlesData _titles(List<String> labels) => FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: true, reservedSize: 32)),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 30,
          getTitlesWidget: (v, m) {
            final i = v.toInt();
            if (i < 0 || i >= labels.length || v != i.toDouble())
              return const SizedBox();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                labels[i],
                style: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w600),
              ),
            );
          },
        ),
      ),
    );

class _Bars extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  final Color color;
  final String empty;
  final String Function(String) label;
  const _Bars(this.data, this.color, this.empty, {this.label = _same});

  static String _same(String s) => s;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return SizedBox(
          height: 250, child: EmptyState(empty, icon: Icons.bar_chart_rounded));
    }
    final maxVal = data
        .map((e) => (e['count'] as num).toDouble())
        .fold<double>(0, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 260,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxVal * 1.35,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (v) => FlLine(
              color: Theme.of(context).dividerColor.withOpacity(.4),
              strokeWidth: 1,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: _titles([for (final d in data) label('${d['label']}')]),
          barTouchData: BarTouchData(
            enabled: true,
            handleBuiltInTouches: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => Colors.transparent,
              tooltipPadding: EdgeInsets.zero,
              tooltipMargin: 6,
              fitInsideHorizontally: false,
              fitInsideVertically: false,
              getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                rod.toY.toInt().toString(),
                TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
          barGroups: [
            for (int i = 0; i < data.length; i++)
              BarChartGroupData(
                x: i,
                showingTooltipIndicators: const [0],
                barRods: [
                  BarChartRodData(
                    toY: (data[i]['count'] as num).toDouble(),
                    width: 26,
                    gradient: LinearGradient(
                      colors: [color, color.withOpacity(.55)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(10)),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: maxVal * 1.35,
                      color: color.withOpacity(.05),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  final Color color;
  const _Line(this.data, this.color);

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const SizedBox(
          height: 250,
          child: EmptyState('No data yet', icon: Icons.show_chart_rounded));
    }
    final maxVal = data
        .map((e) => (e['count'] as num).toDouble())
        .fold<double>(0, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 260,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (v) => FlLine(
              color: Theme.of(context).dividerColor.withOpacity(.4),
              strokeWidth: 1,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData:
              _titles([for (final d in data) '${d['label']}'.substring(5)]),
          minY: 0,
          maxY: maxVal * 1.2,
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => color,
              tooltipRoundedRadius: 8,
              getTooltipItems: (spots) => spots
                  .map((s) => LineTooltipItem(
                        '${s.y.toInt()}',
                        const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12),
                      ))
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (int i = 0; i < data.length; i++)
                  FlSpot(i.toDouble(), (data[i]['count'] as num).toDouble()),
              ],
              isCurved: true,
              curveSmoothness: .35,
              color: color,
              barWidth: 4,
              isStrokeCapRound: true,
              shadow: Shadow(
                  color: color.withOpacity(.55),
                  blurRadius: 14,
                  offset: const Offset(0, 6)),
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, pct, bar, i) => FlDotCirclePainter(
                  radius: 6,
                  color: color,
                  strokeWidth: 3,
                  strokeColor: Theme.of(context).cardColor,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [color.withOpacity(.4), color.withOpacity(.02)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sparkline extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  final Color color;
  const _Sparkline(this.data, this.color);

  @override
  Widget build(BuildContext context) {
    if (data.length < 2) return const SizedBox.shrink();
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        minY: 0,
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (int i = 0; i < data.length; i++)
                FlSpot(i.toDouble(), (data[i]['count'] as num).toDouble()),
            ],
            isCurved: true,
            curveSmoothness: .4,
            color: color,
            barWidth: 2.5,
            isStrokeCapRound: true,
            shadow: Shadow(
                color: color.withOpacity(.55),
                blurRadius: 8,
                offset: const Offset(0, 3)),
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [color.withOpacity(.4), color.withOpacity(.02)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ========================= dashboard

class AdminDashboard extends ConsumerStatefulWidget {
  const AdminDashboard({super.key});

  @override
  ConsumerState<AdminDashboard> createState() => _AdminDashState();
}

class _AdminDashState extends ConsumerState<AdminDashboard> {
  String? summary;
  bool summarising = false;
  final _models = GlobalKey<FetchState>();

  Future<void> _summary() async {
    setState(() => summarising = true);
    await act(context, () async {
      final r = await ref.dio.post('/admin/analytics-summary', data: {});
      summary = r.data['text'];
    });
    if (mounted) setState(() => summarising = false);
  }

  @override
  Widget build(BuildContext context) {
    return Fetch(
        path: '/dashboard',
        builder: (c, d, reload) {
          final t = mapOf(d['totals']);
          final sys = mapOf(d['system']);
          final healthy = sys['database'] == true && sys['aiService'] == true;
          final userGrowth = listOf(d['userGrowth']);

          Widget statusRow(String label, bool ok, [String? extra]) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: ok
                            ? [
                                AppColors.low.withOpacity(.22),
                                AppColors.low.withOpacity(.06)
                              ]
                            : [
                                AppColors.high.withOpacity(.22),
                                AppColors.high.withOpacity(.06)
                              ],
                      ),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      ok ? Icons.check_rounded : Icons.close_rounded,
                      color: ok ? AppColors.low : AppColors.high,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                  ),
                  if (extra != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Theme.of(c).hintColor.withOpacity(.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        extra,
                        style: TextStyle(
                          color: Theme.of(c).hintColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ]),
              );

          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: StaggerView(children: [
              GradientBanner(
                title: 'Platform overview',
                subtitle:
                    'Monitor users, AI performance and system health in one place.',
                icon: Icons.admin_panel_settings_rounded,
                actions: [ExportMenu('analytics', label: 'Analytics report')],
              ),
              const SizedBox(height: 22),
              _MetricGrid(children: [
                _MetricCard(
                  title: 'Total patients',
                  value: '${t['users'] ?? 0}',
                  icon: Icons.people_alt_rounded,
                  color: AppColors.teal,
                  isNumeric: true,
                  trend: userGrowth,
                  onTap: () => c.go('/admin/users'),
                ),
                _MetricCard(
                  title: 'Total doctors',
                  value: '${t['doctors'] ?? 0}',
                  icon: Icons.medical_services_rounded,
                  color: AppColors.indigo,
                  isNumeric: true,
                  onTap: () => c.go('/admin/users'),
                ),
                _MetricCard(
                  title: 'Total predictions',
                  value: '${t['predictions'] ?? 0}',
                  icon: Icons.biotech_rounded,
                  color: AppColors.medium,
                  isNumeric: true,
                  trend: listOf(d['monthlyPredictions']),
                ),
                _MetricCard(
                  title: 'Total appointments',
                  value: '${t['appointments'] ?? 0}',
                  icon: Icons.event_available_rounded,
                  color: AppColors.unknown,
                  isNumeric: true,
                ),
                _MetricCard(
                  title: 'AI accuracy',
                  value:
                      d['aiAccuracy'] == null ? 'n/a' : '${d['aiAccuracy']}%',
                  icon: Icons.verified_rounded,
                  color: AppColors.low,
                  caption: '${d['reviewedCases'] ?? 0} reviewed cases',
                ),
                _MetricCard(
                  title: 'System status',
                  value: healthy ? 'Healthy' : 'Degraded',
                  icon: healthy
                      ? Icons.cloud_done_rounded
                      : Icons.cloud_off_rounded,
                  color: healthy ? AppColors.low : AppColors.high,
                  caption:
                      healthy ? 'All services online' : 'Check service status',
                ),
              ]),
              if ((t['pendingDoctors'] ?? 0) > 0 ||
                  (t['unknownPending'] ?? 0) > 0) ...[
                const SizedBox(height: 16),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  if ((t['pendingDoctors'] ?? 0) > 0)
                    ActionChip(
                      avatar: const Icon(Icons.verified_user_rounded, size: 18),
                      label: Text(
                          '${t['pendingDoctors']} doctor registration(s) awaiting approval'),
                      onPressed: () => c.go('/admin/approvals'),
                    ),
                  if ((t['unknownPending'] ?? 0) > 0)
                    ActionChip(
                      avatar: const Icon(Icons.help_center_rounded, size: 18),
                      label: Text(
                          '${t['unknownPending']} unknown case(s) in queue'),
                      onPressed: () => c.go('/admin/unknown'),
                    ),
                ]),
              ],
              const SizedBox(height: 22),
              TwoCol(
                left: Panel(
                  title: 'Disease distribution',
                  icon: Icons.pie_chart_rounded,
                  child: _Donut(listOf(d['diseaseDistribution'])),
                ),
                right: Panel(
                  title: 'Monthly predictions',
                  icon: Icons.bar_chart_rounded,
                  child: _Bars(
                    listOf(d['monthlyPredictions']),
                    AppColors.teal,
                    'No predictions yet',
                    label: (s) => s.substring(5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TwoCol(
                left: Panel(
                  title: 'User growth',
                  icon: Icons.trending_up_rounded,
                  child: _Line(userGrowth, AppColors.indigo),
                ),
                right: Panel(
                  title: 'Doctor activity',
                  icon: Icons.stacked_bar_chart_rounded,
                  child: _Bars(
                    listOf(d['doctorActivity']),
                    AppColors.medium,
                    'No doctor reviews yet',
                    label: (s) => s.split(' ').first,
                  ),
                ),
              ),
              if (userGrowth.isNotEmpty) ...[
                const SizedBox(height: 16),
                Panel(
                  title: 'Growth trend',
                  icon: Icons.insights_rounded,
                  child: _Sparkline(userGrowth, AppColors.indigo),
                ),
              ],
              const SizedBox(height: 16),
              TwoCol(
                left: Panel(
                  title: 'System status',
                  icon: Icons.monitor_heart_rounded,
                  child: Column(children: [
                    statusRow('Database (MongoDB)', sys['database'] == true),
                    statusRow(
                      'AI service (FastAPI)',
                      sys['aiService'] == true,
                      sys['aiModel'] == null ? null : 'model ${sys['aiModel']}',
                    ),
                    statusRow('Qwen assistant', sys['qwen'] == true),
                    if (sys['aiDemoMode'] == true)
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                            AppColors.high.withOpacity(.12),
                            AppColors.high.withOpacity(.04),
                          ]),
                          borderRadius: BorderRadius.circular(10),
                          border:
                              Border.all(color: AppColors.high.withOpacity(.2)),
                        ),
                        child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  size: 16, color: AppColors.high),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'AI service is running the DEMO model. Train a real model (ml/notebooks) before real use.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.high,
                                      height: 1.4),
                                ),
                              ),
                            ]),
                      ),
                  ]),
                ),
                right: Panel(
                  title: 'AI monthly report (Qwen)',
                  icon: Icons.smart_toy_rounded,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FilledButton.icon(
                          onPressed: summarising ? null : _summary,
                          icon: summarising
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.auto_awesome_rounded),
                          label: const Text('Generate analytics summary'),
                        ),
                        if (summary != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child:
                                MarkdownBody(data: summary!, selectable: true),
                          ),
                      ]),
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                title: 'Recent activity',
                icon: Icons.history_rounded,
                trailing: TextButton.icon(
                  onPressed: () => c.go('/admin/audit'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Full audit trail'),
                ),
                child: listOf(d['recentActivity']).isEmpty
                    ? const EmptyState('No activity yet',
                        icon: Icons.history_toggle_off_rounded)
                    : Column(children: [
                        for (int i = 0;
                            i < listOf(d['recentActivity']).length;
                            i++)
                          _ActivityRow(
                            activity: listOf(d['recentActivity'])[i],
                            isLast: i == listOf(d['recentActivity']).length - 1,
                          ),
                      ]),
              ),
              const SizedBox(height: 16),
              Panel(
                title: 'Model versions & continuous learning',
                icon: Icons.model_training_rounded,
                trailing: Wrap(spacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final r = await ref.dio.get('/admin/retrain/status');
                        if (!c.mounted) return;
                        showDialog(
                          context: c,
                          builder: (_) => AlertDialog(
                            title: Row(children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [
                                    const Color(0xFF1F2C2F),
                                    const Color(0xFF0E1517),
                                  ]),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.terminal_rounded,
                                    size: 20, color: AppColors.mint),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(r.data['running'] == true
                                    ? 'Retraining running'
                                    : 'Last retraining log'),
                              ),
                            ]),
                            content: Container(
                              width: 620,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0E1517),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: SizedBox(
                                height: 340,
                                child: SingleChildScrollView(
                                  child: SelectableText(
                                    (r.data['log'] ?? '').toString().isEmpty
                                        ? 'No log yet.'
                                        : r.data['log'],
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      height: 1.55,
                                      color: AppColors.mint,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(c),
                                  child: const Text('Close')),
                            ],
                          ),
                        );
                      } catch (e) {
                        if (c.mounted) snack(c, errMsg(e), error: true);
                      }
                    },
                    icon: const Icon(Icons.terminal_rounded, size: 18),
                    label: const Text('Status'),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      if (await confirm(c,
                          'Start retraining with doctor-verified data? This may take a while.',
                          yes: 'Start')) {
                        await act(
                            c, () => ref.dio.post('/admin/retrain', data: {}),
                            ok: 'Retraining started');
                      }
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Retrain model'),
                  ),
                ]),
                child: Fetch(
                  key: _models,
                  path: '/admin/models',
                  builder: (cc, m, rl) {
                    final list = listOf(m['data']);
                    if (list.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(cc).hintColor.withOpacity(.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'No registered versions yet. Pipeline: AI prediction → doctor decision → dataset → retrain → evaluate → deploy.',
                          style: TextStyle(
                              color: Theme.of(cc).hintColor,
                              fontSize: 13,
                              height: 1.5),
                        ),
                      );
                    }
                    return Column(children: [
                      for (int i = 0; i < list.length; i++)
                        Padding(
                          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: list[i]['isActive'] == true
                                  ? LinearGradient(colors: [
                                      AppColors.low.withOpacity(.1),
                                      AppColors.mint.withOpacity(.04),
                                    ])
                                  : null,
                              color: list[i]['isActive'] == true
                                  ? null
                                  : Theme.of(cc).hintColor.withOpacity(.04),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: list[i]['isActive'] == true
                                    ? AppColors.low.withOpacity(.3)
                                    : Theme.of(cc).dividerColor,
                              ),
                            ),
                            child: Column(children: [
                              Row(children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    gradient: list[i]['isActive'] == true
                                        ? LinearGradient(colors: [
                                            AppColors.mint,
                                            AppColors.low
                                          ])
                                        : LinearGradient(colors: [
                                            Theme.of(cc)
                                                .hintColor
                                                .withOpacity(.2),
                                            Theme.of(cc)
                                                .hintColor
                                                .withOpacity(.08),
                                          ]),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: list[i]['isActive'] == true
                                        ? [
                                            BoxShadow(
                                                color: AppColors.low
                                                    .withOpacity(.35),
                                                blurRadius: 12)
                                          ]
                                        : null,
                                  ),
                                  child: Icon(
                                    list[i]['isActive'] == true
                                        ? Icons.rocket_launch_rounded
                                        : Icons.history_rounded,
                                    color: Colors.white,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Text(
                                            '${list[i]['version']}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15.5),
                                          ),
                                          if (list[i]['isActive'] == true) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                    colors: [
                                                      AppColors.mint,
                                                      AppColors.low
                                                    ]),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'ACTIVE',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                  letterSpacing: 0.8,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ]),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${(list[i]['classes'] as List?)?.length ?? 0} classes  •  ${fmtDate(list[i]['trainedAt'])}',
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color: Theme.of(cc).hintColor),
                                        ),
                                      ]),
                                ),
                                if (list[i]['isActive'] != true)
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      await act(
                                        cc,
                                        () => ref.dio.patch(
                                            '/admin/models/${list[i]['_id']}/activate',
                                            data: {}),
                                        ok: 'Model deployed',
                                      );
                                      rl();
                                    },
                                    icon: const Icon(
                                        Icons.rocket_launch_rounded,
                                        size: 16),
                                    label: const Text('Deploy'),
                                  ),
                              ]),
                              const SizedBox(height: 12),
                              Row(children: [
                                Expanded(
                                  child: _ModelMetricBar(
                                    label: 'Accuracy',
                                    value: pct(
                                        mapOf(list[i]['metrics'])['accuracy']
                                            as num?),
                                    progress:
                                        ((mapOf(list[i]['metrics'])['accuracy']
                                                        as num?) ??
                                                    0)
                                                .toDouble() /
                                            100,
                                    color: AppColors.low,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: _ModelMetricBar(
                                    label: 'F1 score',
                                    value: pct(mapOf(list[i]['metrics'])['f1']
                                        as num?),
                                    progress: ((mapOf(list[i]['metrics'])['f1']
                                                as num?) ??
                                            0)
                                        .toDouble(),
                                    color: AppColors.teal,
                                  ),
                                ),
                              ]),
                            ]),
                          ),
                        ),
                    ]);
                  },
                ),
              ),
            ]),
          );
        });
  }
}

class _ActivityRow extends StatelessWidget {
  final Map<String, dynamic> activity;
  final bool isLast;
  const _ActivityRow({required this.activity, required this.isLast});

  Color _tone(String action) {
    final s = action.toLowerCase();
    if (s.contains('delete')) return AppColors.high;
    if (s.contains('login')) return AppColors.low;
    if (s.contains('logout')) return AppColors.unknown;
    if (s.contains('prediction')) return AppColors.teal;
    if (s.contains('appointment')) return AppColors.indigo;
    if (s.contains('doctor')) return AppColors.medium;
    return AppColors.unknown;
  }

  IconData _icon(String action) {
    final s = action.toLowerCase();
    if (s.contains('login')) return Icons.login_rounded;
    if (s.contains('logout')) return Icons.logout_rounded;
    if (s.contains('delete')) return Icons.delete_outline_rounded;
    if (s.contains('prediction')) return Icons.biotech_rounded;
    if (s.contains('appointment')) return Icons.event_rounded;
    if (s.contains('doctor')) return Icons.medical_services_rounded;
    return Icons.history_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final tone = _tone(activity['action'] ?? '');
    final u = activity['userId'] is Map
        ? mapOf(activity['userId'])
        : <String, dynamic>{};
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: [tone.withOpacity(.25), tone.withOpacity(.08)]),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(_icon(activity['action'] ?? ''), size: 17, color: tone),
          ),
          if (!isLast)
            Expanded(
              child: Container(
                width: 2,
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [tone.withOpacity(.25), tone.withOpacity(.02)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(
                    activity['action'] ?? '',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  fmtDateTime(activity['createdAt']),
                  style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).hintColor,
                      fontWeight: FontWeight.w500),
                ),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Icon(Icons.person_outline_rounded,
                    size: 12, color: Theme.of(context).hintColor),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    u['fullName'] ?? u['email'] ?? 'anonymous',
                    style: TextStyle(
                        fontSize: 11.5, color: Theme.of(context).hintColor),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (activity['role'] != null) ...[
                  const SizedBox(width: 6),
                  Pill(cap(activity['role']), tone),
                ],
                if (activity['ip'] != null) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.lan_outlined,
                      size: 12, color: Theme.of(context).hintColor),
                  const SizedBox(width: 3),
                  Text(
                    activity['ip'].toString(),
                    style: TextStyle(
                        fontSize: 11, color: Theme.of(context).hintColor),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ========================= doctor approvals

class ApprovalsPage extends ConsumerWidget {
  const ApprovalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageFrame(
        title: 'Doctor Approvals',
        subtitle: 'Verify licences before doctors can access the platform',
        child: PagedList(
          path: '/admin/doctors/pending',
          emptyText: 'No pending doctor registrations',
          emptyIcon: Icons.verified_user_outlined,
          itemBuilder: (c, e, reload) {
            final u = mapOf(e['user']);
            final p = e['profile'] == null
                ? <String, dynamic>{}
                : mapOf(e['profile']);

            Future<void> decide(String s) async {
              await act(
                c,
                () => ref.dio.patch('/admin/doctors/${u['_id']}/approval',
                    data: {'status': s}),
                ok: 'Doctor $s',
              );
              reload();
            }

            Widget infoRow(String label, String? value) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 130,
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(c).hintColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            value?.toString() ?? '—',
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ]),
                );

            return AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(children: [
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                    colors: [AppColors.mint, AppColors.teal]),
                                boxShadow: [
                                  BoxShadow(
                                      color: AppColors.teal.withOpacity(.3),
                                      blurRadius: 12)
                                ],
                              ),
                              child: Avatar(
                                  url: u['profilePicture'],
                                  name: u['fullName'],
                                  radius: 30),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [
                                    AppColors.medium.withOpacity(.9),
                                    AppColors.medium
                                  ]),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Theme.of(c).cardColor, width: 2),
                                ),
                                child: const Icon(Icons.access_time_rounded,
                                    size: 10, color: Colors.white),
                              ),
                            ),
                          ]),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u['fullName'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16.5,
                                        letterSpacing: -0.2),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${u['email']}  •  ${u['phone']}',
                                    style: TextStyle(
                                        color: Theme.of(c).hintColor,
                                        fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(spacing: 6, runSpacing: 6, children: [
                                    Pill(cap(u['role']), AppColors.teal,
                                        icon: Icons.badge_rounded),
                                    const Pill(
                                        'Pending review', AppColors.medium,
                                        icon: Icons.hourglass_top_rounded),
                                  ]),
                                ]),
                          ),
                        ]),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(c).hintColor.withOpacity(.05),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(children: [
                        infoRow(
                            'Licence number', p['licenseNumber']?.toString()),
                        infoRow(
                            'Qualification', p['qualification']?.toString()),
                        infoRow('Experience',
                            '${p['experienceYears'] ?? '-'} years'),
                        infoRow(
                            'Specialization', p['specialization']?.toString()),
                        infoRow('Registered', fmtDateTime(u['createdAt'])),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => decide('approved'),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Approve'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.high),
                          onPressed: () => decide('rejected'),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Reject'),
                        ),
                      ),
                    ]),
                  ]),
            );
          },
        ),
      );
}

// ========================= users

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersState();
}

class _UsersState extends ConsumerState<UsersPage> {
  final _list = GlobalKey<PagedListState>();

  Future<void> _create() async {
    final body = await showManualJsonEditor(context, 'Create user', {
      'fullName': '',
      'email': '',
      'phone': '',
      'password': '',
      'gender': 'male',
      'dateOfBirth': '1995-01-01',
      'role': 'patient',
    });
    if (body == null || !mounted) return;
    if (await act(context, () => ref.dio.post('/admin/crud/users', data: body),
        ok: 'User created')) {
      _list.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'User Management',
        subtitle: 'Create, view, update, deactivate and delete accounts',
        actions: [
          const ExportMenu('users'),
          FilledButton.icon(
            onPressed: _create,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: const Text('Add user'),
          ),
        ],
        child: PagedList(
          key: _list,
          path: '/admin/users',
          searchable: true,
          searchHint: 'Search name or email',
          filters: const ['patient', 'doctor', 'admin'],
          filterKey: 'role',
          emptyText: 'No users found',
          emptyIcon: Icons.people_outline,
          itemBuilder: (c, u, reload) => AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Stack(children: [
                Avatar(url: u['profilePicture'], name: u['fullName']),
                if (u['isOnline'] == true)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.low,
                        shape: BoxShape.circle,
                        border:
                            Border.all(color: Theme.of(c).cardColor, width: 2),
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.low.withOpacity(.5),
                              blurRadius: 6)
                        ],
                      ),
                    ),
                  ),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u['fullName'] ?? '',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        u['email'] ?? '',
                        style: TextStyle(
                            color: Theme.of(c).hintColor, fontSize: 12.5),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        Pill(cap(u['role']), AppColors.teal,
                            icon: Icons.badge_rounded),
                        if (u['role'] == 'doctor')
                          StatusChip(u['approvalStatus']),
                      ]),
                    ]),
              ),
              Tooltip(
                message: u['isActive'] == true ? 'Active' : 'Deactivated',
                child: Switch(
                  value: u['isActive'] == true,
                  onChanged: (v) async {
                    await act(
                        c,
                        () => ref.dio.patch('/admin/users/${u['_id']}/active',
                            data: {'isActive': v}));
                    reload();
                  },
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') {
                    final r =
                        await ref.dio.get('/admin/crud/users/${u['_id']}');
                    final data = mapOf(r.data['data']);
                    for (final k in ['__v', 'createdAt', 'updatedAt']) {
                      data.remove(k);
                    }
                    final body = await showManualJsonEditor(
                        c, 'Edit user (add "password" to change it)', data);
                    if (body != null && c.mounted) {
                      await act(
                        c,
                        () => ref.dio
                            .put('/admin/crud/users/${u['_id']}', data: body),
                        ok: 'User updated',
                      );
                      reload();
                    }
                  } else if (await confirm(c,
                          'Delete ${u['fullName']}? This cannot be undone.') &&
                      c.mounted) {
                    await act(
                        c, () => ref.dio.delete('/admin/users/${u['_id']}'),
                        ok: 'User deleted');
                    reload();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit_rounded, size: 20),
                      title: Text('Edit'),
                      dense: true,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline,
                          color: AppColors.high, size: 20),
                      title: Text('Delete'),
                      dense: true,
                    ),
                  ),
                ],
              ),
            ]),
          ),
        ),
      );
}

// ========================= generic CRUD

class RecordsPage extends StatelessWidget {
  const RecordsPage({super.key});

  static const tabs = {
    'predictions': 'Predictions',
    'appointments': 'Appointments',
    'doctors': 'Doctors',
    'reports': 'Reports',
    'notifications': 'Notifications',
    'diseases': 'Disease info',
  };

  static const _tabIcons = {
    'predictions': Icons.biotech_rounded,
    'appointments': Icons.event_available_rounded,
    'doctors': Icons.medical_services_rounded,
    'reports': Icons.description_rounded,
    'notifications': Icons.notifications_rounded,
    'diseases': Icons.menu_book_rounded,
  };

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Records (CRUD)',
        subtitle: 'Create, read, update and delete platform data',
        child: DefaultTabController(
          length: tabs.length,
          child: Column(children: [
            SizedBox(
              height: 44,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  for (final k in tabs.keys)
                    Tab(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_tabIcons[k], size: 16),
                        const SizedBox(width: 6),
                        Text(tabs[k]!),
                      ]),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: TabBarView(children: [
                for (final k in tabs.keys)
                  _CrudList(resource: k, key: ValueKey(k)),
              ]),
            ),
          ]),
        ),
      );
}

class _CrudList extends ConsumerStatefulWidget {
  final String resource;
  const _CrudList({super.key, required this.resource});
  @override
  ConsumerState<_CrudList> createState() => _CrudListState();
}

class _CrudListState extends ConsumerState<_CrudList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _list = GlobalKey<PagedListState>();
  String get r => widget.resource;

  (String, String) _text(Map<String, dynamic> x) {
    String n(dynamic o, [String k = 'fullName']) =>
        o is Map ? (o[k] ?? '-').toString() : '-';
    switch (r) {
      case 'predictions':
        return (
          '${x['predictedDisease']}  •  ${n(x['patient'])}',
          '${pct(x['confidence'] as num?)}  •  ${x['riskLevel']}  •  ${x['reviewStatus']}  •  ${fmtDate(x['createdAt'])}'
        );
      case 'appointments':
        return (
          '${n(x['patient'])}  →  Dr. ${n(x['doctor'])}',
          '${fmtDay(x['date'])}  •  ${x['status']}'
        );
      case 'doctors':
        return (
          '${n(x['user'])}  •  ${x['specialization']}',
          'Licence ${x['licenseNumber']}  •  ${x['experienceYears']} yrs'
        );
      case 'reports':
        return (
          '${x['title'] ?? 'Report'}',
          '${x['type']}  •  ${fmtDate(x['createdAt'])}'
        );
      case 'notifications':
        return ('${x['title']}', '${n(x['user'])}: ${x['message']}');
      default:
        return (
          '${x['name']}',
          '${x['riskLevel']}  •  ${x['modelClassCode'] ?? ''}'
        );
    }
  }

  Map<String, dynamic> _flat(Map<String, dynamic> x) {
    final out = <String, dynamic>{};
    x.forEach((k, v) {
      if (k == '__v' || k == 'createdAt' || k == 'updatedAt') return;
      out[k] = (v is Map && v['_id'] != null) ? v['_id'] : v;
    });
    return out;
  }

  Future<void> _create() async {
    final body = await showManualJsonEditor(
        context, 'Create ${RecordsPage.tabs[r]}', <String, dynamic>{});
    if (body != null &&
        mounted &&
        await act(context, () => ref.dio.post('/admin/crud/$r', data: body),
            ok: 'Created')) {
      _list.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PagedList(
      key: _list,
      path: '/admin/crud/$r',
      searchable: true,
      emptyText: 'No records',
      emptyIcon: Icons.table_rows_outlined,
      header: Row(children: [
        Expanded(
          child: Text(
            'Manage ${RecordsPage.tabs[r]!.toLowerCase()}',
            style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 13,
                fontWeight: FontWeight.w500),
          ),
        ),
        if (r == 'predictions' || r == 'appointments') ExportMenu(r),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('New'),
        ),
      ]),
      itemBuilder: (c, x, reload) {
        final (title, sub) = _text(mapOf(x));
        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _paletteGradients[r == 'predictions'
                      ? 0
                      : r == 'appointments'
                          ? 1
                          : r == 'doctors'
                              ? 5
                              : r == 'reports'
                                  ? 2
                                  : r == 'notifications'
                                      ? 4
                                      : 6],
                ),
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: _paletteGradients[r == 'predictions'
                            ? 0
                            : r == 'appointments'
                                ? 1
                                : r == 'doctors'
                                    ? 5
                                    : r == 'reports'
                                        ? 2
                                        : r == 'notifications'
                                            ? 4
                                            : 6][0]
                        .withOpacity(.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                switch (r) {
                  'predictions' => Icons.biotech_rounded,
                  'appointments' => Icons.event_rounded,
                  'doctors' => Icons.medical_services_rounded,
                  'reports' => Icons.description_rounded,
                  'notifications' => Icons.notifications_rounded,
                  _ => Icons.menu_book_rounded,
                },
                color: Colors.white,
                size: 19,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const SizedBox(height: 3),
                    Text(sub,
                        style: TextStyle(
                            color: Theme.of(c).hintColor, fontSize: 12)),
                  ]),
            ),
            if (r == 'predictions')
              IconButton(
                tooltip: 'Open',
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
                onPressed: () => c.go('/prediction/${x['_id']}'),
              ),
            IconButton(
              tooltip: 'View / edit',
              icon: const Icon(Icons.edit_rounded, size: 20),
              onPressed: () async {
                final body = await showManualJsonEditor(
                    c, 'Edit ${RecordsPage.tabs[r]}', _flat(mapOf(x)));
                if (body != null && c.mounted) {
                  await act(
                      c,
                      () =>
                          ref.dio.put('/admin/crud/$r/${x['_id']}', data: body),
                      ok: 'Updated');
                  reload();
                }
              },
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline,
                  color: AppColors.high, size: 20),
              onPressed: () async {
                if (await confirm(c, 'Delete this record permanently?') &&
                    c.mounted) {
                  await act(
                      c, () => ref.dio.delete('/admin/crud/$r/${x['_id']}'),
                      ok: 'Deleted');
                  reload();
                }
              },
            ),
          ]),
        );
      },
    );
  }
}

// ========================= audit trail

class AuditPage extends StatelessWidget {
  const AuditPage({super.key});

  IconData _icon(String a) {
    final s = a.toLowerCase();
    return s.contains('login')
        ? Icons.login_rounded
        : s.contains('logout')
            ? Icons.logout_rounded
            : s.contains('delete')
                ? Icons.delete_rounded
                : s.contains('prediction')
                    ? Icons.biotech_rounded
                    : s.contains('appointment')
                        ? Icons.event_rounded
                        : s.contains('doctor')
                            ? Icons.medical_services_rounded
                            : Icons.history_rounded;
  }

  Color _color(String a) {
    final s = a.toLowerCase();
    return s.contains('login')
        ? AppColors.low
        : s.contains('logout')
            ? AppColors.unknown
            : s.contains('delete')
                ? AppColors.high
                : s.contains('prediction')
                    ? AppColors.teal
                    : s.contains('appointment')
                        ? AppColors.indigo
                        : s.contains('doctor')
                            ? AppColors.medium
                            : AppColors.unknown;
  }

  String _short(String? ua) {
    if (ua == null) return '—';
    for (final b in ['Edg', 'Chrome', 'Firefox', 'Safari']) {
      if (ua.contains(b)) return b == 'Edg' ? 'Edge' : b;
    }
    return ua.length > 24 ? ua.substring(0, 24) : ua;
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Audit Trail',
        subtitle:
            'Every important action: who, what, when, from where, and what changed',
        actions: const [ExportMenu('audit')],
        child: PagedList(
          path: '/admin/audit-logs',
          limit: 15,
          emptyText: 'No audit records yet',
          emptyIcon: Icons.policy_outlined,
          itemBuilder: (c, a, reload) {
            final u =
                a['userId'] is Map ? mapOf(a['userId']) : <String, dynamic>{};
            final prev = a['previousValue'];
            final next = a['newValue'];
            final tone = _color(a['action'] ?? '');

            return AppCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [tone.withOpacity(.25), tone.withOpacity(.08)]),
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [
                      BoxShadow(color: tone.withOpacity(.2), blurRadius: 10)
                    ],
                  ),
                  child: Icon(_icon(a['action'] ?? ''), color: tone, size: 20),
                ),
                title: Text(
                  a['action'] ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Icon(Icons.person_outline_rounded,
                        size: 12, color: Theme.of(c).hintColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${u['fullName'] ?? u['email'] ?? 'anonymous'}',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(Icons.access_time_rounded,
                        size: 12, color: Theme.of(c).hintColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        fmtDateTime(a['createdAt']),
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ]),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _metaRow(c, 'IP address', a['ip']?.toString() ?? '—',
                      Icons.lan_outlined),
                  _metaRow(
                      c, 'Browser', _short(a['browser']), Icons.public_rounded),
                  _metaRow(
                    c,
                    'User ID',
                    (a['userId'] is Map ? u['_id'] : a['userId'])?.toString() ??
                        '—',
                    Icons.fingerprint_rounded,
                  ),
                  if (prev != null) ...[
                    const SizedBox(height: 12),
                    _jsonBlock(c, 'Previous value', prev, AppColors.high),
                  ],
                  if (next != null) ...[
                    const SizedBox(height: 10),
                    _jsonBlock(c, 'New value', next, AppColors.low),
                  ],
                ],
              ),
            );
          },
        ),
      );

  Widget _metaRow(BuildContext c, String label, String value, IconData icon) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 14, color: Theme.of(c).hintColor),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(c).hintColor,
                  fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w500)),
          ),
        ]),
      );

  Widget _jsonBlock(BuildContext c, String title, dynamic data, Color tone) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.code_rounded, size: 14, color: tone),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 12, color: tone),
            ),
          ]),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: [tone.withOpacity(.08), tone.withOpacity(.02)]),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tone.withOpacity(.18)),
            ),
            child: SelectableText(
              manualJsonEncode(data, indent: true),
              style: const TextStyle(
                  fontFamily: 'monospace', fontSize: 11, height: 1.55),
            ),
          ),
        ],
      );
}
