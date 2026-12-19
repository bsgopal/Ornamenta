import 'package:flutter/material.dart';

/// Dense, horizontally scrollable ERP Data Table with strict empty-state
/// rendering (never displays hardcoded or mock fallback rows).
class ErpDataTable extends StatelessWidget {
  const ErpDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.emptyMessage =
        'No records yet. Click "+ Add" or "Import Excel (.xlsx)" to begin.',
    this.headingColor = const Color(0xFFF6F4F0),
    this.minWidth = 760,
    this.onSelectAll,
  });

  final List<DataColumn> columns;
  final List<DataRow> rows;
  final String emptyMessage;
  final Color headingColor;
  final double minWidth;
  final ValueChanged<bool?>? onSelectAll;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.table_rows_outlined,
              size: 36,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 10),
            Text(
              emptyMessage,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: constraints.maxWidth > minWidth
                  ? constraints.maxWidth
                  : minWidth,
            ),
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(headingColor),
              dataRowMinHeight: 44,
              dataRowMaxHeight: 60,
              onSelectAll: onSelectAll,
              columnSpacing: 18,
              horizontalMargin: 16,
              headingTextStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: Color(0xFF380B13),
              ),
              dataTextStyle: const TextStyle(
                fontSize: 12.5,
                color: Colors.black87,
              ),
              columns: columns,
              rows: rows,
            ),
          ),
        ),
      ),
    );
  }
}
