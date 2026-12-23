import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/business_config.dart';
import '../../../core/models/user.dart';
import '../../config/providers/business_config_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/role_selector.dart';

/// Entry point for both roles.
///
/// The role chosen here decides which navigation tree the router will allow,
/// so a seller never sees the shopping tabs and a buyer never sees the seller
/// console.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  UserRole _role = UserRole.customer;
  bool _otpSent = false;
  bool _busy = false;
  String? _formError;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  BusinessConfig get _config => context.read<BusinessConfigProvider>().config;

  Future<void> _sendOtp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    auth.clearSessionExpiredMessage();
    setState(() {
      _busy = true;
      _formError = null;
    });

    final String? error;
    if (auth.requireBackendUserCheck) {
      error = await auth.requestOtpFromBackend(
        _phoneController.text,
        role: _role,
      );
    } else {
      error = auth.sendOtp(_phoneController.text);
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _otpSent = false;
        _formError = error;
      });
      return;
    }
    setState(() {
      _busy = false;
      _otpSent = true;
      _otpController.clear();
    });
  }

  Future<void> _verify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    final error = await auth.verifyOtp(
      _phoneController.text,
      _otpController.text,
      role: _role,
    );
    if (error != null) {
      setState(() => _formError = error);
      return;
    }
    setState(() => _formError = null);
    _goHome();
  }

  Future<void> _skip() async {
    final auth = context.read<AuthProvider>();
    auth.signInAsDemo(_role);
    await auth.flush();
    if (!mounted) return;
    _goHome();
  }

  void _goHome() {
    final auth = context.read<AuthProvider>();
    context.go(auth.homePath);
  }

  void _switchRole(UserRole role) {
    if (_role == role) return;
    context.read<AuthProvider>().clearSessionExpiredMessage();
    setState(() {
      _role = role;
      _formError = null;
      _otpSent = false;
      _otpController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    final isWide = Responsive.isDesktop(context);

    return Scaffold(
      backgroundColor: AppPalette.surfaceMuted,
      body: SafeArea(
        child: isWide
            ? Row(
                children: [
                  Expanded(flex: 1, child: _BrandPanel(config: config)),
                  Expanded(
                    flex: 1,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: _buildForm(context, config),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                padding: Responsive.padding(context),
                child: _buildMobileForm(context, config),
              ),
      ),
    );
  }

  Widget _buildMobileForm(BuildContext context, BusinessConfig config) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppPalette.border),
                ),
                child: Icon(config.icon, color: AppPalette.goldDark, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      config.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title.copyWith(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'FINE JEWELLERY',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.7,
                        color: AppPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.verified_outlined,
                color: AppPalette.goldDark,
                size: 19,
              ),
            ],
          ),
        ),
        Container(
          height: Responsive.isTablet(context) ? 218 : 202,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppPalette.surfaceMuted,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 2, 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'THE ART OF GOLD',
                        style: TextStyle(
                          color: AppPalette.textSecondary,
                          fontSize: 9,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Gold, made\npersonal.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.display.copyWith(
                          fontSize: 20,
                          height: 1.06,
                          color: AppPalette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(flex: 7, child: _JewelleryGallery(config: config)),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Text(
          _otpSent ? 'Verify your number' : 'Welcome back',
          style: AppTypography.headline.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w500,
            color: AppPalette.textPrimary,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _otpSent
              ? 'Enter the code sent to ${_phoneController.text}'
              : 'Sign in to discover your next favourite piece.',
          style: AppTypography.body.copyWith(
            fontSize: 13,
            color: AppPalette.textSecondary,
          ),
        ),
        const SizedBox(height: 15),
        _buildForm(context, config, framed: false),
      ],
    );
  }

  Widget _buildForm(
    BuildContext context,
    BusinessConfig config, {
    bool framed = true,
  }) {
    final spacing = Responsive.spacing(context, mobile: 16);
    return Center(
      child: ConstrainedBox(
        // Keeps the column readable on ultrawide monitors.
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          padding: EdgeInsets.all(
            framed ? (Responsive.isDesktop(context) ? 30 : 18) : 0,
          ),
          decoration: BoxDecoration(
            color: framed ? AppPalette.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            border: framed ? Border.all(color: AppPalette.border) : null,
            boxShadow: framed
                ? const [
                    BoxShadow(
                      color: Color(0x180D0B08),
                      blurRadius: 28,
                      offset: Offset(0, 12),
                    ),
                  ]
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: framed && Responsive.isDesktop(context) ? 18 : 0,
              vertical: framed ? Responsive.spacing(context, mobile: 8) : 0,
            ),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (framed && !_otpSent) ...[
                    Text(
                      'THE DOOR TO YOUR COLLECTION',
                      style: AppTypography.overline.copyWith(
                        color: AppPalette.goldDark,
                        fontSize: 9,
                        letterSpacing: 1.6,
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (framed) ...[
                    Text(
                      _otpSent ? 'Enter the code' : 'Welcome back',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headline.copyWith(
                        fontSize: Responsive.fontSize(context, mobile: 27),
                        fontWeight: FontWeight.w400,
                        letterSpacing: -.6,
                      ),
                    ),
                    SizedBox(height: Responsive.spacing(context, mobile: 6)),
                    Text(
                      _otpSent
                          ? context.read<AuthProvider>().requireBackendUserCheck
                                ? 'Use the development code for ${_phoneController.text}'
                                : 'Enter the demo code for ${_phoneController.text}'
                          : 'Sign in, or explore the collection as a guest.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, mobile: 13),
                        color: AppPalette.textSecondary,
                      ),
                    ),
                    SizedBox(height: Responsive.spacing(context, mobile: 12)),
                  ],
                  if (context.watch<AuthProvider>().sessionExpiredMessage !=
                      null) ...[
                    Container(
                      key: const ValueKey('login-session-expired-banner'),
                      margin: EdgeInsets.only(bottom: spacing),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppPalette.tealSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppPalette.tealAqua),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.timer_off_outlined,
                            size: 18,
                            color: AppPalette.tealDeep,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context
                                  .watch<AuthProvider>()
                                  .sessionExpiredMessage!,
                              style: const TextStyle(
                                color: AppPalette.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  RoleSelector(
                    role: _role,
                    enabled: !_busy,
                    config: config,
                    caption: 'CONTINUE AS',
                    onChanged: _switchRole,
                  ),
                  SizedBox(height: spacing),
                  if (!_otpSent) ...[
                    AppTextField(
                      controller: _phoneController,
                      label: 'Phone number',
                      hint: '98765 43210',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      validator: AuthProvider.validatePhone,
                      onFieldSubmitted: (_) => _sendOtp(),
                    ),
                    SizedBox(height: spacing),
                    AppButton(
                      text: 'Continue',
                      isLoading: _busy,
                      onPressed: _sendOtp,
                    ),
                  ] else ...[
                    _OtpPinBoxes(
                      controller: _otpController,
                      length: 6,
                      validator: AuthProvider.validateOtp,
                      onSubmitted: (_) => _verify(),
                    ),
                    SizedBox(height: spacing / 2),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        context.read<AuthProvider>().requireBackendUserCheck
                            ? 'Development code: ${AuthProvider.demoOtp} (valid 5 minutes).'
                            : 'Demo code: ${AuthProvider.demoOtp}',
                        style: TextStyle(
                          fontSize: Responsive.fontSize(context, mobile: 13),
                          color: Theme.of(
                            context,
                          ).colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(height: spacing),
                    AppButton(
                      text: 'Verify & continue',
                      isLoading: _busy,
                      onPressed: _verify,
                    ),
                    SizedBox(height: Responsive.spacing(context, mobile: 12)),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _otpSent = false;
                              _formError = null;
                              _otpController.clear();
                            }),
                      child: const Text('Change number'),
                    ),
                  ],
                  if (_formError != null) ...[
                    SizedBox(height: Responsive.spacing(context, mobile: 8)),
                    _FormError(message: _formError!),
                  ],
                  SizedBox(height: Responsive.spacing(context, mobile: 16)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppPalette.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: AppPalette.goldDark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Wholesale portal access is strictly by invitation for registered jewellery retailers. Contact Super Admin for onboarding.',
                            style: TextStyle(
                              fontSize: Responsive.fontSize(
                                context,
                                mobile: 11.5,
                              ),
                              color: AppPalette.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: Responsive.spacing(context, mobile: 8)),
                  if (!context.read<AuthProvider>().requireBackendUserCheck)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _skip,
                      icon: const Icon(Icons.explore_outlined, size: 18),
                      label: Text(
                        'Explore as ${_role.label.toLowerCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JewelleryGallery extends StatefulWidget {
  const _JewelleryGallery({required this.config});

  final BusinessConfig config;

  @override
  State<_JewelleryGallery> createState() => _JewelleryGalleryState();
}

class _JewelleryGalleryState extends State<_JewelleryGallery> {
  static const _images = [
    'assets/demo_jewellery/bridal_set.jpg',
    'assets/demo_jewellery/bridal_necklace.jpg',
    'assets/demo_jewellery/gold_earrings.jpg',
    'assets/demo_jewellery/gold_bangles.jpg',
    'assets/demo_jewellery/gold_pendant.jpg',
  ];

  final _controller = PageController();
  Timer? _timer;
  int _page = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients || _dragging) return;
      final next = (_page + 1) % _images.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: ColoredBox(
        color: AppPalette.surfaceMuted,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollStartNotification &&
                    notification.dragDetails != null) {
                  _dragging = true;
                  _timer?.cancel();
                } else if (notification is ScrollEndNotification && _dragging) {
                  _dragging = false;
                  _startTimer();
                }
                return false;
              },
              child: PageView.builder(
                controller: _controller,
                itemCount: _images.length,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, index) => Image.asset(
                  _images[index],
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.diamond_outlined,
                    color: widget.config.primaryColor,
                    size: 42,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 7,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_images.length, (index) {
                  final active = index == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: active ? 14 : 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: active
                          ? widget.config.primaryColor
                          : widget.config.primaryColor.withValues(alpha: .35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shared, branded half of the desktop split.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.config});

  final BusinessConfig config;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final galleryHeight = (constraints.maxHeight * .42)
            .clamp(220.0, 360.0)
            .toDouble();
        return ColoredBox(
          color: AppPalette.surfaceMuted,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(44, 36, 44, 42),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 78)
                    .clamp(0.0, double.infinity)
                    .toDouble(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E5E5),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Icon(config.icon, color: AppPalette.goldDark),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          config.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title.copyWith(
                            fontSize: 20,
                            color: AppPalette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'FINE GOLD  ·  DIAMONDS  ·  SILVER',
                    style: TextStyle(
                      color: AppPalette.textSecondary,
                      fontSize: 9,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 510),
                      child: SizedBox(
                        height: galleryHeight,
                        width: double.infinity,
                        child: _JewelleryGallery(config: config),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Find the piece\nthat feels like you.',
                    style: AppTypography.display.copyWith(
                      fontSize: 37,
                      height: 1.08,
                      color: AppPalette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    config.tagline,
                    style: AppTypography.body.copyWith(
                      fontSize: 14,
                      color: AppPalette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Explore thoughtfully selected designs, crafted for everyday moments and celebrations. Browse the collection and find a piece that feels distinctly yours.',
                    style: AppTypography.body.copyWith(
                      fontSize: 13,
                      height: 1.5,
                      color: AppPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OtpPinBoxes extends StatefulWidget {
  const _OtpPinBoxes({
    required this.controller,
    this.length = 6,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final int length;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_OtpPinBoxes> createState() => _OtpPinBoxesState();
}

class _OtpPinBoxesState extends State<_OtpPinBoxes> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _focusNode.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _focusNode.removeListener(_onChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final hasFocus = _focusNode.hasFocus;

    return FormField<String>(
      initialValue: text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '6-digit verification code',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppPalette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _focusNode.requestFocus(),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(widget.length, (i) {
                      final char = i < text.length ? text[i] : '';
                      final isActive =
                          hasFocus &&
                          (i == text.length ||
                              (text.length == widget.length &&
                                  i == widget.length - 1));
                      return Expanded(
                        child: Container(
                          height: 50,
                          margin: EdgeInsets.only(
                            right: i == widget.length - 1 ? 0 : 8,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: char.isNotEmpty
                                ? AppPalette.tealWash
                                : AppPalette.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: field.hasError
                                  ? AppPalette.error
                                  : isActive
                                  ? AppPalette.tealPrimary
                                  : AppPalette.mistBorder,
                              width: isActive ? 1.8 : 1.0,
                            ),
                          ),
                          child: Text(
                            char,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppPalette.textPrimary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  // Transparent single input enables native paste, backspace,
                  // keyboard navigation, and SMS autofill without changing APIs.
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.0,
                      child: TextField(
                        controller: widget.controller,
                        focusNode: _focusNode,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        maxLength: widget.length,
                        showCursor: false,
                        enableInteractiveSelection: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(widget.length),
                        ],
                        onChanged: (v) => field.didChange(v),
                        onSubmitted: widget.onSubmitted,
                        decoration: const InputDecoration(
                          counterText: '',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (field.hasError) ...[
              const SizedBox(height: 6),
              Text(
                field.errorText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppPalette.error,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _FormError extends StatelessWidget {
  const _FormError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 16, color: Colors.red),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
