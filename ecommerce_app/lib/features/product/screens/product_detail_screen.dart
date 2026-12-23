import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/business_config.dart';
import '../../../core/models/notification.dart';
import '../../../core/models/saved_address.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/pricing.dart';
import '../../../core/product.dart';
import '../../../core/models/user.dart';
import '../../../core/services/customer_address_service.dart';
import '../../../core/store/commerce_store.dart';
import '../../auth/providers/auth_provider.dart';
import '../widgets/book_viewing_dialog.dart';
import '../../config/providers/business_config_provider.dart';
import '../../home/home_sections.dart';
import '../../mini_cart/mini_cart_drawer.dart';
import '../../cart/widgets/added_to_cart_flyout.dart';
import '../../../widgets/product_card.dart';
import '../../../widgets/product_review_widgets.dart';

/// Product detail page in the Tamannaah mould: gallery with a thumbnail rail,
/// a category breadcrumb, a Product Code plus ship-status line, a short
/// description, expandable Product Details / Delivery sections and a related
/// products rail. The buy bar carries Add to Bag and Buy Now, and gains an
/// "Enquire with the seller" action for listings owned by a real shop.
class ProductDetailScreen extends StatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _galleryKey = GlobalKey<ProductHoverZoomGalleryState>();
  final _reviewsSectionKey = GlobalKey();
  final ScrollController _leftScrollController = ScrollController();
  final ScrollController _rightScrollController = ScrollController();
  String? _selectedSize;
  String? _selectedShade;
  int? _selectedKarat;
  int _activeImage = 0;
  // §6.37: the buyer's chosen bulk quantity. Seeded to the MOQ on first build.
  int? _quantity;

  /// The quantity actually added: at least the MOQ, at most the backend's
  /// 100,000-unit cart-line cap.
  ///
  /// Stock is deliberately **not** a ceiling any more — a shortfall is allowed
  /// and ships on restock. Clamping to `product.stock` did two bad things:
  /// it blocked backorders outright, and it threw `ArgumentError` whenever the
  /// stock sat *below* the MOQ, because `clamp(min, max)` was called with
  /// min > max and turned an out-of-stock page into a red error screen.
  int _effectiveQty(Product product) {
    const cap = 100000;
    final min = product.minimumOrderQuantity;
    final chosen = _quantity ?? min;
    final lower = min > cap ? cap : min;
    if (chosen < lower) return lower;
    return chosen > cap ? cap : chosen;
  }

  @override
  void initState() {
    super.initState();
    final store = context.read<CommerceStore>();
    store.recordView(widget.productId);
    final product = store.productById(widget.productId);
    final baseKarat = Pricing.karatOf(product?.specs['Gold Purity'] ?? '');
    if (baseKarat != null) _selectedKarat = baseKarat;
  }

  @override
  void didUpdateWidget(covariant ProductDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId) {
      final store = context.read<CommerceStore>();
      store.recordView(widget.productId);
      final product = store.productById(widget.productId);
      final baseKarat = Pricing.karatOf(product?.specs['Gold Purity'] ?? '');
      setState(() {
        _selectedSize = null;
        _selectedShade = null;
        _selectedKarat = baseKarat;
        _activeImage = 0;
        _quantity = null;
      });
      if (_leftScrollController.hasClients) {
        _leftScrollController.jumpTo(0);
      }
      if (_rightScrollController.hasClients) {
        _rightScrollController.jumpTo(0);
      }
    }
  }

  @override
  void dispose() {
    _leftScrollController.dispose();
    _rightScrollController.dispose();
    super.dispose();
  }

  void _scrollToReviews() {
    final targetContext = _reviewsSectionKey.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    }
  }

  int? _baseKarat(Product product) =>
      Pricing.karatOf(product.specs['Gold Purity'] ?? '');

  double _factor(Product product) => Pricing.variantFactor(
    shade: _selectedShade,
    baseKarat: _baseKarat(product),
    purity: _selectedKarat,
  );

  int _priceOf(Product product) =>
      Pricing.scaled(product.price, _factor(product));

  int _mrpOf(Product product) => Pricing.scaled(product.mrp, _factor(product));

  Widget _topBackAndBreadcrumbBar(BuildContext context, Product product) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        12,
        AppSpacing.screenH,
        8,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFFDFBF7),
        border: Border(bottom: BorderSide(color: Color(0xFFEDE4D3))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1360),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('product-detail-back'),
                onPressed: () => navBack(
                  context,
                  fallback: catalogueLocation(category: product.category),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF08524F),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE5E7E4)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: const Text(
                  'Back',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
              _breadcrumb(context, product),
            ],
          ),
        ),
      ),
    );
  }

  PriceBreakup _breakupOf(Product product) =>
      Pricing.computeBreakup(_priceOf(product), specs: product.specs);

  /// Returns the bag action CTA directly since metal/tone and size are optional.
  String _ctaLabel(Product product) {
    final qty = _effectiveQty(product);
    return qty == 1 ? 'Add to Bag' : 'Add $qty to Bag';
  }

  /// The listing's SKU with the chosen variant appended, so the code on the
  /// page follows the metal and purity the shopper selects.
  String _variantSku(Product product) {
    final parts = <String>[product.sku];
    if (_selectedShade != null) {
      final initials = _selectedShade!
          .split(RegExp(r'\s+'))
          .map((word) => word.isEmpty ? '' : word[0].toUpperCase())
          .join();
      if (initials.isNotEmpty) parts.add(initials);
    }
    final base = _baseKarat(product);
    if (_selectedKarat != null && base != null && _selectedKarat != base) {
      parts.add('${_selectedKarat}K');
    }
    return parts.join('-');
  }

  /// Demo listings carry one photo set, so the selected metal tone cycles the
  /// available angles: picking a different tone lands on a different lead
  /// image the way a photographed variant would.
  List<String> _galleryImages(Product product) {
    final images = product.images;
    if (images.length < 2) return images;
    final offset = product.shades.indexWhere(
      (shade) => shade.name == _selectedShade,
    );
    if (offset <= 0) return images;
    final cut = offset % images.length;
    return [...images.sublist(cut), ...images.sublist(0, cut)];
  }

  List<int> _purityOptions(int baseKarat) =>
      (Pricing.purityKarats.toSet()..add(baseKarat)).toList()..sort();

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final product = store.productById(widget.productId);

    if (product == null) return _notFound(context, config);

    final liked = store.isWishlisted(product.id);
    final ctaLabel = _ctaLabel(product);

    return Scaffold(
      // The wireframe keeps the sticky bar on compact layouts and moves the
      // CTAs into the right-hand column on desktop.
      bottomNavigationBar: Responsive.isDesktop(context)
          ? null
          : _BuyBar(
              primaryColor: config.primaryColor,
              onPrimaryColor: config.onPrimaryColor,
              ctaLabel: ctaLabel,
              // A shortfall is allowed and ships on restock, so an out-of-stock
              // listing still has a working CTA.
              enabled: true,
              // Enquiries are a real seller channel, so only listings that
              // belong to an account on this device get the button.
              onEnquire: product.ownerId.isEmpty
                  ? null
                  : () => _enquire(config, product),
              onAddToBag: () => _add(context, buyNow: false),
              onBuyNow: () => _add(context, buyNow: true),
            ),
      body: Responsive.isDesktop(context)
          ? _wideLayout(context, config, product)
          : _mobileLayout(context, config, product),
    );
  }

  /// Puts the configured product in the shared bag and moves the shopper on,
  /// so the count in the header and the cart screen agree immediately.
  void _add(BuildContext context, {required bool buyNow}) {
    final store = context.read<CommerceStore>();
    final product = store.productById(widget.productId);
    if (product == null) return;

    final added = store.addToCart(
      product,
      quantity: _effectiveQty(product),
      selectedSize: _selectedSize,
      selectedShade: _selectedShade,
    );

    if (added <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not add that quantity — check the options above'),
        ),
      );
      return;
    }

    HapticFeedback.lightImpact();

    if (buyNow) {
      context.push('/checkout');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Checkout ready'),
            duration: Duration(milliseconds: 1400),
          ),
        );
      }
      return;
    }

    showAddedToCartFlyout(
      context: context,
      product: product,
      quantity: _effectiveQty(product),
      selectedSize: _selectedSize,
      selectedShade: _selectedShade,
      selectedKarat: _selectedKarat,
    );
  }

  /// Opens the enquiry sheet and, on send, drops a notification straight into
  /// the inbox of the account that listed the product. The message is written
  /// by the shopper, so the shop sees the question and the piece together.
  Future<void> _enquire(BusinessConfig config, Product product) async {
    if (product.ownerId.isEmpty) return;
    final store = context.read<CommerceStore>();
    final controller = TextEditingController();

    await AppDialog.show<void>(
      context,
      title: 'Enquire about ${product.name}',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your message goes straight to the shop listing this piece.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: controller,
            autofocus: true,
            maxLines: 4,
            minLines: 3,
            decoration: const InputDecoration(
              hintText: 'Ask about size, finish, delivery or price',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        DialogAction(
          label: 'Cancel',
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).maybePop(),
        ),
        DialogAction(
          label: 'Send Enquiry',
          color: config.primaryColor,
          onPressed: () {
            final message = controller.text.trim();
            if (message.isEmpty) return;
            store.pushNotification(
              AppNotification(
                id: 'ntf-enq-${DateTime.now().microsecondsSinceEpoch}',
                type: NotificationType.enquiry,
                title: 'Enquiry: ${product.name}',
                body: message,
                audienceId: product.ownerId,
                route: '/owner/products/${product.id}',
                createdAt: DateTime.now(),
              ),
            );
            Navigator.of(context, rootNavigator: true).maybePop();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Enquiry sent to the shop.'),
                  duration: Duration(milliseconds: 1600),
                ),
              );
            }
          },
        ),
      ],
    );
    controller.dispose();
  }

  /// Fills the configured spec labels with values the listing actually
  /// carries. Labels nothing can be resolved for are dropped rather than
  /// filled with a placeholder, and if nothing resolves the section falls
  /// back to the facts every product has.
  ///
  /// The jewellery weight and purity rows are skipped: they are shown by the
  /// dedicated Gold / Diamond / Price Breakup accordions further down.
  static List<(String, String)> _detailRows(
    BusinessConfig config,
    Product product,
  ) {
    const dedicatedToOtherAccordions = {
      'Gold Purity',
      'Gross Weight',
      'Net Weight',
      'Stone Weight',
      'Making Charge',
      'Wastage',
    };

    final shades = product.shades.map((s) => s.name).join(', ');
    final sizes = product.sizes.map((s) => s.name).join(', ');

    String? resolve(String field) {
      // The seller's own specification rows win over anything derived.
      final provided = product.specs[field];
      if (provided != null && provided.trim().isNotEmpty) {
        return provided.trim();
      }
      switch (field) {
        case 'Brand':
          return product.brand;
        case 'Color':
        case 'Shade':
          return shades.isEmpty ? null : shades;
        case 'Size':
          return sizes.isEmpty ? null : sizes;
        case 'SKU':
        case 'Model':
          return product.sku;
        case 'Category':
        case 'Type':
          return product.category;
        case 'MRP':
          return Pricing.money(
            product.mrp,
            currencySymbol: config.currencySymbol,
          );
        case 'Pattern':
        case 'Style':
          return product.badges.isEmpty ? null : product.badges.first;
        default:
          return null;
      }
    }

    final rows = <(String, String)>[];
    for (final field in config.productFields) {
      if (dedicatedToOtherAccordions.contains(field)) continue;
      final value = resolve(field);
      if (value != null && value.isNotEmpty) rows.add((field, value));
    }

    if (rows.isNotEmpty) return rows;
    return [
      ('Brand', product.brand),
      ('SKU', product.sku),
      ('Category', product.category),
      ('Delivery', product.deliveryLabel),
    ];
  }

  Widget _notFound(BuildContext context, BusinessConfig config) {
    return Scaffold(
      appBar: AppBar(title: const Text('Product')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.search_off_rounded,
                size: 44,
                color: AppPalette.textHint,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Product unavailable', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'This item may have been removed or is no longer stocked.',
                textAlign: TextAlign.center,
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                text: 'Browse catalogue',
                type: AppButtonType.outlined,
                onPressed: () => context.push('/catalogue'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gallery(
    BuildContext context,
    BusinessConfig config,
    Product product, {
    double? height,
  }) {
    final images = _galleryImages(product);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Capped well below the column width: at 520 the square was taller
        // than the fold on desktop and pushed every buying decision below it.
        final dimension =
            height ??
            (constraints.maxWidth.isFinite
                ? constraints.maxWidth.clamp(1, 420).toDouble()
                : 380);
        return Center(
          child: SizedBox(
            width: dimension,
            child: ProductHoverZoomGallery(
              key: _galleryKey,
              images: images,
              videos: product.videos,
              initialIndex: _activeImage,
              placeholderIcon: product.icon,
              placeholderColor: config.accentColor,
              placeholderAccent: config.primaryColor,
              height: dimension,
              onImageChanged: (i) => setState(() => _activeImage = i),
            ),
          ),
        );
      },
    );
  }

  Widget _galleryCard(
    BuildContext context,
    BusinessConfig config,
    Product product,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7E4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0D5C58),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          _gallery(context, config, product),
          if (config.rules.showWatermark)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Text(
                config.name.toUpperCase(),
                textAlign: TextAlign.center,
                style: AppTypography.overline.copyWith(
                  color: AppPalette.textHint,
                  letterSpacing: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _leftColumnContent(
    BuildContext context,
    BusinessConfig config,
    Product product,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _galleryCard(context, config, product),
        const SizedBox(height: 18),
        KeyedSubtree(
          key: _reviewsSectionKey,
          child: ProductReviewsPanel(
            product: product,
            embeddedInSidePanel: true,
          ),
        ),
      ],
    );
  }

  Widget _rightColumnContent(
    BuildContext context,
    BusinessConfig config,
    Product product,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _info(context, config, product),
        const SizedBox(height: AppSpacing.md),
        _rails(context, product),
      ],
    );
  }

  Widget _mobileLayout(
    BuildContext context,
    BusinessConfig config,
    Product product,
  ) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _topBackAndBreadcrumbBar(context, product),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: _galleryCard(context, config, product),
          ),
          _info(context, config, product),
          KeyedSubtree(
            key: _reviewsSectionKey,
            child: ProductReviewsPanel(product: product),
          ),
          _rails(context, product),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _wideLayout(
    BuildContext context,
    BusinessConfig config,
    Product product,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _topBackAndBreadcrumbBar(context, product),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1360),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: _leftColumnContent(context, config, product),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 6,
                            child: _rightColumnContent(context, config, product),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return ColoredBox(
          color: const Color(0xFFFDFBF7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _topBackAndBreadcrumbBar(context, product),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1360),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Scrollbar(
                              key: const ValueKey('pdp-left-scroll'),
                              controller: _leftScrollController,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                controller: _leftScrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  2,
                                  20,
                                  14,
                                  36,
                                ),
                                child: _leftColumnContent(
                                  context,
                                  config,
                                  product,
                                ),
                              ),
                            ),
                          ),
                          const VerticalDivider(
                            width: 24,
                            thickness: 1,
                            color: Color(0xFFEDE4D3),
                          ),
                          Expanded(
                            flex: 6,
                            child: Scrollbar(
                              key: const ValueKey('pdp-right-scroll'),
                              controller: _rightScrollController,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                controller: _rightScrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  20,
                                  16,
                                  40,
                                ),
                                child: _rightColumnContent(
                                  context,
                                  config,
                                  product,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Today's board line under the price — the same gold/silver per-gram
  /// numbers the shell's rate strip boards, so the shopper sees what the
  /// price is linked to (SPEC-19 dynamic pricing). Only shows when the
  /// owner has turned on the `showMetalRates` business rule.
  Widget _rateUnderPrice(BuildContext context) {
    final showRates = context
        .watch<BusinessConfigProvider>()
        .config
        .rules
        .showMetalRates;
    if (!showRates) return const SizedBox.shrink();
    final store = context.watch<CommerceStore>();
    final parts = <String>[
      if (store.goldRateInrPerGram != null)
        'Gold ${Pricing.money(store.goldRateInrPerGram!)}/g',
      if (store.silverRateInrPerGram != null)
        'Silver ${Pricing.money(store.silverRateInrPerGram!)}/g',
      if (store.platinumRateInrPerGram != null)
        'Platinum ${Pricing.money(store.platinumRateInrPerGram!)}/g',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        'Today\u2019s rate: ${parts.join(' · ')}',
        style: AppTypography.caption.copyWith(color: AppPalette.textSecondary),
      ),
    );
  }

  Widget _info(BuildContext context, BusinessConfig config, Product product) {
    final rules = config.rules;

    return Padding(
      padding: Responsive.isDesktop(context)
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
          : Responsive.padding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFE5E7E4), width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    'FIG. 01',
                    if (product.purity.trim().isNotEmpty)
                      product.purity.trim().toUpperCase(),
                    if (product.metal.trim().isNotEmpty)
                      product.metal.trim().toUpperCase(),
                    if (product.category.trim().isNotEmpty)
                      product.category.trim().toUpperCase(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.overline.copyWith(
                    color: const Color(0xFF08524F),
                    letterSpacing: 1.5,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  product.name,
                  style: AppTypography.title.copyWith(
                    fontFamily: 'PlayfairDisplay',
                    fontSize: Responsive.isDesktop(context) ? 32 : 26,
                    fontWeight: FontWeight.w700,
                    height: 1.12,
                    letterSpacing: -0.4,
                    color: const Color(0xFF1F2A2E),
                  ),
                ),
                if (product.sku.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'REF ${product.sku.trim().toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.textHint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _scrollToReviews,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  RatingChip(
                    rating: product.rating,
                    reviewCount: product.reviewCount,
                    compact: false,
                  ),
                  Text(
                    '${product.reviewCount} ratings · Read & rate reviews',
                    style: AppTypography.caption.copyWith(
                      fontSize: 12.5,
                      color: const Color(0xFF08524F),
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: const Color(0xFF72C6C0),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (rules.showPrices)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Wrap rather than Row so a long price plus the discount
                // badge flows onto a second line instead of overflowing at
                // 320px.
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Text(
                      Pricing.money(
                        _priceOf(product),
                        currencySymbol: config.currencySymbol,
                      ),
                      style: AppTypography.price.copyWith(
                        fontFamily: 'PlayfairDisplay',
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1F2A2E),
                        height: 1.15,
                      ),
                    ),
                    if (_mrpOf(product) > _priceOf(product)) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          Pricing.money(
                            _mrpOf(product),
                            currencySymbol: config.currencySymbol,
                          ),
                          style: AppTypography.priceStrike.copyWith(
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: ProductBadge(
                          label: '${product.discountPercent}% off',
                          background: const Color(0xFFE8F6F5),
                          foreground: const Color(0xFF08524F),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '(Inclusive of all taxes)',
                  style: AppTypography.caption.copyWith(
                    color: AppPalette.textMuted,
                  ),
                ),
                _rateUnderPrice(context),
              ],
            )
          else
            Text(
              'Contact for Price',
              style: AppTypography.title.copyWith(color: config.primaryColor),
            ),
          const SizedBox(height: AppSpacing.sm),
          // Tamannaah's product code + ship status line. The code carries the
          // chosen variant so it changes with the selections.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                'Product Code: ${_variantSku(product)}',
                style: AppTypography.caption.copyWith(
                  color: AppPalette.textSecondary,
                ),
              ),
              // §6.40: verified suppliers earn a trust chip on the PDP.
              if (product.isVerifiedSupplier)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F6F5),
                    borderRadius: AppRadius.allPill,
                    border: Border.all(color: const Color(0xFFC5E3E0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified,
                        size: 13,
                        color: Color(0xFF08524F),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Verified supplier',
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF08524F),
                        ),
                      ),
                    ],
                  ),
                ),
              ProductBadge(
                label: _shipStatus(product),
                background: product.isAvailable
                    ? AppPalette.success
                    : AppPalette.error,
              ),
            ],
          ),
          if (product.hasDescription) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              product.description.trim(),
              style: AppTypography.caption.copyWith(
                fontSize: 13,
                height: 1.45,
                color: AppPalette.textSecondary,
              ),
            ),
          ],
          if (product.shades.isNotEmpty ||
              _baseKarat(product) != null ||
              product.sizes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF9F6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5E7E4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.tune_rounded,
                        size: 16,
                        color: Color(0xFF08524F),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Customise Finish & Fit',
                          style: AppTypography.subtitle.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1F2A2E),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F6F5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Optional options',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF08524F),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (product.shades.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SearchableComboBox<String>(
                      label: 'Metal / Tone (Optional)',
                      hint: 'Default metal tone (optional)',
                      selectedValue: _selectedShade,
                      accentColor: config.primaryColor,
                      items: product.shades.map((s) {
                        Color? swatch;
                        final lower = s.name.toLowerCase();
                        if (lower.contains('yellow')) {
                          swatch = const Color(0xFFD4AF37);
                        } else if (lower.contains('rose')) {
                          swatch = const Color(0xFFB76E79);
                        } else if (lower.contains('white') ||
                            lower.contains('platinum')) {
                          swatch = const Color(0xFFE5E4E2);
                        }
                        return ComboBoxItem<String>(
                          value: s.name,
                          label: s.name,
                          colorSwatch: swatch ?? AppPalette.goldDark,
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedShade = val;
                          _activeImage = 0;
                        });
                        _galleryKey.currentState?.goTo(0);
                      },
                    ),
                  ],
                  if (_baseKarat(product) != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    SearchableComboBox<int>(
                      label: 'Gold Purity',
                      hint: 'Select gold purity',
                      selectedValue: _selectedKarat,
                      accentColor: config.primaryColor,
                      items: _purityOptions(_baseKarat(product)!).map((karat) {
                        String desc = '${karat}K Gold';
                        if (karat == 24) desc = '24K (999 Pure Bullion)';
                        if (karat == 22) desc = '22K (916 BIS Hallmarked)';
                        if (karat == 18) desc = '18K (750 Fine Gold)';
                        if (karat == 14) desc = '14K (585 Fine Gold)';
                        return ComboBoxItem<int>(
                          value: karat,
                          label: '${karat}K',
                          subtitle: desc,
                          badge: karat == 22 ? 'BIS 916' : null,
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedKarat = val);
                      },
                    ),
                  ],
                  if (product.sizes.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    SearchableComboBox<String>(
                      label: 'Size / Dimension (Optional)',
                      hint: 'Standard fit (optional)',
                      selectedValue: _selectedSize,
                      accentColor: config.primaryColor,
                      items: product.sizes.map((s) {
                        return ComboBoxItem<String>(
                          value: s.name,
                          label: 'Size ${s.name}',
                          subtitle: 'Standard Jewellery Size',
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedSize = val),
                    ),
                  ],
                ],
              ),
            ),
          ],
          // §6.37: quick quantity selection for bulk ordering. The stepper
          // snaps between the MOQ and the seller's stock, and steps through
          // the wholesale tier breaks so the live unit price follows.
          const SizedBox(height: AppSpacing.md),
          _QuantitySelector(
            product: product,
            quantity: _effectiveQty(product),
            accent: config.primaryColor,
            currencySymbol: config.currencySymbol,
            onChanged: (qty) => setState(() => _quantity = qty),
          ),
          if (!product.isAvailable)
            Container(
              margin: const EdgeInsets.only(top: AppSpacing.lg),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppPalette.warning.withValues(alpha: 0.10),
                borderRadius: AppRadius.allSm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.schedule,
                    size: 18,
                    color: AppPalette.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Out of stock — order anyway. What is on hand ships now; '
                      'the rest is reserved for you and ships as soon as it '
                      'is back.',
                      style: AppTypography.caption.copyWith(
                        color: AppPalette.goldDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (Responsive.isDesktop(context)) ...[
            _desktopPurchaseActions(context, config, product),
            const SizedBox(height: AppSpacing.md),
          ],
          _PincodeCheck(
            deliveryDays: product.deliveryDays,
            accent: config.primaryColor,
          ),
          if (Responsive.isDesktop(context)) ...[
            if (config.rules.coupons) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'OFFERS',
                style: AppTypography.eyebrow.copyWith(
                  color: AppPalette.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _offerChips(context, config),
            ],
            const SizedBox(height: AppSpacing.md),
            _trustRow(config),
          ],
          const SizedBox(height: AppSpacing.md),
          _SectionAccordion(
            title: 'Product Details',
            accent: config.primaryColor,
            initiallyExpanded: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in _detailRows(config, product))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(row.$1, style: AppTypography.caption),
                        ),
                        Expanded(
                          child: Text(
                            row.$2,
                            style: AppTypography.body.copyWith(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (rules.showPrices)
            _SectionAccordion(
              title: 'Price Breakup',
              accent: config.primaryColor,
              child: _breakupTable(config, product),
            ),
          if (_diamondRows(product).isNotEmpty)
            _SectionAccordion(
              title: 'Diamond Details',
              accent: config.primaryColor,
              child: _specTable(_diamondRows(product)),
            ),
          if (_specRows(product, _goldSpecFields).isNotEmpty)
            _SectionAccordion(
              title: 'Gold Details',
              accent: config.primaryColor,
              child: _specTable(_specRows(product, _goldSpecFields)),
            ),
          _SectionAccordion(
            title: 'Shipping & Returns',
            accent: config.primaryColor,
            child: _deliveryDetails(config, rules, product),
          ),
          _SectionAccordion(
            title: 'Care',
            accent: config.primaryColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final line in const [
                  'Store it in the supplied box, away from moisture',
                  'Remove it before perfume, lotion and swimming',
                  'Wipe with a soft dry cloth after every wear',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 5, right: 6),
                          child: Icon(
                            Icons.check,
                            size: 13,
                            color: config.primaryColor,
                          ),
                        ),
                        Expanded(
                          child: Text(line, style: AppTypography.bodyMuted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (product.highlights.isNotEmpty)
            _SectionAccordion(
              title: 'Highlights',
              accent: config.primaryColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: product.highlights
                    .map(
                      (h) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 5, right: 6),
                              child: Icon(
                                Icons.check,
                                size: 13,
                                color: config.primaryColor,
                              ),
                            ),
                            Expanded(
                              child: Text(h, style: AppTypography.bodyMuted),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          if (rules.showContactInfo)
            _SectionAccordion(
              title: 'Contact Seller',
              accent: config.primaryColor,
              child: AppCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ContactRow(
                      icon: Icons.store_outlined,
                      text: config.name,
                      color: config.primaryColor,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ContactRow(
                      icon: Icons.chat_bubble_outline,
                      text: product.ownerId.isEmpty
                          ? 'Chat with support'
                          : 'Chat with the seller',
                      color: config.primaryColor,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ContactRow(
                      icon: Icons.local_shipping_outlined,
                      text: product.deliveryLabel,
                      color: config.primaryColor,
                    ),
                  ],
                ),
              ),
            ),
          _SectionAccordion(
            title: 'Book a Viewing',
            accent: config.primaryColor,
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'See this piece in person. Pick a day and a time slot and '
                    'our showroom team will confirm on call.',
                    style: AppTypography.bodyMuted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    text: 'Book a time slot',
                    icon: Icons.event_available_outlined,
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => BookViewingDialog(product: product),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!rules.allowDownload ||
              !rules.allowShare ||
              !rules.allowScreenshots)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 15,
                    color: AppPalette.textHint,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Screenshot, download & sharing protected by store policy',
                      style: AppTypography.caption,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Tamannaah-style ship status that answers "when does this leave?".
  static String _shipStatus(Product product) {
    if (!product.isAvailable) {
      return product.inStock ? 'Below minimum order' : 'Out of stock';
    }
    if (product.deliveryDays <= 0) return 'Ready to ship';
    return 'Ships in ${product.deliveryDays} days';
  }

  /// The Delivery accordion: timing, the shipping threshold the checkout
  /// actually charges, GST and the real minimum order quantity.
  Widget _deliveryDetails(
    BusinessConfig config,
    BusinessRules rules,
    Product product,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _factRow(
          icon: Icons.local_shipping_outlined,
          text: product.deliveryLabel,
          color: config.primaryColor,
        ),
        const SizedBox(height: AppSpacing.sm),
        _factRow(
          icon: Icons.local_mall_outlined,
          text:
              'Free shipping on orders of ${Pricing.money(Pricing.freeShippingThreshold, currencySymbol: config.currencySymbol)} or more, otherwise ${Pricing.money(Pricing.standardShipping, currencySymbol: config.currencySymbol)}',
          color: config.primaryColor,
        ),
        const SizedBox(height: AppSpacing.sm),
        _factRow(
          icon: Icons.receipt_long_outlined,
          text: 'GST of ${Pricing.gstRate * 100}% is included at checkout',
          color: config.primaryColor,
        ),
        const SizedBox(height: AppSpacing.sm),
        _factRow(
          icon: Icons.swap_horiz_outlined,
          text: 'Returns and exchanges run through the Ease Returns policy',
          color: config.primaryColor,
        ),
        if (rules.showMOQ) ...[
          const SizedBox(height: AppSpacing.sm),
          _factRow(
            icon: Icons.numbers_outlined,
            text:
                'MOQ ${product.minimumOrderQuantity} unit${product.minimumOrderQuantity == 1 ? '' : 's'}',
            color: config.primaryColor,
          ),
        ],
        if (product.wholesalePriceTiers.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Wholesale quantity pricing', style: AppTypography.label),
          const SizedBox(height: AppSpacing.xs),
          for (final tier in product.wholesalePriceTiers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${tier.minimumQuantity}+ units · ${Pricing.money(tier.unitPrice, currencySymbol: config.currencySymbol)} / unit',
                style: AppTypography.caption.copyWith(
                  color: AppPalette.textSecondary,
                ),
              ),
            ),
        ],
      ],
    );
  }

  static const List<String> _goldSpecFields = [
    'Gold Purity',
    'Gross Weight',
    'Net Weight',
    'Making Charge',
    'Wastage',
  ];

  static List<(String, String)> _specRows(
    Product product,
    List<String> fields,
  ) {
    final rows = <(String, String)>[];
    for (final field in fields) {
      final value = (product.specs[field] ?? '').trim();
      if (value.isNotEmpty) rows.add((field, value));
    }
    return rows;
  }

  /// Diamond facts only appear for pieces that actually carry stones, with
  /// the carat figure derived from the declared stone weight.
  static List<(String, String)> _diamondRows(Product product) {
    final rows = _specRows(product, const ['Stone Weight']);
    final stoneGrams = Pricing.gramsOf(product.specs['Stone Weight']);
    if (rows.isEmpty || stoneGrams <= 0) return const [];
    final carats = stoneGrams * 5;
    return [...rows, ('Carat (approx)', '${carats.toStringAsFixed(2)} ct')];
  }

  Widget _desktopPurchaseActions(
    BuildContext context,
    BusinessConfig config,
    Product product,
  ) {
    final store = context.watch<CommerceStore>();
    final liked = store.isWishlisted(product.id);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wideRow = constraints.maxWidth >= 340;
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (wideRow)
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: () => _add(context, buyNow: false),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0B6E6A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          icon: const Icon(
                            Icons.shopping_bag_outlined,
                            size: 17,
                          ),
                          label: Text(
                            _ctaLabel(product),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () => _add(context, buyNow: true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF08524F),
                            backgroundColor: const Color(0xFFE8F6F5),
                            side: const BorderSide(
                              color: Color(0xFF0B6E6A),
                              width: 1,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          icon: const Icon(Icons.flash_on_outlined, size: 17),
                          label: const Text(
                            'Buy Now',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _add(context, buyNow: false),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0B6E6A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                      label: Text(_ctaLabel(product)),
                    ),
                    OutlinedButton(
                      onPressed: () => _add(context, buyNow: true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF08524F),
                        backgroundColor: const Color(0xFFE8F6F5),
                        side: const BorderSide(
                          color: Color(0xFF0B6E6A),
                          width: 1,
                        ),
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text('Buy Now'),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (product.ownerId.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _enquire(config, product),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF08524F),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFE5E7E4)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 38),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline, size: 15),
                      label: const Text(
                        'Enquire with the seller',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => store.toggleWishlist(product.id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: liked
                          ? const Color(0xFF08524F)
                          : const Color(0xFF08524F),
                      backgroundColor: liked
                          ? const Color(0xFFE8F6F5)
                          : Colors.white,
                      side: BorderSide(
                        color: liked
                            ? const Color(0xFF0B6E6A)
                            : const Color(0xFFE5E7E4),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 38),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      size: 15,
                    ),
                    label: Text(
                      liked ? 'Saved in Wishlist' : 'Wishlist',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _specTable(List<(String, String)> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(row.$1, style: AppTypography.caption),
                ),
                Expanded(
                  child: Text(
                    row.$2,
                    style: AppTypography.body.copyWith(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// The breakup table: every row derives from the price the selected
  /// variant currently shows, and the rows add back up to it exactly.
  Widget _breakupTable(BusinessConfig config, Product product) {
    final breakup = _breakupOf(product);

    Widget row(String label, int value, {bool emphasised = false}) {
      final labelStyle = emphasised
          ? AppTypography.sectionTitle
          : AppTypography.body.copyWith(fontSize: 13.5);
      final valueStyle = emphasised
          ? AppTypography.subtitle
          : AppTypography.body.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            );
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(child: Text(label, style: labelStyle)),
            Text(
              Pricing.money(value, currencySymbol: config.currencySymbol),
              style: valueStyle,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F6F5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFFB8DCDA),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified, size: 16, color: Color(0xFF08524F)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bullion Formula: Net Gold (~${Pricing.formatGrams(product.netGoldWeightGrams)} / ${Pricing.toMilligrams(product.netGoldWeightGrams)} mg) × Live ${product.purity.isNotEmpty ? product.purity : "22K BIS 916"} Rate + Artisan Making + GST (3%)',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F2A2E),
                  ),
                ),
              ),
            ],
          ),
        ),
        row('Gold value', breakup.gold),
        row('Diamond value', breakup.diamond),
        row('Making charges', breakup.making),
        row('GST (${(Pricing.gstRate * 100).round()}%)', breakup.gst),
        const Divider(height: AppSpacing.lg),
        row('Total', breakup.total, emphasised: true),
        const SizedBox(height: AppSpacing.xxs),
        Row(
          children: const [
            Icon(Icons.shield_outlined, size: 14, color: Colors.green),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                '100% Certified BIS Hallmarked · Lifetime Buyback at Pure Weight',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.green,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Calculated for the selected variant.',
          style: AppTypography.caption.copyWith(color: AppPalette.textMuted),
        ),
      ],
    );
  }

  /// Offer chips for every live coupon; tapping one opens the mini cart
  /// where the code can actually be applied.
  Widget _offerChips(BuildContext context, BusinessConfig config) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final coupon in context.watch<CommerceStore>().coupons)
          if (coupon.isLive)
            InkWell(
              onTap: () => showMiniCart(context),
              borderRadius: AppRadius.allPill,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs + 2,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF9F6),
                  borderRadius: AppRadius.allPill,
                  border: Border.all(color: const Color(0xFFE5E7E4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_offer_outlined,
                      size: 13,
                      color: Color(0xFF08524F),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Flat ${Pricing.money(coupon.flatOffInr, currencySymbol: config.currencySymbol)} off above ${Pricing.money(coupon.minSubtotal, currencySymbol: config.currencySymbol)}',
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  /// The GEMORA assurance promises, repeated beside the CTAs.
  Widget _trustRow(BusinessConfig config) {
    Widget item(IconData icon, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: const Color(0xFF0B6E6A)),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: const Color(0xFF1F2A2E),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7E4)),
      ),
      child: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.sm,
        children: [
          item(Icons.local_shipping_outlined, 'Free Insured Shipping'),
          item(Icons.swap_horiz, 'Easy Returns'),
          item(Icons.history, 'Lifetime Buyback'),
          item(Icons.verified_outlined, 'BIS Hallmarked'),
        ],
      ),
    );
  }

  Widget _factRow({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: AppTypography.caption.copyWith(
              color: AppPalette.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// Category breadcrumb: Home, then the product's own category.
  Widget _breadcrumb(BuildContext context, Product product) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: AppSpacing.xxs,
      children: [
        InkWell(
          onTap: () => context.go('/app'),
          child: Text('Home', style: AppTypography.caption),
        ),
        Text(
          '/',
          style: AppTypography.caption.copyWith(color: AppPalette.textHint),
        ),
        InkWell(
          onTap: () =>
              context.push(catalogueLocation(category: product.category)),
          child: Text(
            product.category,
            style: AppTypography.caption.copyWith(
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }

  /// The three rails under the detail page: related pieces first, then what
  /// the shopper looked at before, then other categories that complete the
  /// outfit. Rails with nothing to show are dropped.
  Widget _rails(BuildContext context, Product product) {
    final store = context.watch<CommerceStore>();
    final all = store.shopProducts;
    final sameCategory = all
        .where((p) => p.id != product.id && p.category == product.category)
        .take(8)
        .toList();
    final related = sameCategory.isNotEmpty
        ? sameCategory
        : all.where((p) => p.id != product.id).take(8).toList();
    final viewed = store.recentlyViewed
        .where((p) => p.id != product.id)
        .take(8)
        .toList();
    final complete = all
        .where((p) => p.id != product.id && p.category != product.category)
        .take(8)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (related.isNotEmpty) _rail('You may also like', related),
        if (viewed.isNotEmpty) _rail('Recently viewed', viewed),
        if (complete.isNotEmpty) _rail('Complete the look', complete),
      ],
    );
  }

  Widget _rail(String title, List<Product> products) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: SectionHeader(title: title, padding: EdgeInsets.zero),
        ),
        const SizedBox(height: AppSpacing.md),
        ProductRail(products: products),
      ],
    );
  }
}

/// Tap-to-expand section used for Product Details, Delivery, Highlights and
/// Contact Seller, matching the reference page's accordion stack.
class _SectionAccordion extends StatefulWidget {
  final String title;
  final Color accent;
  final bool initiallyExpanded;
  final Widget child;

  const _SectionAccordion({
    required this.title,
    required this.accent,
    required this.child,
    this.initiallyExpanded = false,
  });

  @override
  State<_SectionAccordion> createState() => _SectionAccordionState();
}

class _SectionAccordionState extends State<_SectionAccordion> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(widget.title, style: AppTypography.sectionTitle),
                ),
                Icon(
                  _open ? Icons.remove : Icons.add,
                  size: 18,
                  color: widget.accent,
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: widget.child,
          ),
      ],
    );
  }
}

class _BuyBar extends StatelessWidget {
  final Color primaryColor;
  final Color onPrimaryColor;
  final String ctaLabel;
  final bool enabled;
  final VoidCallback? onEnquire;
  final VoidCallback onAddToBag;
  final VoidCallback onBuyNow;

  const _BuyBar({
    required this.primaryColor,
    required this.onPrimaryColor,
    required this.ctaLabel,
    required this.enabled,
    this.onEnquire,
    required this.onAddToBag,
    required this.onBuyNow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE5E7E4))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isTablet = constraints.maxWidth >= 560;
              if (isTablet) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 880),
                    child: Row(
                      children: [
                        if (onEnquire != null) ...[
                          OutlinedButton.icon(
                            onPressed: onEnquire,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF08524F),
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFE5E7E4)),
                              minimumSize: const Size(0, 42),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 15,
                            ),
                            label: const Text('Enquire with the seller'),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: FilledButton.icon(
                              onPressed: enabled ? onAddToBag : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0B6E6A),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              icon: const Icon(
                                Icons.shopping_bag_outlined,
                                size: 16,
                              ),
                              label: Text(
                                ctaLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton(
                              onPressed: enabled ? onBuyNow : null,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF08524F),
                                backgroundColor: const Color(0xFFE8F6F5),
                                side: const BorderSide(
                                  color: Color(0xFF0B6E6A),
                                  width: 1,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: const Text(
                                'Buy Now',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onEnquire != null) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: onEnquire,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF08524F),
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFE5E7E4)),
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(Icons.chat_bubble_outline, size: 14),
                        label: const Text(
                          'Enquire with the seller',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: enabled ? onAddToBag : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0B6E6A),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            icon: const Icon(
                              Icons.shopping_bag_outlined,
                              size: 16,
                            ),
                            label: Text(
                              ctaLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            onPressed: enabled ? onBuyNow : null,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF08524F),
                              backgroundColor: const Color(0xFFE8F6F5),
                              side: const BorderSide(
                                color: Color(0xFF0B6E6A),
                                width: 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            child: const Text(
                              'Buy Now',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;
  final String trailing;

  const _SectionLabel(this.title, {required this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: AppTypography.subtitle),
        Text(trailing, style: AppTypography.caption),
      ],
    );
  }
}

class _ShadeSwatch extends StatelessWidget {
  final ProductVariant shade;
  final bool selected;
  final VoidCallback onTap;

  const _ShadeSwatch({
    required this.shade,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: AppDurations.fast,
            height: 32,
            width: 32,
            decoration: BoxDecoration(
              color: shade.swatch,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : AppPalette.border,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: selected
                ? const Icon(Icons.check, size: 15, color: Colors.white)
                : null,
          ),
          const SizedBox(height: AppSpacing.xxs),
          SizedBox(
            width: 62,
            child: Text(
              shade.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _SizeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SizeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? primary : Colors.white,
          borderRadius: AppRadius.allPill,
          border: Border.all(color: selected ? primary : AppPalette.border),
        ),
        child: Text(
          label,
          style: AppTypography.label.copyWith(
            color: selected ? Colors.white : AppPalette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _ContactRow({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body.copyWith(fontSize: 13),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Pincode delivery check: a six-digit answer gives the date the piece
/// arrives; anything else is called out inline.
class _PincodeCheck extends StatefulWidget {
  final int deliveryDays;
  final Color accent;

  const _PincodeCheck({required this.deliveryDays, required this.accent});

  @override
  State<_PincodeCheck> createState() => _PincodeCheckState();
}

class _PincodeCheckState extends State<_PincodeCheck> {
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final _controller = TextEditingController();
  List<SavedAddress> _addresses = const [];
  SavedAddress? _selectedAddress;
  String? _error;
  String? _deliveryBy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSavedAddresses());
  }

  Future<void> _loadSavedAddresses() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider?>();
    final store = context.read<CommerceStore?>();
    if (auth?.user == null || (store?.seedDemoData ?? true)) return;
    try {
      final list = await CustomerAddressService().list();
      if (!mounted || list.isEmpty) return;
      final preferred =
          list.where((a) => a.isDefault).firstOrNull ?? list.first;
      setState(() {
        _addresses = list;
        _selectedAddress = preferred;
        if (_controller.text.trim().isEmpty &&
            preferred.pincode.trim().isNotEmpty) {
          _controller.text = preferred.pincode.trim();
        }
      });
      if (RegExp(r'^\d{6}$').hasMatch(_controller.text.trim())) {
        _check();
      }
    } catch (_) {
      // Offline / unauthenticated fallback stays silent and editable.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    final value = _controller.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(value)) {
      setState(() {
        _error = 'Enter a 6-digit pincode';
        _deliveryBy = null;
      });
      return;
    }
    final eta = DateTime.now().add(Duration(days: widget.deliveryDays));
    setState(() {
      _error = null;
      _deliveryBy =
          'Delivery by ${_weekdays[eta.weekday - 1]}, ${eta.day} ${_months[eta.month - 1]}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7E4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: Color(0xFF08524F),
              ),
              const SizedBox(width: 6),
              Text(
                'Check delivery',
                style: AppTypography.subtitle.copyWith(
                  color: const Color(0xFF1F2A2E),
                ),
              ),
            ],
          ),
          if (_addresses.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<SavedAddress>(
              value: _selectedAddress,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Saved delivery address',
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE5E7E4)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE5E7E4)),
                ),
              ),
              items: _addresses
                  .map(
                    (addr) => DropdownMenuItem<SavedAddress>(
                      value: addr,
                      child: Text(
                        '${addr.label.isNotEmpty ? addr.label : addr.name} · ${addr.city} (${addr.pincode})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (addr) {
                if (addr == null) return;
                setState(() {
                  _selectedAddress = addr;
                  _controller.text = addr.pincode.trim();
                });
                if (RegExp(r'^\d{6}$').hasMatch(_controller.text.trim())) {
                  _check();
                }
              },
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => _check(),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Enter 6-digit pincode',
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: Color(0xFFE5E7E4)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: Color(0xFFE5E7E4)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  height: 40,
                  child: FilledButton(
                    onPressed: _check,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0B6E6A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: const Text(
                      'Check',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _error!,
              style: AppTypography.caption.copyWith(color: AppPalette.error),
            ),
          ],
          if (_deliveryBy != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF3),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFB7E4C7)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_shipping_outlined,
                    size: 15,
                    color: Color(0xFF067647),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      _deliveryBy!,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF067647),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// §6.37: quick quantity selection for bulk ordering. The −/+ stepper moves
/// between the MOQ and the seller's stock, and each step lands on a real
/// quantity break so the live unit price always reflects the tier the buyer
/// is actually paying.
class _QuantitySelector extends StatefulWidget {
  const _QuantitySelector({
    required this.product,
    required this.quantity,
    required this.accent,
    required this.currencySymbol,
    required this.onChanged,
  });

  final Product product;
  final int quantity;
  final Color accent;
  final String currencySymbol;
  final ValueChanged<int> onChanged;

  @override
  State<_QuantitySelector> createState() => _QuantitySelectorState();
}

class _QuantitySelectorState extends State<_QuantitySelector> {
  late final TextEditingController _controller;

  /// The value the field is showing right now, so an external change (the
  /// stepper, a variant switch) re-seeds it without clobbering typing.
  late int _shown;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.quantity}');
    _shown = widget.quantity;
  }

  @override
  void didUpdateWidget(covariant _QuantitySelector old) {
    super.didUpdateWidget(old);
    if (widget.quantity != _shown) {
      _shown = widget.quantity;
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _min => widget.product.minimumOrderQuantity;

  /// Stock is not a ceiling: a shortfall is allowed and ships on restock, so
  /// the only bound is the backend's 100,000-unit cart-line cap.
  ///
  /// This used to be `product.stock`, which made `_step` throw
  /// `ArgumentError` (`clamp(min, max)` with min > max) whenever the stock sat
  /// below the MOQ — the exact case an out-of-stock listing presents.
  int get _max => 100000;

  /// The quantities a buyer can step to: the MOQ and every wholesale tier
  /// break inside the limit. The cap bounds input, it is not a stop — adding
  /// it here made "+" jump straight to 100,000.
  List<int> get _stops {
    final stops = <int>{_min};
    for (final tier in widget.product.wholesalePriceTiers) {
      if (tier.minimumQuantity >= _min && tier.minimumQuantity <= _max) {
        stops.add(tier.minimumQuantity);
      }
    }
    return stops.toList()..sort();
  }

  /// The next stop above or below the current quantity; falls back to a
  /// single-unit nudge when the quantity sits between breaks.
  int _step(int direction) {
    final stops = _stops;
    if (direction > 0) {
      for (final stop in stops) {
        if (stop > widget.quantity) return stop.clamp(_min, _max).toInt();
      }
      return (widget.quantity + 1).clamp(_min, _max).toInt();
    }
    for (final stop in stops.reversed) {
      if (stop < widget.quantity) return stop.clamp(_min, _max).toInt();
    }
    return (widget.quantity - 1).clamp(_min, _max).toInt();
  }

  void _nudge(int direction) => _commit('${_step(direction)}');

  /// Applies a typed or stepped quantity: parse, bound it to [MOQ, cap],
  /// report it once. Out-of-range or junk input snaps back instead of throwing.
  void _commit(String raw) {
    final parsed = int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));
    if (parsed == null) {
      _controller.text = '${widget.quantity}';
      return;
    }
    final bounded = parsed < _min ? _min : (parsed > _max ? _max : parsed);
    _shown = bounded;
    if (_controller.text != '$bounded') _controller.text = '$bounded';
    if (bounded != widget.quantity) widget.onChanged(bounded);
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final quantity = widget.quantity;
    final accent = widget.accent;
    final currencySymbol = widget.currencySymbol;
    final unit = product.unitPriceForQuantity(quantity);
    final tiered = unit < product.price;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _SectionLabel(
          'Quantity',
          trailing: 'MOQ ${product.minimumOrderQuantity}',
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            _QtyButton(
              icon: Icons.remove,
              enabled: quantity > _min,
              onTap: () => _nudge(-1),
            ),
            SizedBox(
              width: 80,
              child: TextField(
                controller: _controller,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onSubmitted: _commit,
                onTapOutside: (_) => _commit(_controller.text),
                style: AppTypography.subtitle.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: AppRadius.allSm,
                    borderSide: const BorderSide(color: AppPalette.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppRadius.allSm,
                    borderSide: const BorderSide(color: AppPalette.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppRadius.allSm,
                    borderSide: BorderSide(color: accent, width: 1.4),
                  ),
                ),
              ),
            ),
            _QtyButton(
              icon: Icons.add,
              enabled: quantity < _max,
              onTap: () => _nudge(1),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                tiered
                    ? '${Pricing.money(unit, currencySymbol: currencySymbol)} / unit'
                    : 'Unit price ${Pricing.money(unit, currencySymbol: currencySymbol)}',
                style: AppTypography.caption.copyWith(
                  color: tiered ? accent : AppPalette.textSecondary,
                  fontWeight: tiered ? FontWeight.w600 : FontWeight.w400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Type an exact quantity — what is on hand ships now, the rest is '
          'backordered for you.',
          style: AppTypography.caption.copyWith(color: AppPalette.textHint),
        ),
      ],
    );
  }
}

/// A 44×44 stepper button in the same pill language as the size chips.
class _QtyButton extends StatelessWidget {
  const _QtyButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: icon == Icons.add ? 'Increase quantity' : 'Decrease quantity',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadius.allPill,
        child: Opacity(
          opacity: enabled ? 1 : 0.38,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppPalette.border),
            ),
            child: Icon(icon, size: 20, color: primary),
          ),
        ),
      ),
    );
  }
}
