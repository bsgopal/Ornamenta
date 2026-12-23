import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/navigation/nav_helpers.dart';
import '../../../core/models/saved_address.dart';
import '../../../core/services/customer_address_service.dart';
import '../../../core/ui_messages.dart';
import '../../shell/site_footer.dart';

/// Enterprise Address Management Screen with 3-column grid, back/home navigation,
/// full Indian address form, and default delivery toggles.
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  final List<SavedAddress> _addresses = [];
  final CustomerAddressService _addressService = CustomerAddressService();
  late final StreamSubscription<Map<String, dynamic>> _realtimeSubscription;
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _realtimeSubscription = CustomerAddressService.realtimeEvents.listen(
      _applyRealtimeAddress,
    );
    _loadAddresses();
  }

  void _applyRealtimeAddress(Map<String, dynamic> event) {
    final type = event['type'];
    final payload = event['payload'];
    if (type is! String || payload is! Map || !mounted) return;
    final data = Map<String, dynamic>.from(payload);
    if (type == 'address.deleted') {
      final id = data['addressId']?.toString();
      if (id == null) return;
      setState(() => _addresses.removeWhere((address) => address.id == id));
      return;
    }
    if (type != 'address.created' && type != 'address.updated') return;
    final rawAddress = data['address'];
    if (rawAddress is! Map) return;
    final address = SavedAddress.fromJson(
      Map<String, dynamic>.from(rawAddress),
    );
    setState(() {
      if (address.isDefault) {
        for (var i = 0; i < _addresses.length; i++) {
          _addresses[i] = _addresses[i].copyWith(isDefault: false);
        }
      }
      final index = _addresses.indexWhere((item) => item.id == address.id);
      if (index == -1) {
        _addresses.add(address);
      } else {
        _addresses[index] = address;
      }
    });
  }

  @override
  void dispose() {
    _realtimeSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final addresses = await _addressService.list();
      if (!mounted) return;
      setState(() {
        _addresses
          ..clear()
          ..addAll(addresses);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static const List<String> _indianStates = [
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Assam',
    'Bihar',
    'Chhattisgarh',
    'Delhi NCR',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jharkhand',
    'Karnataka',
    'Kerala',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Odisha',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Telangana',
    'Tripura',
    'Uttar Pradesh',
    'Uttarakhand',
    'West Bengal',
  ];
  static const Map<String, String> _stateCodes = {
    'Andhra Pradesh': '37',
    'Arunachal Pradesh': '12',
    'Assam': '18',
    'Bihar': '10',
    'Chhattisgarh': '22',
    'Delhi NCR': '07',
    'Goa': '30',
    'Gujarat': '24',
    'Haryana': '06',
    'Himachal Pradesh': '02',
    'Jharkhand': '20',
    'Karnataka': '29',
    'Kerala': '32',
    'Madhya Pradesh': '23',
    'Maharashtra': '27',
    'Manipur': '14',
    'Meghalaya': '17',
    'Mizoram': '15',
    'Nagaland': '13',
    'Odisha': '21',
    'Punjab': '03',
    'Rajasthan': '08',
    'Sikkim': '11',
    'Tamil Nadu': '33',
    'Telangana': '36',
    'Tripura': '16',
    'Uttar Pradesh': '09',
    'Uttarakhand': '05',
    'West Bengal': '19',
  };

  Future<void> _openAddressModal({SavedAddress? editAddress}) async {
    final nameController = TextEditingController(text: editAddress?.name ?? '');
    final phoneController = TextEditingController(
      text: editAddress?.phone ?? '',
    );
    final pincodeController = TextEditingController(
      text: editAddress?.pincode ?? '',
    );
    final flatController = TextEditingController(text: editAddress?.flat ?? '');
    final areaController = TextEditingController(text: editAddress?.area ?? '');
    final landmarkController = TextEditingController(
      text: editAddress?.landmark ?? '',
    );
    final cityController = TextEditingController(text: editAddress?.city ?? '');

    var selectedLabel = editAddress?.label ?? 'Home';
    var selectedState = editAddress?.state ?? '';
    var isDefault = editAddress?.isDefault ?? (_addresses.isEmpty);

    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setModalState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: Colors.white,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF4FAF9),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFDDE7E6)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        editAddress == null
                            ? 'Add a new address'
                            : 'Edit address',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF141A1A),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 20,
                          color: Color(0xFF526160),
                        ),
                        onPressed: () => Navigator.pop(dialogContext, false),
                      ),
                    ],
                  ),
                ),

                // Form Scroll Area
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: Form(
                      key: formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Country
                          const Text(
                            'Country/Region',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF5F4),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFDDE7E6),
                              ),
                            ),
                            child: const Text(
                              'India',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF141A1A),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Full Name
                          const Text(
                            'Full name (First and last name)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: nameController,
                            style: const TextStyle(fontSize: 14),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Please enter a name'
                                : null,
                            decoration: _fieldDecoration(
                              'e.g. Priya Sharma or Chirag Jewellers',
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Mobile Number
                          const Text(
                            'Mobile number (10-digit number for delivery SMS & call)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: phoneController,
                            keyboardType: TextInputType.phone,
                            style: const TextStyle(fontSize: 14),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Please enter mobile number'
                                : null,
                            decoration: _fieldDecoration('e.g. 98765 43210'),
                          ),

                          const SizedBox(height: 14),

                          // Pincode & City Row
                          Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'PIN code',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: pincodeController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(fontSize: 14),
                                      validator: (v) =>
                                          v == null || v.trim().length < 6
                                          ? '6-digit PIN'
                                          : null,
                                      decoration: _fieldDecoration(
                                        '6 digits [0-9]',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Town / City',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: cityController,
                                      style: const TextStyle(fontSize: 14),
                                      validator: (v) =>
                                          v == null || v.trim().isEmpty
                                          ? 'City required'
                                          : null,
                                      decoration: _fieldDecoration(
                                        'e.g. Hyderabad / Bengaluru',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Flat, House no, Building
                          const Text(
                            'Flat, House no., Building, Company, Apartment',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: flatController,
                            style: const TextStyle(fontSize: 14),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Please enter house/flat details'
                                : null,
                            decoration: _fieldDecoration(
                              'e.g. Flat 302, Diamond Towers',
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Area, Street, Sector
                          const Text(
                            'Area, Street, Sector, Village',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: areaController,
                            style: const TextStyle(fontSize: 14),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Please enter area/street'
                                : null,
                            decoration: _fieldDecoration(
                              'e.g. MG Road, Near Jewellers Street',
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Landmark
                          const Text(
                            'Landmark (Optional)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: landmarkController,
                            style: const TextStyle(fontSize: 14),
                            decoration: _fieldDecoration(
                              'e.g. Near Metro Station / Behind Temple',
                            ),
                          ),

                          const SizedBox(height: 14),

                          // State Dropdown
                          const Text(
                            'State',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFDDE7E6),
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: selectedState.isEmpty
                                    ? null
                                    : selectedState,
                                hint: const Text('Select state'),
                                items: [
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text('Select state'),
                                  ),
                                  for (final st in _indianStates)
                                    DropdownMenuItem(
                                      value: st,
                                      child: Text(
                                        st,
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                ],
                                onChanged: (val) {
                                  if (val != null)
                                    setModalState(() => selectedState = val);
                                },
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Address Type Choice Chips
                          const Text(
                            'Address Type',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final opt in ['Home', 'Work', 'Other']) ...[
                                ChoiceChip(
                                  label: Text(opt),
                                  selected: selectedLabel == opt,
                                  selectedColor: const Color(0xFFFBF8F1),
                                  side: BorderSide(
                                    color: selectedLabel == opt
                                        ? const Color(0xFFD4AF37)
                                        : const Color(0xFFDDE7E6),
                                  ),
                                  labelStyle: TextStyle(
                                    color: selectedLabel == opt
                                        ? const Color(0xFF0D5C58)
                                        : const Color(0xFF475569),
                                    fontWeight: selectedLabel == opt
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                  onSelected: (_) =>
                                      setModalState(() => selectedLabel = opt),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Default Checkbox
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Make this my default delivery address',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF141A1A),
                              ),
                            ),
                            value: isDefault,
                            activeColor: const Color(0xFF0D5C58),
                            onChanged: (val) =>
                                setModalState(() => isDefault = val ?? false),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Footer Actions
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF4FAF9),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(12),
                    ),
                    border: Border(top: BorderSide(color: Color(0xFFDDE7E6))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: const Color(0xFF1C1B19),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        onPressed: () {
                          if (formKey.currentState?.validate() == true) {
                            Navigator.pop(dialogContext, true);
                          }
                        },
                        child: Text(
                          editAddress == null ? 'Add address' : 'Save changes',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true) {
      final phone = phoneController.text.trim().startsWith('+91')
          ? phoneController.text.trim()
          : '+91 ${phoneController.text.trim()}';

      try {
        final savedAddress = await _addressService.save(
          SavedAddress(
            id: editAddress?.id ?? '',
            label: selectedLabel,
            name: nameController.text.trim(),
            phone: phone.replaceAll(' ', ''),
            flat: flatController.text.trim(),
            area: [
              areaController.text.trim(),
              landmarkController.text.trim(),
            ].where((part) => part.isNotEmpty).join(', '),
            city: cityController.text.trim(),
            state: selectedState,
            stateCode: _stateCodes[selectedState] ?? '',
            pincode: pincodeController.text.trim(),
            isDefault: isDefault,
          ),
        );
        if (!mounted) return;
        setState(() {
          if (isDefault) {
            for (var i = 0; i < _addresses.length; i++) {
              _addresses[i] = _addresses[i].copyWith(isDefault: false);
            }
          }
          final idx = _addresses.indexWhere((a) => a.id == savedAddress.id);
          if (idx >= 0) {
            _addresses[idx] = savedAddress;
          } else {
            _addresses.add(savedAddress);
          }
        });
      } catch (error) {
        UiMessages.report('save address', error);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(UiMessages.saveFailed('Address'))),
          );
        }
      }
    }

    nameController.dispose();
    phoneController.dispose();
    pincodeController.dispose();
    flatController.dispose();
    areaController.dispose();
    landmarkController.dispose();
    cityController.dispose();
  }

  Future<void> _setDefault(SavedAddress addr) async {
    try {
      final saved = await _addressService.save(addr.copyWith(isDefault: true));
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _addresses.length; i++) {
          _addresses[i] = _addresses[i].copyWith(
            isDefault: _addresses[i].id == saved.id,
          );
        }
      });
    } catch (error) {
      UiMessages.report('set default address', error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(UiMessages.updateFailed('Default address'))),
        );
      }
    }
  }

  void _removeAddress(SavedAddress addr) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Address?'),
        content: Text(
          'Are you sure you want to remove "${addr.name} - ${addr.city}" from your saved addresses?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC0392B),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _addressService.remove(addr.id);
                if (!mounted) return;
                setState(() => _addresses.removeWhere((a) => a.id == addr.id));
              } catch (error) {
                UiMessages.report('remove address', error);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(UiMessages.removeFailed('Address'))),
                  );
                }
              }
            },
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF667574)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFDDE7E6)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFDDE7E6)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 1.5),
      ),
      isDense: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4FAF9),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Breadcrumbs: Your Account › Your Addresses
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InkWell(
                      onTap: () => navTo(context, '/app'),
                      child: const Text(
                        'Home',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF526160),
                        ),
                      ),
                    ),
                    const Text(
                      '  ›  ',
                      style: TextStyle(fontSize: 13, color: Color(0xFF667574)),
                    ),
                    InkWell(
                      onTap: () => navTo(context, '/profile'),
                      child: const Text(
                        'Your Account',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF526160),
                        ),
                      ),
                    ),
                    const Text(
                      '  ›  ',
                      style: TextStyle(fontSize: 13, color: Color(0xFF667574)),
                    ),
                    const Text(
                      'Your Addresses',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF141A1A),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Main Heading
                const Text(
                  'Your Addresses',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF141A1A),
                  ),
                ),

                const SizedBox(height: 20),

                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_loadError != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                      ),
                      title: const Text('Saved addresses could not be loaded'),
                      subtitle: Text(_loadError!),
                      trailing: TextButton(
                        onPressed: _loadAddresses,
                        child: const Text('Retry'),
                      ),
                    ),
                  ),

                // 3-Column Responsive Address Grid
                if (!_loading && _loadError == null)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final int cols = constraints.maxWidth > 900
                          ? 3
                          : constraints.maxWidth > 580
                          ? 2
                          : 1;

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 18,
                          mainAxisSpacing: 18,
                          childAspectRatio: cols == 1 ? 1.5 : 1.15,
                        ),
                        itemCount: _addresses.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            // Tile 0: + Add Address Dashed Card
                            return _buildAddAddressCard();
                          }
                          final addr = _addresses[index - 1];
                          return _buildAddressItemCard(addr);
                        },
                      );
                    },
                  ),
                const SizedBox(height: 48),

                // Global Site Footer
                const SiteFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddAddressCard() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => _openAddressModal(),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFDDE7E6), width: 1.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.add, size: 44, color: Color(0xFF667574)),
              SizedBox(height: 10),
              Text(
                'Add address',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF141A1A),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Add delivery address for orders & gifts',
                style: TextStyle(fontSize: 12, color: Color(0xFF526160)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddressItemCard(SavedAddress addr) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: addr.isDefault
              ? const Color(0xFFD4AF37)
              : const Color(0xFFDDE7E6),
          width: addr.isDefault ? 1.6 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Default Badge / Label Row
          Row(
            children: [
              if (addr.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF8F1),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFD4AF37)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 12,
                        color: Color(0xFF0D5C58),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Default: ${addr.label}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D5C58),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF5F4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    addr.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          // Recipient Name
          Text(
            addr.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF141A1A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),

          const SizedBox(height: 6),

          // Lines
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    addr.flat,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF334155),
                      height: 1.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    addr.area,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF334155),
                      height: 1.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (addr.landmark.isNotEmpty)
                    Text(
                      'Landmark: ${addr.landmark}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF526160),
                        height: 1.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  Text(
                    '${addr.city}, ${addr.state} ${addr.pincode}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF141A1A),
                      height: 1.3,
                    ),
                  ),
                  const Text(
                    'India',
                    style: TextStyle(fontSize: 12, color: Color(0xFF526160)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Phone: ${addr.phone}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF141A1A),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const Divider(height: 16, color: Color(0xFFDDE7E6)),

          // Actions Row: Edit | Remove | Set as default
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: () => _openAddressModal(editAddress: addr),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF0284C7),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const Text('  |  ', style: TextStyle(color: Color(0xFFDDE7E6))),
              InkWell(
                onTap: () => _removeAddress(addr),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'Remove',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFFDC2626),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (!addr.isDefault) ...[
                const Text('  |  ', style: TextStyle(color: Color(0xFFDDE7E6))),
                InkWell(
                  onTap: () => _setDefault(addr),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      'Set as Default',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF0284C7),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
