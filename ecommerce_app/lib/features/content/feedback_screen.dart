import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../core/services/engagement_service.dart';
import '../auth/providers/auth_provider.dart';

/// "Give Feedback" (§10.7): star rating, message and an inline success state.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _messageController = TextEditingController();
  int _rating = 0;
  bool _submitted = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in before sending feedback.'),
        ),
      );
      return;
    }

    final message = _messageController.text.trim();
    if (_rating == 0 && message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a message or choose a rating.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await EngagementService.submitCustomerReport(
        message: message,
        screen: 'Give feedback',
        rating: _rating == 0 ? null : _rating,
      );
      if (mounted) setState(() => _submitted = true);
    } catch (error) {
      debugPrint('Customer feedback submission failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Feedback could not be sent. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = Responsive.pageInset(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: EdgeInsets.fromLTRB(padding, AppSpacing.xxxl, padding, 0),
          child: _submitted ? _success() : _form(context, padding),
        ),
      ),
    );
  }

  Widget _success() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('GIVE FEEDBACK', style: AppTypography.eyebrow),
        const SizedBox(height: AppSpacing.sm),
        Text('Thank you', style: AppTypography.display),
        const SizedBox(height: AppSpacing.lg),
        Container(height: 2, width: 64, color: AppPalette.copper),
        const SizedBox(height: AppSpacing.xl),
        const Icon(
          Icons.check_circle_outline,
          size: 44,
          color: AppPalette.success,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Your report has been sent to the shop owner.',
          style: AppTypography.bodyMuted.copyWith(height: 1.7),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(
          text: 'SEND ANOTHER',
          type: AppButtonType.outlined,
          onPressed: () => setState(() {
            _submitted = false;
            _rating = 0;
            _messageController.clear();
          }),
        ),
        const SizedBox(height: AppSpacing.xxxl),
      ],
    );
  }

  Widget _form(BuildContext context, double padding) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('GIVE FEEDBACK', style: AppTypography.eyebrow),
        const SizedBox(height: AppSpacing.sm),
        Text('Tell us how we did', style: AppTypography.display),
        const SizedBox(height: AppSpacing.lg),
        Container(height: 2, width: 64, color: AppPalette.copper),
        const SizedBox(height: AppSpacing.xl),
        Text('Your rating', style: AppTypography.subtitle),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            for (var star = 1; star <= 5; star++)
              IconButton(
                tooltip: '$star star${star == 1 ? '' : 's'}',
                onPressed: () => setState(() => _rating = star),
                icon: Icon(
                  star <= _rating
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 32,
                  color: star <= _rating
                      ? AppPalette.goldDark
                      : AppPalette.textHint,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _messageController,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Your message',
            hintText: 'What did you love, and what should we fix?',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            text: _isSubmitting ? 'SENDING…' : 'SUBMIT FEEDBACK',
            type: AppButtonType.filled,
            onPressed: _isSubmitting ? null : _submit,
          ),
        ),
        const SizedBox(height: AppSpacing.xxxl),
      ],
    );
  }
}
