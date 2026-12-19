import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/cms.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/ui_messages.dart';

/// Admin Customer Onboarding Screen (Closed-Gate B2B Access).
///
/// Only Super Admins / Store Admins can create and onboard verified retail jewellers.
/// Once created, the retailer is granted access to wholesale price tiers and catalogs.
class OwnerCustomerFormScreen extends StatefulWidget {
  const OwnerCustomerFormScreen({super.key, this.customerId});

  final String? customerId;

  @override
  State<OwnerCustomerFormScreen> createState() => _OwnerCustomerFormScreenState();
}

class _OwnerCustomerFormScreenState extends State<OwnerCustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _firmName = TextEditingController();
  final _contactPerson = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _gstin = TextEditingController();
  final _pan = TextEditingController();
  final _creditLimit = TextEditingController();
  final _makingDiscount = TextEditingController();

  String _tier = 'Tier 1 Wholesaler';
  String _creditTerms = 'Net 15 Days';
  String _status = 'Active';
  bool _sendInvite = true;
  bool _saving = false;

  ShopCustomer? _existing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_existing == null && widget.customerId != null) {
      final store = context.read<CommerceStore>();
      final found = store.customerById(widget.customerId!);
      if (found != null) {
        _existing = found;
        _firmName.text = found.firmName.isNotEmpty ? found.firmName : found.name;
        _contactPerson.text = found.name;
        _phone.text = found.phone;
        _email.text = found.email;
        _gstin.text = found.gstin;
        _pan.text = found.pan;
        _creditLimit.text = '${found.creditLimit}';
        _makingDiscount.text = '${found.makingDiscountPercent}';
        _tier = found.tier;
        _creditTerms = found.creditTerms;
        _status = found.status;
      }
    }
  }

  @override
  void dispose() {
    _firmName.dispose();
    _contactPerson.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _gstin.dispose();
    _pan.dispose();
    _creditLimit.dispose();
    _makingDiscount.dispose();
    super.dispose();
  }

  String _stateFromGstin(String gstin) {
    if (gstin.length < 2) return '';
    final code = gstin.substring(0, 2);
    const stateMap = {
      '33': 'Tamil Nadu',
      '29': 'Karnataka',
      '32': 'Kerala',
      '37': 'Andhra Pradesh',
      '36': 'Telangana',
      '27': 'Maharashtra',
      '24': 'Gujarat',
      '07': 'Delhi',
      '09': 'Uttar Pradesh',
      '19': 'West Bengal',
      '08': 'Rajasthan',
    };
    return stateMap[code] ?? 'State Code $code';
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    final store = context.read<CommerceStore>();

    final id = _existing?.id ?? 'cus-${DateTime.now().millisecondsSinceEpoch}';
    final customer = ShopCustomer(
      id: id,
      name: _contactPerson.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      firmName: _firmName.text.trim(),
      gstin: _gstin.text.trim().toUpperCase(),
      pan: _pan.text.trim().toUpperCase(),
      tier: _tier,
      creditLimit: int.tryParse(_creditLimit.text.trim()) ?? 1000000,
      creditTerms: _creditTerms,
      makingDiscountPercent: double.tryParse(_makingDiscount.text.trim()) ?? 0.0,
      status: _status,
      joinedAt: _existing?.joinedAt ?? DateTime.now(),
      points: _existing?.points ?? 0,
    );

    store.saveCustomer(customer);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _existing != null
              ? UiMessages.updated(customer.firmName)
              : UiMessages.created(customer.firmName),
        ),
        backgroundColor: const Color(0xFF1E8E3E),
      ),
    );

    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    const spacing = 16.0;
    final isDesktop = Responsive.isDesktop(context);

    return Scaffold(
      backgroundColor: AppPalette.surfaceMuted,
      appBar: AppBarWidget(
        title: _existing == null ? 'Onboard B2B Retailer' : 'Edit Customer',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check, size: 18),
              label: Text(_existing == null ? 'Onboard Retailer' : 'Save Changes'),
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.textPrimary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1360),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Notice Header
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppPalette.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppPalette.goldDark.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppPalette.goldDark.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.security_outlined, color: AppPalette.goldDark, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Closed-Gate B2B Access Control',
                                style: AppTypography.title.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Only verified jewellers onboarded here can access wholesale prices, rate cuts, and trade catalogs.',
                                style: AppTypography.caption.copyWith(color: AppPalette.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: spacing),

                  // Section 1: Business Profile
                  _buildCard(
                    title: '1. Business Profile',
                    subtitle: 'Showroom trade name and primary contact person',
                    children: [
                      AppTextField(
                        controller: _firmName,
                        label: 'Jewellery Firm / Store Name',
                        hint: 'Sri Balaji Jewellers Pvt Ltd',
                        prefixIcon: const Icon(Icons.storefront_outlined),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter firm name' : null,
                      ),
                      const SizedBox(height: spacing),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _contactPerson,
                              label: 'Contact Person Name',
                              hint: 'Ramesh Kumar',
                              prefixIcon: const Icon(Icons.person_outline),
                              validator: (v) => (v ?? '').trim().isEmpty ? 'Enter contact name' : null,
                            ),
                          ),
                          const SizedBox(width: spacing),
                          Expanded(
                            child: AppTextField(
                              controller: _phone,
                              label: 'Mobile Number (Login ID)',
                              hint: '98450 12345',
                              prefixIcon: const Icon(Icons.phone_outlined),
                              keyboardType: TextInputType.phone,
                              validator: (v) => (v ?? '').trim().length < 10 ? 'Enter 10-digit mobile' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: spacing),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _email,
                              label: 'Official Email',
                              hint: 'billing@sribalaji.com',
                              prefixIcon: const Icon(Icons.email_outlined),
                              keyboardType: TextInputType.emailAddress,
                            ),
                          ),
                          const SizedBox(width: spacing),
                          Expanded(
                            child: AppTextField(
                              controller: _address,
                              label: 'Showroom Address & City',
                              hint: 'Car Street, Coimbatore, TN',
                              prefixIcon: const Icon(Icons.location_on_outlined),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: spacing),

                  // Section 2: Statutory & KYC
                  _buildCard(
                    title: '2. Statutory & Tax Registration (GSTIN & PAN)',
                    subtitle: 'Legal tax compliance for B2B GST Invoicing',
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: AppTextField(
                              controller: _gstin,
                              label: 'GSTIN Number (15 Digits)',
                              hint: '33AAAAA0000A1Z5',
                              prefixIcon: const Icon(Icons.receipt_long_outlined),
                              textCapitalization: TextCapitalization.characters,
                              onChanged: (_) => setState(() {}),
                              validator: (v) {
                                final val = (v ?? '').trim();
                                if (val.isEmpty) return 'Enter GSTIN';
                                if (val.length != 15) return 'Must be 15 characters';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: spacing),
                          Expanded(
                            flex: 2,
                            child: AppTextField(
                              controller: _pan,
                              label: 'Firm PAN Number (10 Digits)',
                              hint: 'AAAAA0000A',
                              prefixIcon: const Icon(Icons.badge_outlined),
                              textCapitalization: TextCapitalization.characters,
                              validator: (v) {
                                final val = (v ?? '').trim();
                                if (val.isNotEmpty && val.length != 10) return 'Must be 10 characters';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_gstin.text.trim().length >= 2) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.check_circle_outline, size: 16, color: Color(0xFF1E8E3E)),
                            const SizedBox(width: 6),
                            Text(
                              'Auto-Detected State: ${_stateFromGstin(_gstin.text.trim())}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E8E3E),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: spacing),

                  // Section 3: Commercial Terms & Credit
                  _buildCard(
                    title: '3. Commercial Terms & Wholesale Credit Limits',
                    subtitle: 'Assign pricing tiers and credit settlement models',
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: SearchableComboBox<String>(
                              label: 'Assigned Wholesale Price Tier',
                              hint: 'Select pricing tier',
                              selectedValue: _tier,
                              items: const [
                                ComboBoxItem(value: 'Tier 1 Wholesaler', label: 'Tier 1 Wholesaler', subtitle: 'Base wholesale margins'),
                                ComboBoxItem(value: 'Tier 2 Regional Retailer', label: 'Tier 2 Regional Retailer', subtitle: 'Standard trade rates'),
                                ComboBoxItem(value: 'VIP Gold Partner', label: 'VIP Gold Partner', subtitle: 'Special preferred making rates'),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _tier = v);
                              },
                            ),
                          ),
                          const SizedBox(width: spacing),
                          Expanded(
                            child: SearchableComboBox<String>(
                              label: 'Payment & Settlement Terms',
                              hint: 'Select payment terms',
                              selectedValue: _creditTerms,
                              items: const [
                                ComboBoxItem(value: 'Net 7 Days', label: 'Net 7 Days'),
                                ComboBoxItem(value: 'Net 15 Days', label: 'Net 15 Days'),
                                ComboBoxItem(value: 'Net 30 Days', label: 'Net 30 Days'),
                                ComboBoxItem(value: 'Metal-to-Metal Settlement', label: 'Metal-to-Metal Settlement', subtitle: 'Pure gold bullion advance'),
                                ComboBoxItem(value: '100% Advance Payment', label: '100% Advance Payment'),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _creditTerms = v);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: spacing),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _creditLimit,
                              label: 'Credit Limit (₹ INR)',
                              hint: 'e.g. 10,00,000',
                              prefixText: '₹ ',
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            ),
                          ),
                          const SizedBox(width: spacing),
                          Expanded(
                            child: AppTextField(
                              controller: _makingDiscount,
                              label: 'Making Charge Discount (%)',
                              hint: 'e.g. 5.0',
                              suffixIcon: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text(
                                  '% OFF',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: spacing),
                      SearchableComboBox<String>(
                        label: 'Account Status',
                        hint: 'Select status',
                        selectedValue: _status,
                        items: const [
                          ComboBoxItem(value: 'Active', label: 'Active', subtitle: 'Authorized for full wholesale ordering', badge: 'Active'),
                          ComboBoxItem(value: 'Under Verification', label: 'Under Verification', subtitle: 'Pending document KYC'),
                          ComboBoxItem(value: 'Suspended', label: 'Suspended', subtitle: 'Hold ordering permissions'),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: spacing),

                  // Section 4: Invitation & Credentials
                  _buildCard(
                    title: '4. Account Activation',
                    subtitle: 'Notify retailer with login access instructions',
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Send WhatsApp / SMS Activation Invite', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: const Text('Sends login portal link and temporary OTP credentials to the mobile number', style: TextStyle(fontSize: 12)),
                        value: _sendInvite,
                        activeColor: AppPalette.goldDark,
                        onChanged: (val) => setState(() => _sendInvite = val),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Bottom Action
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.textPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      _existing == null ? 'Onboard B2B Retailer & Activate Access' : 'Save Changes',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.title.copyWith(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(subtitle, style: AppTypography.caption.copyWith(color: AppPalette.textSecondary)),
          const Divider(height: 24, color: AppPalette.hairline),
          ...children,
        ],
      ),
    );
  }
}
