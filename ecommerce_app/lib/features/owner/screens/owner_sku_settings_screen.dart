import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';

class OwnerSkuSettingsScreen extends StatefulWidget {
  const OwnerSkuSettingsScreen({super.key});

  @override
  State<OwnerSkuSettingsScreen> createState() => _OwnerSkuSettingsScreenState();
}

class _OwnerSkuSettingsScreenState extends State<OwnerSkuSettingsScreen> {
  String _skuFormatMode = 'alphanumeric';
  String _skuSeqMode = 'numeric';
  final _skuPatternCtrl = TextEditingController(text: '{METAL}-{ITEM}-{SEQ}');
  final _skuDelimCtrl = TextEditingController(text: '-');
  final _skuDigitsCtrl = TextEditingController(text: '4');
  final _skuStartCtrl = TextEditingController(text: '1');
  String _skuScope = 'per_metal_item';

  String _batchFormatMode = 'alphanumeric';
  String _batchSeqMode = 'numeric';
  final _batchPatternCtrl = TextEditingController(text: '{PREFIX}-{YY}{MM}{DD}-{SEQ}');
  final _batchPrefixCtrl = TextEditingController(text: 'BAT');
  final _batchDelimCtrl = TextEditingController(text: '-');
  final _batchDigitsCtrl = TextEditingController(text: '3');
  final _batchStartCtrl = TextEditingController(text: '1');
  String _batchResetScope = 'daily';

  final _custOrderPatternCtrl = TextEditingController(text: '{PREFIX}-{YYYY}-{RAND}');
  final _custOrderPrefixCtrl = TextEditingController(text: 'ORD');
  final _customOrderPatternCtrl = TextEditingController(
    text: '{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}',
  );
  final _customOrderPrefixCtrl = TextEditingController(text: 'CORD');
  final _kaarigarOrderPatternCtrl = TextEditingController(
    text: '{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}',
  );
  final _kaarigarOrderPrefixCtrl = TextEditingController(text: 'WO');
  final _erpOrderPatternCtrl = TextEditingController(text: '{PREFIX}-{YY}{MM}{DD}-{SEQ}');
  final _erpOrderPrefixCtrl = TextEditingController(text: 'ERP');
  final _erpOrderDigitsCtrl = TextEditingController(text: '4');
  final _erpOrderStartCtrl = TextEditingController(text: '1');
  String _erpOrderResetScope = 'daily';

  bool _loaded = false;
  bool _saving = false;

  static const _skuTokens = [
    '{METAL}', '{ITEM}', '{DESIGN}', '{BRAND}', '{PURITY}', '{FLOOR}', '{YY}', '{MM}', '{SEQ}',
  ];
  static const _batchTokens = [
    '{PREFIX}', '{YYYY}', '{YY}', '{MM}', '{DD}', '{USER}', '{FLOOR}', '{SEQ}',
  ];
  static const _customerOrderTokens = [
    '{PREFIX}', '{YYYY}', '{YY}', '{MM}', '{DD}', '{HH}', '{mm}', '{ss}', '{RAND}', '{SEQ}',
  ];
  static const _customOrderTokens = [
    '{PREFIX}', '{CUSTID}', '{YYYY}', '{YY}', '{MM}', '{DD}', '{HH}', '{mm}', '{ss}', '{RAND}', '{SEQ}',
  ];
  static const _kaarigarOrderTokens = [
    '{PREFIX}', '{KAARIGARID}', '{CUSTID}', '{YYYY}', '{YY}', '{MM}', '{DD}', '{HH}', '{mm}', '{ss}', '{RAND}', '{SEQ}',
  ];
  static const _erpOrderTokens = [
    '{PREFIX}', '{YYYY}', '{YY}', '{MM}', '{DD}', '{SEQ}', '{RAND}',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final erp = context.read<ErpStore>();
      await erp.fetchSkuBatchConfig();
      if (mounted) _load(erp.skuBatchConfig);
    });
  }

  void _load(SkuBatchConfigModel cfg) {
    if (_loaded) return;
    _loaded = true;
    setState(() {
      _skuFormatMode = cfg.skuFormatMode;
      _skuSeqMode = cfg.seqMode;
      _skuPatternCtrl.text = cfg.pattern;
      _skuDelimCtrl.text = cfg.delimiter;
      _skuDigitsCtrl.text = cfg.seqDigits.toString();
      _skuStartCtrl.text = cfg.startSeq.toString();
      _skuScope = cfg.scope;

      _batchFormatMode = cfg.batchFormatMode;
      _batchSeqMode = cfg.batchSeqMode;
      _batchPatternCtrl.text = cfg.batchPattern;
      _batchPrefixCtrl.text = cfg.batchPrefix;
      _batchDelimCtrl.text = cfg.batchDelimiter;
      _batchDigitsCtrl.text = cfg.batchSeqDigits.toString();
      _batchStartCtrl.text = cfg.batchStartSeq.toString();
      _batchResetScope = cfg.batchResetScope;

      _custOrderPatternCtrl.text = cfg.customerOrderPattern;
      _custOrderPrefixCtrl.text = cfg.customerOrderPrefix;
      _customOrderPatternCtrl.text = cfg.customOrderPattern;
      _customOrderPrefixCtrl.text = cfg.customOrderPrefix;
      _kaarigarOrderPatternCtrl.text = cfg.kaarigarOrderPattern;
      _kaarigarOrderPrefixCtrl.text = cfg.kaarigarOrderPrefix;
      _erpOrderPatternCtrl.text = cfg.erpOrderPattern;
      _erpOrderPrefixCtrl.text = cfg.erpOrderPrefix;
      _erpOrderDigitsCtrl.text = cfg.erpOrderSeqDigits.toString();
      _erpOrderStartCtrl.text = cfg.erpOrderStartSeq.toString();
      _erpOrderResetScope = cfg.erpOrderResetScope;
    });
  }

  @override
  void dispose() {
    for (final c in [
      _skuPatternCtrl, _skuDelimCtrl, _skuDigitsCtrl, _skuStartCtrl,
      _batchPatternCtrl, _batchPrefixCtrl, _batchDelimCtrl, _batchDigitsCtrl, _batchStartCtrl,
      _custOrderPatternCtrl, _custOrderPrefixCtrl,
      _customOrderPatternCtrl, _customOrderPrefixCtrl,
      _kaarigarOrderPatternCtrl, _kaarigarOrderPrefixCtrl,
      _erpOrderPatternCtrl, _erpOrderPrefixCtrl, _erpOrderDigitsCtrl, _erpOrderStartCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _previewSku() {
    final digits = (int.tryParse(_skuDigitsCtrl.text) ?? 4).clamp(1, 10);
    final seq = (int.tryParse(_skuStartCtrl.text) ?? 1).toString().padLeft(digits, '0');
    final now = DateTime.now();
    var out = _skuPatternCtrl.text
        .replaceAll('{METAL}', _skuFormatMode == 'numeric' ? '01' : 'GLD')
        .replaceAll('{ITEM}', _skuFormatMode == 'numeric' ? '02' : 'RNG')
        .replaceAll('{DESIGN}', _skuFormatMode == 'numeric' ? '03' : 'SOL')
        .replaceAll('{BRAND}', _skuFormatMode == 'numeric' ? '01' : 'AUR')
        .replaceAll('{PURITY}', '22K')
        .replaceAll('{FLOOR}', _skuFormatMode == 'numeric' ? '01' : 'FL1')
        .replaceAll('{YY}', now.year.toString().substring(2))
        .replaceAll('{MM}', now.month.toString().padLeft(2, '0'))
        .replaceAll('{SEQ}', seq);
    if (_skuDelimCtrl.text.isNotEmpty && _skuDelimCtrl.text != '-') {
      out = out.replaceAll('-', _skuDelimCtrl.text);
    }
    if (_skuFormatMode == 'numeric') {
      out = out.replaceAll(RegExp(r'[^0-9]'), '');
    }
    return out;
  }

  String _previewBatch() {
    final digits = (int.tryParse(_batchDigitsCtrl.text) ?? 3).clamp(1, 8);
    final seq = (int.tryParse(_batchStartCtrl.text) ?? 1).toString().padLeft(digits, '0');
    final now = DateTime.now();
    var out = _batchPatternCtrl.text
        .replaceAll('{PREFIX}', _batchPrefixCtrl.text.trim().toUpperCase())
        .replaceAll('{YYYY}', now.year.toString())
        .replaceAll('{YY}', now.year.toString().substring(2))
        .replaceAll('{MM}', now.month.toString().padLeft(2, '0'))
        .replaceAll('{DD}', now.day.toString().padLeft(2, '0'))
        .replaceAll('{USER}', _batchFormatMode == 'numeric' ? '' : 'OWN')
        .replaceAll('{FLOOR}', _batchFormatMode == 'numeric' ? '' : 'FL1')
        .replaceAll('{SEQ}', seq);
    if (_batchDelimCtrl.text.isNotEmpty && _batchDelimCtrl.text != '-') {
      out = out.replaceAll('-', _batchDelimCtrl.text);
    }
    if (_batchFormatMode == 'numeric') {
      out = out.replaceAll(RegExp(r'[^0-9]'), '');
    }
    return out;
  }

  String _previewOrderPattern({
    required String pattern,
    required String prefix,
    required String fallbackPrefix,
    int randDigits = 4,
  }) {
    final now = DateTime.now();
    final digits = (int.tryParse(_erpOrderDigitsCtrl.text) ?? 4).clamp(2, 10);
    final seq = (int.tryParse(_erpOrderStartCtrl.text) ?? 1).clamp(1, 999999).toString().padLeft(digits, '0');
    final cleanPrefix = prefix.trim().replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final activePrefix = cleanPrefix.isEmpty ? fallbackPrefix : cleanPrefix;
    final rand = 'A9F4B2'.substring(0, randDigits.clamp(3, 6));
    var out = pattern
        .replaceAll('{PREFIX}', activePrefix)
        .replaceAll('{CUSTID}', '71E63A')
        .replaceAll('{KAARIGARID}', 'KAR09')
        .replaceAll('{YYYY}', now.year.toString())
        .replaceAll('{YY}', now.year.toString().substring(2))
        .replaceAll('{MM}', now.month.toString().padLeft(2, '0'))
        .replaceAll('{DD}', now.day.toString().padLeft(2, '0'))
        .replaceAll('{HH}', now.hour.toString().padLeft(2, '0'))
        .replaceAll('{mm}', now.minute.toString().padLeft(2, '0'))
        .replaceAll('{ss}', now.second.toString().padLeft(2, '0'))
        .replaceAll('{SEQ}', seq)
        .replaceAll('{RAND}', rand);
    while (out.contains('--')) {
      out = out.replaceAll('--', '-');
    }
    return out.replaceAll(RegExp(r'^-+|-+$'), '').toUpperCase();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final cfg = SkuBatchConfigModel(
        skuFormatMode: _skuFormatMode,
        seqMode: _skuSeqMode,
        pattern: _skuPatternCtrl.text.trim(),
        delimiter: _skuDelimCtrl.text,
        seqDigits: (int.tryParse(_skuDigitsCtrl.text) ?? 4).clamp(1, 10),
        startSeq: int.tryParse(_skuStartCtrl.text) ?? 1,
        scope: _skuScope,
        batchFormatMode: _batchFormatMode,
        batchSeqMode: _batchSeqMode,
        batchPattern: _batchPatternCtrl.text.trim(),
        batchPrefix: _batchPrefixCtrl.text.trim(),
        batchDelimiter: _batchDelimCtrl.text,
        batchSeqDigits: (int.tryParse(_batchDigitsCtrl.text) ?? 3).clamp(1, 8),
        batchStartSeq: int.tryParse(_batchStartCtrl.text) ?? 1,
        batchResetScope: _batchResetScope,
        customerOrderPattern: _custOrderPatternCtrl.text.trim(),
        customerOrderPrefix: _custOrderPrefixCtrl.text.trim(),
        customOrderPattern: _customOrderPatternCtrl.text.trim(),
        customOrderPrefix: _customOrderPrefixCtrl.text.trim(),
        kaarigarOrderPattern: _kaarigarOrderPatternCtrl.text.trim(),
        kaarigarOrderPrefix: _kaarigarOrderPrefixCtrl.text.trim(),
        erpOrderPattern: _erpOrderPatternCtrl.text.trim(),
        erpOrderPrefix: _erpOrderPrefixCtrl.text.trim(),
        erpOrderSeqDigits: (int.tryParse(_erpOrderDigitsCtrl.text) ?? 4).clamp(2, 10),
        erpOrderStartSeq: (int.tryParse(_erpOrderStartCtrl.text) ?? 1).clamp(1, 999999),
        erpOrderResetScope: _erpOrderResetScope,
      );
      final ok = await context.read<ErpStore>().saveSkuBatchConfig(cfg);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? UiMessages.saved('SKU, batch & order numbering rules')
                : UiMessages.saveFailed('SKU, batch & order numbering rules'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildOrderNumberCard({
    required String title,
    required String subtitle,
    required List<String> tokens,
    required TextEditingController patternCtrl,
    required TextEditingController prefixCtrl,
    required String patternLabel,
    required String previewLabel,
    required String previewValue,
    required IconData previewIcon,
    bool showSequenceSettings = false,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: tokens
                  .map(
                    (tok) => ActionChip(
                      label: Text(
                        tok,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      onPressed: () {
                        setState(() {
                          final cur = patternCtrl.text;
                          patternCtrl.text = cur.isEmpty ? tok : '$cur-$tok';
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 400,
                  child: TextField(
                    controller: patternCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: patternLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: prefixCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Prefix',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                if (showSequenceSettings) ...[
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _erpOrderDigitsCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Seq Digits',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _erpOrderStartCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Start Seq #',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _erpOrderResetScope,
                      decoration: const InputDecoration(
                        labelText: 'Reset Sequence',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'daily', child: Text('Daily Reset')),
                        DropdownMenuItem(value: 'monthly', child: Text('Monthly Reset')),
                        DropdownMenuItem(value: 'global', child: Text('Never Reset')),
                      ],
                      onChanged: (v) => setState(() => _erpOrderResetScope = v ?? 'daily'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6EE),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD4AF37)),
              ),
              child: Row(
                children: [
                  Icon(previewIcon, size: 20, color: const Color(0xFF380B13)),
                  const SizedBox(width: 10),
                  Text('$previewLabel: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Flexible(
                    child: SelectableText(
                      previewValue,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: 1.1,
                        color: Color(0xFF380B13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarWidget(
        title: 'SKU, Batch & Order Numbering Studio',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('Save Generator Rules'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '1. SKU ID Generator (Numeric 0-9 OR Alphanumeric A-Z + 0-9)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Locked (read-only) SKU IDs auto-generate from these tokens as soon as you pick Metal & Item on the Stock Add screen.',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'alphanumeric', label: Text('Alphanumeric (A-Z, 0-9)')),
                                ButtonSegment(value: 'numeric', label: Text('Numeric Only (0-9)')),
                              ],
                              selected: {_skuFormatMode},
                              onSelectionChanged: (v) => setState(() => _skuFormatMode = v.first),
                            ),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'numeric', label: Text('Seq: 0001..9999')),
                                ButtonSegment(value: 'base36', label: Text('Seq: Base-36 (A-Z0-9)')),
                              ],
                              selected: {_skuSeqMode},
                              onSelectionChanged: (v) => setState(() => _skuSeqMode = v.first),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _skuTokens.map((tok) => ActionChip(
                            label: Text(tok, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                            onPressed: () {
                              setState(() {
                                final cur = _skuPatternCtrl.text;
                                _skuPatternCtrl.text = cur.isEmpty ? tok : '$cur${_skuDelimCtrl.text}$tok';
                              });
                            },
                          )).toList(),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 360,
                              child: TextField(
                                controller: _skuPatternCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Custom SKU Pattern',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: _skuDelimCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Separator',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _skuDigitsCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Seq Digits',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _skuStartCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Start Seq #',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 240,
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: _skuScope,
                                decoration: const InputDecoration(
                                  labelText: 'Counter Scope',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'per_metal_item', child: Text('Per Metal + Item')),
                                  DropdownMenuItem(value: 'per_metal', child: Text('Per Metal')),
                                  DropdownMenuItem(value: 'global', child: Text('Global Sequence')),
                                ],
                                onChanged: (v) => setState(() => _skuScope = v ?? 'per_metal_item'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAF6EE),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFD4AF37)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.qr_code_2, size: 20, color: Color(0xFF380B13)),
                              const SizedBox(width: 10),
                              const Text('Live Sample SKU: ', style: TextStyle(fontWeight: FontWeight.w600)),
                              SelectableText(
                                _previewSku(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  letterSpacing: 1.1,
                                  color: Color(0xFF380B13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '2. Auto-Generated Stock Batch ID Format',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Every stock-entry session auto-generates an immutable Batch ID using this rule, attributing pieces & weight per logged-in user.',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'alphanumeric', label: Text('Alphanumeric Batch')),
                                ButtonSegment(value: 'numeric', label: Text('Numeric Batch (0-9)')),
                              ],
                              selected: {_batchFormatMode},
                              onSelectionChanged: (v) => setState(() => _batchFormatMode = v.first),
                            ),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'numeric', label: Text('Seq: 001..999')),
                                ButtonSegment(value: 'base36', label: Text('Seq: Base-36')),
                              ],
                              selected: {_batchSeqMode},
                              onSelectionChanged: (v) => setState(() => _batchSeqMode = v.first),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _batchTokens.map((tok) => ActionChip(
                            label: Text(tok, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                            onPressed: () {
                              setState(() {
                                final cur = _batchPatternCtrl.text;
                                _batchPatternCtrl.text = cur.isEmpty ? tok : '$cur${_batchDelimCtrl.text}$tok';
                              });
                            },
                          )).toList(),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 340,
                              child: TextField(
                                controller: _batchPatternCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Batch Pattern',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _batchPrefixCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Prefix',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: _batchDelimCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Separator',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: _batchDigitsCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Seq Digits',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 180,
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: _batchResetScope,
                                decoration: const InputDecoration(
                                  labelText: 'Reset Sequence',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'daily', child: Text('Daily Reset')),
                                  DropdownMenuItem(value: 'monthly', child: Text('Monthly Reset')),
                                  DropdownMenuItem(value: 'global', child: Text('Never Reset')),
                                ],
                                onChanged: (v) => setState(() => _batchResetScope = v ?? 'daily'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAF6EE),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFD4AF37)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.layers_outlined, size: 20, color: Color(0xFF380B13)),
                              const SizedBox(width: 10),
                              const Text('Live Sample Batch ID: ', style: TextStyle(fontWeight: FontWeight.w600)),
                              SelectableText(
                                _previewBatch(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  letterSpacing: 1.1,
                                  color: Color(0xFF380B13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _buildOrderNumberCard(
                  title: '3. Internal ERP Master Order # Format (Linked 3-Way Key)',
                  subtitle:
                      'Sequential internal ERP tracking number shown ONLY on ERP Admin screens. Links Customer Order # and Kaarigar Order # together.',
                  tokens: _erpOrderTokens,
                  patternCtrl: _erpOrderPatternCtrl,
                  prefixCtrl: _erpOrderPrefixCtrl,
                  patternLabel: 'ERP Order Pattern',
                  previewLabel: 'Live Sample ERP Order #',
                  previewValue: _previewOrderPattern(
                    pattern: _erpOrderPatternCtrl.text,
                    prefix: _erpOrderPrefixCtrl.text,
                    fallbackPrefix: 'ERP',
                    randDigits: 4,
                  ),
                  previewIcon: Icons.hub_outlined,
                  showSequenceSettings: true,
                ),
                const SizedBox(height: 18),
                _buildOrderNumberCard(
                  title: '4. Customer Order # Format (Checkout & Reservations)',
                  subtitle:
                      'Visible to the Customer and linked in ERP. Uses non-sequential tokens ({RAND}) by default so shoppers cannot infer store volume.',
                  tokens: _customerOrderTokens,
                  patternCtrl: _custOrderPatternCtrl,
                  prefixCtrl: _custOrderPrefixCtrl,
                  patternLabel: 'Customer Order Pattern',
                  previewLabel: 'Live Sample Customer Order #',
                  previewValue: _previewOrderPattern(
                    pattern: _custOrderPatternCtrl.text,
                    prefix: _custOrderPrefixCtrl.text,
                    fallbackPrefix: 'ORD',
                    randDigits: 6,
                  ),
                  previewIcon: Icons.shopping_bag_outlined,
                ),
                const SizedBox(height: 18),
                _buildOrderNumberCard(
                  title: '5. Customer Custom Design Order # Format',
                  subtitle:
                      'Includes Customer token ({CUSTID}) and timestamp so bespoke requests stay traceable without revealing ERP order volume.',
                  tokens: _customOrderTokens,
                  patternCtrl: _customOrderPatternCtrl,
                  prefixCtrl: _customOrderPrefixCtrl,
                  patternLabel: 'Custom Order Pattern',
                  previewLabel: 'Live Sample Custom Order #',
                  previewValue: _previewOrderPattern(
                    pattern: _customOrderPatternCtrl.text,
                    prefix: _customOrderPrefixCtrl.text,
                    fallbackPrefix: 'CORD',
                    randDigits: 4,
                  ),
                  previewIcon: Icons.auto_awesome_outlined,
                ),
                const SizedBox(height: 18),
                _buildOrderNumberCard(
                  title: '6. Kaarigar / Workshop Order # Format',
                  subtitle:
                      'Visible to assigned Kaarigars (with customer identity & ERP tracking scrubbed on the Kaarigar portal) and linked 3-way inside ERP.',
                  tokens: _kaarigarOrderTokens,
                  patternCtrl: _kaarigarOrderPatternCtrl,
                  prefixCtrl: _kaarigarOrderPrefixCtrl,
                  patternLabel: 'Kaarigar Order Pattern',
                  previewLabel: 'Live Sample Kaarigar Order #',
                  previewValue: _previewOrderPattern(
                    pattern: _kaarigarOrderPatternCtrl.text,
                    prefix: _kaarigarOrderPrefixCtrl.text,
                    fallbackPrefix: 'WO',
                    randDigits: 3,
                  ),
                  previewIcon: Icons.handyman_outlined,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
