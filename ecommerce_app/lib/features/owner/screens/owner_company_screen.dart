import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';

class OwnerCompanyScreen extends StatefulWidget {
  const OwnerCompanyScreen({super.key});

  @override
  State<OwnerCompanyScreen> createState() => _OwnerCompanyScreenState();
}

class _OwnerCompanyScreenState extends State<OwnerCompanyScreen> {
  final _nameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _logoUrlCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  final _bisCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _bankCtrl = TextEditingController();
  final _accountCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _signatoryCtrl = TextEditingController();
  final _termsCtrl = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  bool _uploadingLogo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final erp = context.read<ErpStore>();
      await erp.fetchCompanySettings();
      if (mounted) _syncFromModel(erp.companySettings);
    });
  }

  void _syncFromModel(CompanySettingsModel s) {
    if (_loaded) return;
    _loaded = true;
    _nameCtrl.text = s.companyName;
    _taglineCtrl.text = s.tagline;
    _logoUrlCtrl.text = s.logoUrl;
    _addressCtrl.text = s.address;
    _cityCtrl.text = s.city;
    _stateCtrl.text = s.state;
    _pinCtrl.text = s.pincode;
    _gstinCtrl.text = s.gstin;
    _panCtrl.text = s.panNo;
    _bisCtrl.text = s.bisRegNo;
    _phoneCtrl.text = s.phone;
    _emailCtrl.text = s.email;
    _websiteCtrl.text = s.website;
    _bankCtrl.text = s.bankName;
    _accountCtrl.text = s.accountNo;
    _ifscCtrl.text = s.ifsc;
    _upiCtrl.text = s.upiId;
    _signatoryCtrl.text = s.signatoryLabel;
    _termsCtrl.text = s.termsAndConditions;
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl, _taglineCtrl, _logoUrlCtrl, _addressCtrl, _cityCtrl, _stateCtrl,
      _pinCtrl, _gstinCtrl, _panCtrl, _bisCtrl, _phoneCtrl, _emailCtrl, _websiteCtrl,
      _bankCtrl, _accountCtrl, _ifscCtrl, _upiCtrl, _signatoryCtrl, _termsCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickLogo(ImageSource source) async {
    setState(() => _uploadingLogo = true);
    try {
      final picker = ImagePicker();
      // A showroom has exactly one logo slot, but owners pick from the same
      // multi-select gallery as everywhere else — so accept several and keep
      // the first, rather than forcing a one-at-a-time picker.
      final String url;
      final int extra;
      if (source == ImageSource.gallery) {
        final picked = await UniversalMediaPicker.pick(
          allowMultiple: true,
          allowImages: true,
          allowVideos: false,
        );
        if (picked.isEmpty) return;
        url = await BinaryMediaService.uploadBytes(
          picked.first.bytes,
          picked.first.name,
          contentType: picked.first.contentType,
        );
        extra = picked.length - 1;
      } else {
        final picked = await picker.pickImage(
          source: source,
          imageQuality: 92,
        );
        if (picked == null) return;
        url = await BinaryMediaService.uploadBytes(
          await picked.readAsBytes(),
          picked.name,
        );
        extra = 0;
      }
      if (!mounted) return;
      setState(() => _logoUrlCtrl.text = url);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            extra > 0
                ? 'Used the first of $extra images as the showroom logo. '
                    'Click "Save Settings" to persist.'
                : 'Showroom logo uploaded. Click "Save Settings" to persist.',
          ),
        ),
      );
    } catch (e) {
      UiMessages.report('upload showroom logo', e);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't upload the showroom logo — check the file and try again."),
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final model = CompanySettingsModel(
        companyName: _nameCtrl.text.trim(),
        tagline: _taglineCtrl.text.trim(),
        logoUrl: _logoUrlCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        city: _cityCtrl.text.trim(),
        state: _stateCtrl.text.trim(),
        pincode: _pinCtrl.text.trim(),
        gstin: _gstinCtrl.text.trim().toUpperCase(),
        panNo: _panCtrl.text.trim().toUpperCase(),
        bisRegNo: _bisCtrl.text.trim().toUpperCase(),
        phone: _phoneCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        website: _websiteCtrl.text.trim(),
        bankName: _bankCtrl.text.trim(),
        accountNo: _accountCtrl.text.trim(),
        ifsc: _ifscCtrl.text.trim().toUpperCase(),
        upiId: _upiCtrl.text.trim(),
        signatoryLabel: _signatoryCtrl.text.trim(),
        termsAndConditions: _termsCtrl.text.trim(),
      );
      final ok = await context.read<ErpStore>().saveCompanySettings(model);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? UiMessages.saved('Company profile & invoice terms')
                : UiMessages.saveFailed('Company profile & invoice terms'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController ctrl, String label, {int maxLines = 1, String hint = ''}) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  Widget _responsiveRow(double width, List<Widget> children, {int desktopCols = 3}) {
    final cols = width >= 820 ? desktopCols : (width >= 520 ? 2 : 1);
    if (cols == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            children[i],
          ],
        ],
      );
    }
    final rows = <Widget>[];
    for (int i = 0; i < children.length; i += cols) {
      final slice = children.skip(i).take(cols).toList();
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int j = 0; j < cols; j++) ...[
              if (j > 0) const SizedBox(width: 14),
              Expanded(child: j < slice.length ? slice[j] : const SizedBox.shrink()),
            ],
          ],
        ),
      );
      if (i + cols < children.length) {
        rows.add(const SizedBox(height: 14));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _buildLogoPicker(double width) {
    final logoUrl = _logoUrlCtrl.text.trim();
    final isCompact = width < 640;

    final preview = Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: logoUrl.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: ProductImageTile(url: logoUrl, fit: BoxFit.contain),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.storefront_outlined, size: 28, color: Colors.grey.shade500),
                const SizedBox(height: 4),
                Text('No Logo', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ],
            ),
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Showroom Brand Logo',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Choose from your device folder, take a camera snapshot, or paste an image URL.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _uploadingLogo ? null : () => _pickLogo(ImageSource.gallery),
              icon: _uploadingLogo
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.folder_open_outlined, size: 18),
              label: const Text('Upload from Folder'),
            ),
            OutlinedButton.icon(
              onPressed: _uploadingLogo ? null : () => _pickLogo(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Camera'),
            ),
            if (logoUrl.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() => _logoUrlCtrl.clear()),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Remove'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _logoUrlCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Logo Image URL (or uploaded /api/images/...)',
            hintText: 'https://... or upload using the buttons above',
            prefixIcon: Icon(Icons.link, size: 18),
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                preview,
                const SizedBox(height: 12),
                controls,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                preview,
                const SizedBox(width: 16),
                Expanded(child: controls),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    if (!_loaded && !erp.companySettings.isEmpty) {
      _syncFromModel(erp.companySettings);
    }
    return Scaffold(
      appBar: AppBarWidget(
        title: 'Company Profile, Branding & Invoice Terms',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: const Text('Save Settings'),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final innerWidth = (constraints.maxWidth - 80).clamp(280.0, 1080.0);
          return SingleChildScrollView(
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
                              'Firm Identity & Tax Registration (Zero-Fallback Invoice Header)',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Every generated Invoice, Advance Receipt, Workshop Memo & Report strictly reads from these saved values. Empty fields remain blank with zero hardcoded defaults.',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                            const SizedBox(height: 16),
                            _buildLogoPicker(innerWidth),
                            const SizedBox(height: 16),
                            _responsiveRow(
                              innerWidth,
                              [
                                _field(_nameCtrl, 'Legal Company / Showroom Name *'),
                                _field(_taglineCtrl, 'Tagline / Subtitle'),
                              ],
                              desktopCols: 2,
                            ),
                            const SizedBox(height: 14),
                            _responsiveRow(
                              innerWidth,
                              [
                                _field(_gstinCtrl, 'GSTIN Number'),
                                _field(_panCtrl, 'PAN Number'),
                                _field(_bisCtrl, 'BIS Hallmark Reg No.'),
                              ],
                              desktopCols: 3,
                            ),
                            const SizedBox(height: 14),
                            _responsiveRow(
                              innerWidth,
                              [
                                _field(_phoneCtrl, 'Showroom Contact Phone'),
                                _field(_emailCtrl, 'Official Email'),
                                _field(_websiteCtrl, 'Website'),
                              ],
                              desktopCols: 3,
                            ),
                            const SizedBox(height: 14),
                            _field(_addressCtrl, 'Street Address', maxLines: 2),
                            const SizedBox(height: 14),
                            _responsiveRow(
                              innerWidth,
                              [
                                _field(_cityCtrl, 'City'),
                                _field(_stateCtrl, 'State'),
                                _field(_pinCtrl, 'Pincode'),
                              ],
                              desktopCols: 3,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Bank Settlement Details & Mandatory Invoice Terms & Conditions',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 16),
                            _responsiveRow(
                              innerWidth,
                              [
                                _field(_bankCtrl, 'Bank Name'),
                                _field(_accountCtrl, 'Account Number'),
                              ],
                              desktopCols: 2,
                            ),
                            const SizedBox(height: 14),
                            _responsiveRow(
                              innerWidth,
                              [
                                _field(_ifscCtrl, 'IFSC Code'),
                                _field(_upiCtrl, 'Merchant UPI ID'),
                                _field(_signatoryCtrl, 'Authorized Signatory Label'),
                              ],
                              desktopCols: 3,
                            ),
                            const SizedBox(height: 14),
                            _field(
                              _termsCtrl,
                              'Terms & Conditions (Rendered at Footer of ALL Invoices, Credit Notes & Receipts)',
                              maxLines: 5,
                              hint: '1. Goods once sold will be taken back at current bullion rate...\n2. Subject to local jurisdiction.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
