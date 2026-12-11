import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/helpers.dart';
import 'widgets.dart';

/// Loads a single endpoint and rebuilds with the JSON map.
class Fetch extends ConsumerStatefulWidget {
  final String path;
  final Map<String, dynamic>? query;
  final Widget Function(BuildContext context, M data, VoidCallback reload)
      builder;
  const Fetch(
      {super.key, required this.path, required this.builder, this.query});
  @override
  ConsumerState<Fetch> createState() => FetchState();
}

class FetchState extends ConsumerState<Fetch> {
  M? data;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ref.dio.get(widget.path, queryParameters: widget.query);
      data = asMap(r.data);
    } catch (e) {
      error = errMsg(e);
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (data == null) {
      return loading
          ? const LoadingView()
          : ErrorView(error ?? 'Something went wrong', onRetry: reload);
    }
    return Stack(children: [
      widget.builder(context, data!, reload),
      if (loading)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: const LinearProgressIndicator(minHeight: 2.5),
          ),
        ),
    ]);
  }
}

/// Paginated list with search, filter chips, loading / error / empty states.
class PagedList extends ConsumerStatefulWidget {
  final String path;
  final Map<String, dynamic> query;
  final Widget Function(BuildContext context, M item, VoidCallback reload)
      itemBuilder;
  final bool searchable;
  final String searchHint;
  final List<String> filters;
  final String filterKey;
  final String? initialFilter;
  final bool allFilter;
  final String emptyText;
  final IconData emptyIcon;
  final int limit;
  final Widget? header;
  const PagedList({
    super.key,
    required this.path,
    required this.itemBuilder,
    this.query = const {},
    this.searchable = false,
    this.searchHint = 'Search...',
    this.filters = const [],
    this.filterKey = 'status',
    this.initialFilter,
    this.allFilter = true,
    this.emptyText = 'Nothing here yet',
    this.emptyIcon = Icons.inbox_outlined,
    this.limit = 10,
    this.header,
  });
  @override
  ConsumerState<PagedList> createState() => PagedListState();
}

class PagedListState extends ConsumerState<PagedList> {
  List<M> items = [];
  int page = 1, pages = 1;
  bool loading = true;
  String? error;
  String search = '';
  String? filter;
  Timer? _deb;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    filter = widget.initialFilter;
    load();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> load({int? p}) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ref.dio.get(widget.path, queryParameters: {
        ...widget.query,
        'page': p ?? page,
        'limit': widget.limit,
        if (search.isNotEmpty) 'search': search,
        if (filter != null && filter!.isNotEmpty) widget.filterKey: filter,
      });
      final d = r.data as Map;
      items = asList(d['data']);
      page = (d['page'] ?? 1) as int;
      pages = (d['pages'] ?? 1) as int;
    } catch (e) {
      error = errMsg(e);
    }
    if (mounted) setState(() => loading = false);
  }

  void reload() => load();

  void _clearSearch() {
    _searchCtrl.clear();
    search = '';
    page = 1;
    load();
  }

  void _resetFilters() {
    _searchCtrl.clear();
    search = '';
    filter = null;
    page = 1;
    load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasToolbar = widget.searchable || widget.filters.isNotEmpty;
    final isFiltering =
        search.isNotEmpty || (filter != null && filter!.isNotEmpty);

    return Column(children: [
      if (widget.header != null) ...[
        widget.header!,
        const SizedBox(height: 12),
      ],
      if (hasToolbar)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _buildToolbar(context),
        ),
      Expanded(
        child: loading && items.isEmpty
            ? const LoadingView()
            : error != null && items.isEmpty
                ? ErrorView(error!, onRetry: load)
                : items.isEmpty
                    ? _buildEmpty(isFiltering)
                    : Stack(children: [
                        ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (c, i) => FadeSlideIn(
                            key: ValueKey('${items[i]['_id'] ?? i}'),
                            delay: Duration(milliseconds: math.min(i, 8) * 45),
                            child: widget.itemBuilder(c, items[i], reload),
                          ),
                        ),
                        if (loading)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child:
                                  const LinearProgressIndicator(minHeight: 2.5),
                            ),
                          ),
                      ]),
      ),
      if (pages > 1)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _buildPagination(theme),
        ),
    ]);
  }

  Widget _buildToolbar(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (widget.searchable)
          SizedBox(
            width: 320,
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: _clearSearch,
                        tooltip: 'Clear',
                        splashRadius: 18,
                      )
                    : null,
                isDense: true,
              ),
              onChanged: (v) {
                _deb?.cancel();
                _deb = Timer(const Duration(milliseconds: 400), () {
                  search = v.trim();
                  page = 1;
                  load();
                });
                setState(() {});
              },
              onSubmitted: (v) {
                _deb?.cancel();
                search = v.trim();
                page = 1;
                load();
              },
            ),
          ),
        if (widget.filters.isNotEmpty && widget.allFilter) _chip('All', null),
        for (final f in widget.filters) _chip(cap(f), f),
      ],
    );
  }

  Widget _chip(String label, String? value) {
    final selected = (filter ?? '') == (value ?? '');
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        filter = value;
        page = 1;
        load();
      },
    );
  }

  Widget _buildEmpty(bool isFiltering) {
    if (isFiltering) {
      return EmptyState(
        search.isNotEmpty
            ? 'No results for "$search"'
            : 'No results for this filter',
        icon: Icons.search_off_rounded,
        action: TextButton.icon(
          onPressed: _resetFilters,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Reset filters'),
        ),
      );
    }
    return EmptyState(widget.emptyText, icon: widget.emptyIcon);
  }

  Widget _buildPagination(ThemeData theme) {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      _pagerButton(
        icon: Icons.chevron_left_rounded,
        enabled: page > 1 && !loading,
        onPressed: () => load(p: page - 1),
      ),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Page $page',
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text(' of $pages',
              style: TextStyle(color: theme.hintColor, fontSize: 13)),
        ]),
      ),
      _pagerButton(
        icon: Icons.chevron_right_rounded,
        enabled: page < pages && !loading,
        onPressed: () => load(p: page + 1),
      ),
    ]);
  }

  Widget _pagerButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: enabled
                ? theme.colorScheme.primary.withOpacity(.12)
                : theme.hintColor.withOpacity(.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled
                  ? theme.colorScheme.primary.withOpacity(.3)
                  : theme.dividerColor,
            ),
          ),
          child: Icon(
            icon,
            size: 22,
            color: enabled
                ? theme.colorScheme.primary
                : theme.hintColor.withOpacity(.4),
          ),
        ),
      ),
    );
  }
}
