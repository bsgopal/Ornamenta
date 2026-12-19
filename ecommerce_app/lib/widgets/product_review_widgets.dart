import 'dart:math' as math;

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/models/user.dart';
import '../core/product.dart';
import '../core/services/engagement_service.dart';
import '../core/store/commerce_store.dart';
import '../features/auth/providers/auth_provider.dart';

/// Opens a focused rating + comment modal for any ordered item or product.
Future<void> showProductReviewDialog(
  BuildContext context, {
  required String productId,
  required String productName,
  String? imageUrl,
  String orderId = '',
  bool verifiedPurchase = true,
}) async {
  final store = context.read<CommerceStore>();
  final auth = context.read<AuthProvider>();
  final existing = store.reviewForOrderItem(productId, orderId);
  var selectedRating = existing?.rating ?? 5;
  final commentCtrl = TextEditingController(text: existing?.comment ?? '');
  var saving = false;

  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (dialogCtx, setState) => AlertDialog(
        title: Row(
          children: [
            const Icon(
              Icons.reviews_outlined,
              color: Color(0xFF9F7A38),
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                existing == null ? 'Rate & Comment Piece' : 'Update Your Review',
                style: AppTypography.title.copyWith(fontSize: 17),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (imageUrl != null && imageUrl.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 46,
                            height: 46,
                            child: ProductImageTile(
                              url: imageUrl,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          if (verifiedPurchase)
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Text(
                                'Verified Ordered Piece',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Tap to rate (1 to 5 stars)',
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      IconButton(
                        key: ValueKey('review-dialog-star-$star'),
                        onPressed: saving
                            ? null
                            : () => setState(() => selectedRating = star),
                        icon: Icon(
                          star <= selectedRating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 30,
                          color: star <= selectedRating
                              ? const Color(0xFFC59F58)
                              : AppPalette.textHint,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('review-dialog-comment'),
                  controller: commentCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Your comment / craftsmanship feedback',
                    hintText:
                        'Share feedback on finish, weight accuracy, stone clarity & delivery...',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('review-dialog-submit'),
            onPressed: saving
                ? null
                : () async {
                    setState(() => saving = true);
                    final author =
                        (auth.user?.name.trim().isNotEmpty ?? false)
                        ? auth.user!.name.trim()
                        : 'Verified Buyer';
                    final comment = commentCtrl.text.trim();
                    store.addOrUpdateProductReview(
                      productId: productId,
                      rating: selectedRating,
                      comment: comment,
                      userId: auth.user?.id ?? '',
                      authorName: author,
                      orderId: orderId,
                      verifiedPurchase: verifiedPurchase,
                    );
                    try {
                      final result = await EngagementService.submitProductRating(
                        productId: productId,
                        rating: selectedRating,
                        comment: comment,
                      );
                      store.applyProductRatingUpdate(
                        productId,
                        result.rating,
                        result.reviewCount,
                        backendVersion: result.version,
                        histogram: result.histogram,
                        review: result.review,
                      );
                    } catch (_) {
                      // Local review + updated average are already saved safely.
                    }
                    if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
                  },
            child: Text(saving ? 'Saving...' : 'Submit Review'),
          ),
        ],
      ),
    ),
  );
  commentCtrl.dispose();
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Thanks — your rating and comment have been saved.'),
        ),
      );
  }
}

/// Interactive Amazon-style Ratings, Histogram & Customer Comments panel
/// shown on the Product Details screen (left scroll column on desktop).
class ProductReviewsPanel extends StatefulWidget {
  const ProductReviewsPanel({
    super.key,
    required this.product,
    this.embeddedInSidePanel = false,
  });

  final Product product;
  final bool embeddedInSidePanel;

  @override
  State<ProductReviewsPanel> createState() => _ProductReviewsPanelState();
}

class _ProductReviewsPanelState extends State<ProductReviewsPanel> {
  int _selectedRating = 0;
  int? _starFilter;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _commentController = TextEditingController();
  bool _submitting = false;
  bool _prefilledExisting = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _scheduleLoadReviews();
  }

  @override
  void didUpdateWidget(covariant ProductReviewsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.id != widget.product.id) {
      _selectedRating = 0;
      _starFilter = null;
      _prefilledExisting = false;
      _statusMessage = null;
      _statusIsError = false;
      _titleController.clear();
      _commentController.clear();
      _scheduleLoadReviews();
    }
  }

  void _scheduleLoadReviews() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CommerceStore>().loadProductReviews(widget.product.id);
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  void _maybePrefillUserReview(
    AppUser? user,
    List<ProductReviewEntry> reviews,
  ) {
    if (_prefilledExisting || user == null) return;
    final match = reviews.where(
      (r) =>
          (user.id.isNotEmpty && r.userId == user.id) ||
          (r.authorName.trim().toLowerCase() ==
              user.name.trim().toLowerCase()),
    );
    if (match.isEmpty) {
      _prefilledExisting = true;
      return;
    }
    final existing = match.first;
    _prefilledExisting = true;
    if (_selectedRating == 0) {
      _selectedRating = existing.rating;
    }
    if (_titleController.text.isEmpty && existing.title.isNotEmpty) {
      _titleController.text = existing.title;
    }
    if (_commentController.text.isEmpty && existing.comment.isNotEmpty) {
      _commentController.text = existing.comment;
    }
  }

  Future<void> _submit() async {
    if (_selectedRating == 0 || _submitting) return;
    final store = context.read<CommerceStore>();
    final auth = context.read<AuthProvider>();
    setState(() {
      _submitting = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    final title = _titleController.text.trim();
    final comment = _commentController.text.trim();
    final author =
        (auth.user?.name.trim().isNotEmpty ?? false)
        ? auth.user!.name.trim()
        : 'Boutique Buyer';
    final isVerified = store.hasOrderedProduct(widget.product.id);

    store.addOrUpdateProductReview(
      productId: widget.product.id,
      rating: _selectedRating,
      title: title,
      comment: comment,
      userId: auth.user?.id ?? '',
      authorName: author,
      verifiedPurchase: isVerified,
    );

    var savedToServer = false;
    try {
      final result = await EngagementService.submitProductRating(
        productId: widget.product.id,
        rating: _selectedRating,
        title: title,
        comment: comment,
      );
      savedToServer = true;
      if (mounted) {
        store.applyProductRatingUpdate(
          widget.product.id,
          result.rating,
          result.reviewCount,
          backendVersion: result.version,
          histogram: result.histogram,
          review: result.review,
        );
      }
    } catch (_) {
      // Offline/local fallback remains stored so UI updates immediately.
    }

    if (!mounted) return;
    _titleController.clear();
    _commentController.clear();
    setState(() {
      _submitting = false;
      _statusIsError = false;
      _statusMessage = savedToServer
          ? 'Saved — rating & review published.'
          : 'Saved locally — will appear in your session.';
    });
  }

  static String _formatDate(DateTime dt) {
    const months = [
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
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')} ${months[l.month - 1]} ${l.year}';
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'VB';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static String _starHint(int star) => switch (star) {
    1 => 'Poor',
    2 => 'Fair',
    3 => 'Good',
    4 => 'Very good',
    5 => 'Exquisite',
    _ => 'Tap a star to rate',
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final reviews = store.reviewsForProduct(widget.product.id);
    final histogram = store.histogramForProduct(widget.product.id);
    final isLoading = store.isLoadingReviews(widget.product.id);
    _maybePrefillUserReview(user, reviews);

    final filteredReviews = _starFilter == null
        ? reviews
        : reviews.where((r) => r.rating == _starFilter).toList();
    final isVerifiedBuyer = store.hasOrderedProduct(widget.product.id);
    final canReview =
        user == null ||
        (user.role != UserRole.owner && user.role != UserRole.kaarigar);
    final totalBars = math.max(
      histogram.total,
      math.max(reviews.length, 0),
    );

    return Container(
      margin: widget.embeddedInSidePanel
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenH,
              vertical: AppSpacing.md,
            ),
      padding: EdgeInsets.all(widget.embeddedInSidePanel ? 18 : 20),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF6EE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5DAC6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CUSTOMER REVIEWS & RATINGS',
                    style: AppTypography.overline.copyWith(
                      color: const Color(0xFF8C6A36),
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Buyer Ratings & Feedback',
                    style: AppTypography.title.copyWith(
                      fontSize: 18,
                      color: const Color(0xFF282019),
                    ),
                  ),
                ],
              ),
              if (isVerifiedBuyer)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 14,
                        color: Color(0xFF15803D),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'You ordered this piece',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // Amazon-style aggregate score + 5-star breakdown histogram
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFEAE0CE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      widget.product.rating.toStringAsFixed(1),
                      key: const ValueKey('reviews-aggregate-score'),
                      style: AppTypography.title.copyWith(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        height: 1.0,
                        color: const Color(0xFF282019),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (var s = 1; s <= 5; s++)
                                Icon(
                                  widget.product.rating >= s
                                      ? Icons.star_rounded
                                      : (widget.product.rating >= s - 0.5
                                            ? Icons.star_half_rounded
                                            : Icons.star_outline_rounded),
                                  size: 18,
                                  color: widget.product.rating >= s - 0.5
                                      ? const Color(0xFFC59F58)
                                      : AppPalette.textHint,
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${widget.product.rating.toStringAsFixed(1)} out of 5 · ${widget.product.reviewCount} global rating${widget.product.reviewCount == 1 ? '' : 's'}',
                            style: AppTypography.caption.copyWith(
                              color: AppPalette.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFF0E8DA)),
                const SizedBox(height: 10),
                for (var star = 5; star >= 1; star--)
                  _AmazonHistogramRow(
                    key: ValueKey('detail-review-filter-$star'),
                    star: star,
                    count: histogram.countFor(star),
                    total: totalBars,
                    selected: _starFilter == star,
                    onTap: () => setState(() {
                      _starFilter = _starFilter == star ? null : star;
                    }),
                  ),
                if (_starFilter != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F1E3),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFD5BE98)),
                        ),
                        child: InkWell(
                          onTap: () => setState(() => _starFilter = null),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Showing $_starFilter★ reviews (${filteredReviews.length})',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5D4222),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Color(0xFF5D4222),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (canReview) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE6DCCB)),
              ),
              child: user?.role != UserRole.customer
                  ? Row(
                      children: [
                        const Icon(
                          Icons.star_outline_rounded,
                          color: Color(0xFF9F7A38),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Sign in with your buyer account to rate this piece and share your review.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () => context.go('/login'),
                          child: const Text('Sign In'),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rate & review this jewellery',
                          style: AppTypography.label.copyWith(
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF282019),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 2,
                          runSpacing: 4,
                          children: [
                            for (var star = 1; star <= 5; star++)
                              IconButton(
                                key: ValueKey('detail-review-star-$star'),
                                tooltip: '$star star${star == 1 ? '' : 's'}',
                                visualDensity: VisualDensity.compact,
                                onPressed: _submitting
                                    ? null
                                    : () => setState(
                                        () => _selectedRating = star,
                                      ),
                                icon: Icon(
                                  star <= _selectedRating
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: star <= _selectedRating
                                      ? const Color(0xFFC59F58)
                                      : AppPalette.textHint,
                                ),
                              ),
                            const SizedBox(width: 6),
                            Text(
                              _starHint(_selectedRating),
                              style: AppTypography.caption.copyWith(
                                color: _selectedRating > 0
                                    ? const Color(0xFF7D5B34)
                                    : AppPalette.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const ValueKey('detail-review-title'),
                          controller: _titleController,
                          maxLength: 120,
                          decoration: const InputDecoration(
                            isDense: true,
                            counterText: '',
                            labelText: 'Headline (optional)',
                            hintText: 'e.g. Stunning antique finish',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const ValueKey('detail-review-comment'),
                          controller: _commentController,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Your review comment (optional)',
                            hintText:
                                'Share craftsmanship details, polish, packaging, or fit feedback...',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilledButton.icon(
                              key: const ValueKey('detail-review-submit'),
                              onPressed: _selectedRating == 0 || _submitting
                                  ? null
                                  : _submit,
                              icon: const Icon(Icons.send_rounded, size: 16),
                              label: Text(
                                _submitting
                                    ? 'Posting...'
                                    : 'Post Rating & Comment',
                              ),
                            ),
                            if (_statusMessage != null)
                              Text(
                                _statusMessage!,
                                style: TextStyle(
                                  color: _statusIsError
                                      ? AppPalette.error
                                      : const Color(0xFF15803D),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                'Customer Reviews (${filteredReviews.length})',
                style: AppTypography.label.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF282019),
                ),
              ),
              if (isLoading) ...[
                const SizedBox(width: 8),
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (filteredReviews.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEAE2D3)),
              ),
              child: Text(
                _starFilter != null
                    ? 'No $_starFilter-star reviews yet. Tap the filter again to view all ratings.'
                    : 'No written buyer reviews yet. Rate above to be the first to review this piece.',
                style: AppTypography.bodyMuted.copyWith(fontSize: 13),
              ),
            )
          else
            Column(
              children: [
                for (final r in filteredReviews)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFEAE2D3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: const Color(0xFFF3E8D4),
                              child: Text(
                                _initials(r.authorName),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF6B4C23),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                r.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: Color(0xFF282019),
                                ),
                              ),
                            ),
                            Text(
                              _formatDate(r.createdAt),
                              style: AppTypography.caption.copyWith(
                                color: AppPalette.textHint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var s = 1; s <= 5; s++)
                                  Icon(
                                    s <= r.rating
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    size: 15,
                                    color: s <= r.rating
                                        ? const Color(0xFFC59F58)
                                        : AppPalette.textHint,
                                  ),
                              ],
                            ),
                            if (r.title.trim().isNotEmpty)
                              Text(
                                r.title.trim(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Color(0xFF282019),
                                ),
                              ),
                            if (r.verifiedPurchase)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFBBF7D0),
                                  ),
                                ),
                                child: const Text(
                                  'Verified Purchase',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (r.comment.trim().isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Text(
                            r.comment,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.48,
                              color: Color(0xFF3E342C),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AmazonHistogramRow extends StatelessWidget {
  const _AmazonHistogramRow({
    super.key,
    required this.star,
    required this.count,
    required this.total,
    required this.selected,
    required this.onTap,
  });

  final int star;
  final int count;
  final int total;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    final pctLabel = '${(pct * 100).round()}%';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFBF5E8) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Text(
                '$star star',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: const Color(0xFF7D5B34),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Color(0xFFF0E7D5)),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: pct,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFC59F58), Color(0xFF9F7A38)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 58,
              child: Text(
                '$pctLabel ($count)',
                textAlign: TextAlign.right,
                style: AppTypography.caption.copyWith(
                  fontSize: 11.5,
                  color: const Color(0xFF5A4E43),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
