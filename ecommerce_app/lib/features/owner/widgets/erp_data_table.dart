import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

/// Shared enterprise ERP Data Table with fixed header chrome, GEMORA Tiffany
/// Teal tokens, optional search / date-range / Clear-all toolbar, sorting,
/// bottom pagination, totals slot, loading/error/empty states, and contained
/// horizontal scroll on mobile.
///
/// Backward-compatible with existing callers passing only [columns] and [rows].
class ErpDataTable extends StatefulWidget {
  const ErpDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.emptyMessage =
        'No records yet. Click "+ Add" or "Import Excel (.xlsx)" to begin.',
    this.headingColor = AppPalette.tealWash,
    this.minWidth = 760,
    this.onSelectAll,
    this.title,
    this.subtitle,
    this.headerTrailing,
    this.searchHint = 'Search records...',
    this.onSearchChanged,
    this.filters,
    this.dateRange,
    this.onDateRangeChanged,
    this.onClearFilters,
    this.sortColumnIndex,
    this.sortAscending = true,
    this.rowsPerPage = 25,
    this.enablePagination,
    this.maxBodyHeight,
    this.footerTotals,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
  });

  final List<DataColumn> columns;
  final List<DataRow> rows;
  final String emptyMessage;
  final Color headingColor;
  final double minWidth;
  final ValueChanged<bool?>? onSelectAll;

  final String? title;
  final String? subtitle;
  final Widget? headerTrailing;
  final String searchHint;
  final ValueChanged<String>? onSearchChanged;
  final List<Widget>? filters;
  final DateTimeRange? dateRange;
  final ValueChanged<DateTimeRange?>? onDateRangeChanged;
  final VoidCallback? onClearFilters;
  final int? sortColumnIndex;
  final bool sortAscending;
  final int rowsPerPage;
  final bool? enablePagination;
  final double? maxBodyHeight;
  final Widget? footerTotals;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  State<ErpDataTable> createState() => _ErpDataTableState();
}

class _ErpDataTableState extends State<ErpDataTable> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _pageIndex = 0;
  late int _pageSize;

  @override
  void initState() {
    super.initState();
    _pageSize = widget.rowsPerPage;
  }

  @override
  void didUpdateWidget(covariant ErpDataTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    final totalPages = (_pageSize <= 0 || widget.rows.isEmpty)
        ? 1
        : (widget.rows.length / _pageSize).ceil();
    if (_pageIndex >= totalPages) {
      _pageIndex = totalPages - 1;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasToolbar =>
      widget.title != null ||
      widget.headerTrailing != null ||
      widget.onSearchChanged != null ||
      (widget.filters != null && widget.filters!.isNotEmpty) ||
      widget.onDateRangeChanged != null ||
      widget.onClearFilters != null;

  bool get _paginate => widget.enablePagination ?? (widget.rows.length > 25);

  @override
  Widget build(BuildContext context) {
    final totalRows = widget.rows.length;
    final visibleRows = _paginate && totalRows > 0
        ? widget.rows.skip(_pageIndex * _pageSize).take(_pageSize).toList()
        : widget.rows;
    final startIdx = totalRows == 0 ? 0 : (_pageIndex * _pageSize) + 1;
    final endIdx = totalRows == 0
        ? 0
        : ((_pageIndex * _pageSize) + visibleRows.length).clamp(0, totalRows);
    final totalPages = (_pageSize <= 0 || totalRows == 0)
        ? 1
        : (totalRows / _pageSize).ceil();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.mistBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_hasToolbar) _buildToolbar(context),
          if (widget.isLoading)
            _buildLoading()
          else if (widget.errorMessage != null)
            _buildError()
          else if (widget.rows.isEmpty)
            _buildEmpty()
          else
            _buildTableBody(visibleRows),
          if (_paginate || widget.footerTotals != null)
            _buildFooter(
              startIdx: startIdx,
              endIdx: endIdx,
              totalRows: totalRows,
              totalPages: totalPages,
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: AppPalette.surface,
        border: Border(bottom: BorderSide(color: AppPalette.mistBorder)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.title != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textPrimary,
                  ),
                ),
                if (widget.subtitle != null)
                  Text(
                    widget.subtitle!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.textSecondary,
                    ),
                  ),
              ],
            ),
          if (widget.onSearchChanged != null)
            SizedBox(
              width: 240,
              height: 40,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) {
                  setState(() => _pageIndex = 0);
                  widget.onSearchChanged!(v);
                },
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: AppPalette.tealDeep,
                  ),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _pageIndex = 0);
                            widget.onSearchChanged!('');
                          },
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: AppPalette.tealWash,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppPalette.mistBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppPalette.mistBorder),
                  ),
                ),
              ),
            ),
          if (widget.filters != null) ...widget.filters!,
          if (widget.onDateRangeChanged != null)
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  initialDateRange: widget.dateRange,
                );
                if (picked != null) {
                  setState(() => _pageIndex = 0);
                  widget.onDateRangeChanged!(picked);
                }
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                foregroundColor: AppPalette.tealDeep,
                side: const BorderSide(color: AppPalette.mistBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.date_range_outlined, size: 16),
              label: Text(
                widget.dateRange == null
                    ? 'Date range'
                    : '${widget.dateRange!.start.day}/${widget.dateRange!.start.month} – ${widget.dateRange!.end.day}/${widget.dateRange!.end.month}',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          if (widget.onClearFilters != null)
            TextButton(
              onPressed: () {
                _searchCtrl.clear();
                setState(() => _pageIndex = 0);
                widget.onClearFilters!();
              },
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.tealDeep,
                minimumSize: const Size(0, 40),
              ),
              child: const Text(
                'Clear all',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          if (widget.headerTrailing != null) widget.headerTrailing!,
        ],
      ),
    );
  }

  Widget _buildTableBody(List<DataRow> visibleRows) {
    DataTable buildTable({required bool headerOnly}) {
      return DataTable(
        headingRowColor: WidgetStatePropertyAll(widget.headingColor),
        headingRowHeight: headerOnly ? 46 : 0,
        dataRowMinHeight: 48,
        dataRowMaxHeight: 56,
        onSelectAll: headerOnly ? widget.onSelectAll : null,
        sortColumnIndex: widget.sortColumnIndex,
        sortAscending: widget.sortAscending,
        dividerThickness: 1,
        columnSpacing: 18,
        horizontalMargin: 16,
        headingTextStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          letterSpacing: 0.2,
          color: AppPalette.tealDeep,
        ),
        dataTextStyle: const TextStyle(
          fontSize: 12.5,
          color: AppPalette.textPrimary,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        columns: widget.columns,
        rows: headerOnly ? const [] : visibleRows,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveMinWidth = constraints.maxWidth > widget.minWidth
            ? constraints.maxWidth
            : widget.minWidth;

        // True sticky header: pinned header row + vertically scrolling body rows
        // sharing the same horizontal scroll viewport.
        if (widget.maxBodyHeight != null) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: effectiveMinWidth),
                  child: buildTable(headerOnly: true),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: effectiveMinWidth,
                    maxHeight: widget.maxBodyHeight!,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: effectiveMinWidth),
                      child: buildTable(headerOnly: false),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: effectiveMinWidth),
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(widget.headingColor),
              headingRowHeight: 46,
              dataRowMinHeight: 48,
              dataRowMaxHeight: 56,
              onSelectAll: widget.onSelectAll,
              sortColumnIndex: widget.sortColumnIndex,
              sortAscending: widget.sortAscending,
              dividerThickness: 1,
              columnSpacing: 18,
              horizontalMargin: 16,
              headingTextStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.2,
                color: AppPalette.tealDeep,
              ),
              dataTextStyle: const TextStyle(
                fontSize: 12.5,
                color: AppPalette.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              columns: widget.columns,
              rows: visibleRows,
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoading() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: List.generate(
          5,
          (i) => Container(
            height: 44,
            margin: EdgeInsets.only(bottom: i == 4 ? 0 : 8),
            decoration: BoxDecoration(
              color: AppPalette.skeleton,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 32,
            color: AppPalette.error,
          ),
          const SizedBox(height: 10),
          Text(
            widget.errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppPalette.textPrimary,
            ),
          ),
          if (widget.onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: widget.onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.table_rows_outlined,
            size: 34,
            color: AppPalette.textHint,
          ),
          const SizedBox(height: 10),
          Text(
            widget.emptyMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppPalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter({
    required int startIdx,
    required int endIdx,
    required int totalRows,
    required int totalPages,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: AppPalette.tealWash,
        border: Border(top: BorderSide(color: AppPalette.mistBorder)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.footerTotals != null)
            widget.footerTotals!
          else
            Text(
              'Showing $startIdx–$endIdx of $totalRows',
              style: const TextStyle(
                fontSize: 12,
                color: AppPalette.textSecondary,
                fontWeight: FontWeight.w500,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          if (_paginate)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.footerTotals != null) ...[
                  Text(
                    '$startIdx–$endIdx / $totalRows',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.textSecondary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                DropdownButton<int>(
                  value: const [10, 25, 50].contains(_pageSize) ? _pageSize : 25,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  items: const [
                    DropdownMenuItem(value: 10, child: Text('10 / page')),
                    DropdownMenuItem(value: 25, child: Text('25 / page')),
                    DropdownMenuItem(value: 50, child: Text('50 / page')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _pageSize = v;
                      _pageIndex = 0;
                    });
                  },
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Previous page',
                  onPressed: _pageIndex > 0
                      ? () => setState(() => _pageIndex -= 1)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  '${_pageIndex + 1} / $totalPages',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: 'Next page',
                  onPressed: _pageIndex + 1 < totalPages
                      ? () => setState(() => _pageIndex += 1)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Truncated table cell text with hover tooltip so long names never overflow.
class ErpTableText extends StatelessWidget {
  const ErpTableText(
    this.text, {
    super.key,
    this.maxWidth = 220,
    this.style,
    this.alignEnd = false,
  });

  final String text;
  final double maxWidth;
  final TextStyle? style;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: alignEnd ? TextAlign.right : TextAlign.left,
        style: style ??
            const TextStyle(
              fontSize: 12.5,
              color: AppPalette.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
      ),
    );
    if (text.length <= 24) return content;
    return Tooltip(message: text, child: content);
  }
}
