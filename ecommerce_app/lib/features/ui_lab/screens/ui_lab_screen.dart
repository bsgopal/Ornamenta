import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user.dart';
import '../../auth/providers/auth_provider.dart';
import '../components/component_gallery.dart';
import '../components/ui_feedback_form.dart';

/// UI Lab Screen - A customer-facing component viewer and feedback system
/// 
/// This screen allows customers to:
/// 1. See all UI components used in the app
/// 2. Preview components in different states
/// 3. Provide feedback directly on UI elements
/// 4. Report UI bugs with screenshots
/// 5. Suggest improvements tied to specific components
/// 
/// Accessible via `/ui-lab` route
class UiLabScreen extends StatefulWidget {
  const UiLabScreen({super.key});

  @override
  State<UiLabScreen> createState() => _UiLabScreenState();
}

class _UiLabScreenState extends State<UiLabScreen> {
  final PageController _pageController = PageController();
  int _selectedTab = 0;

  // Tabs for the UI Lab
  final List<Map<String, dynamic>> _tabs = [
    {
      'id': 'gallery',
      'title': 'Component Gallery',
      'icon': Icons.widgets_outlined,
    },
    {
      'id': 'feedback',
      'title': 'Provide Feedback',
      'icon': Icons.feedback_outlined,
    },
    {
      'id': 'bugs',
      'title': 'Report UI Issues',
      'icon': Icons.bug_report_outlined,
    },
    {
      'id': 'improvements',
      'title': 'Suggest Improvements',
      'icon': Icons.lightbulb_outline,
    },
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOwner =
        context.watch<AuthProvider>().user?.role == UserRole.owner;
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('UI Component Lab'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => GoRouter.maybeOf(context)?.go('/'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showHelpDialog(context),
            tooltip: 'How to use UI Lab',
          ),
          if (isOwner) ...[
            IconButton(
              icon: const Icon(Icons.admin_panel_settings),
              onPressed: () => GoRouter.maybeOf(context)?.go('/owner/ui-feedback'),
              tooltip: 'View UI Feedback Dashboard',
            ),
          ],
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant,
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _tabs.asMap().entries.map((entry) {
                        final index = entry.key;
                        final tab = entry.value;
                        final isSelected = _selectedTab == index;
                        
                        return FilterChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tab['icon'], size: 16),
                              const SizedBox(width: 6),
                              Text(tab['title']),
                            ],
                          ),
                          selected: isSelected,
                          onSelected: (_) {
                            setState(() => _selectedTab = index);
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                          backgroundColor: isSelected
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surface,
                          selectedColor: Theme.of(context).colorScheme.primaryContainer,
                          checkmarkColor: Theme.of(context).colorScheme.onPrimaryContainer,
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) => setState(() => _selectedTab = index),
        children: [
          // Component Gallery Tab
          const ComponentGallery(),
          
          // Feedback Tab
          UiFeedbackForm(
            feedbackType: 'general',
            title: 'General UI Feedback',
            description: 'Share your thoughts about the overall UI design and user experience',
          ),
          
          // Bug Report Tab
          UiFeedbackForm(
            feedbackType: 'bug',
            title: 'Report UI Issue',
            description: 'Found a bug or problem with the user interface? Let us know!',
            showScreenshotOption: true,
            showSeveritySelector: true,
          ),
          
          // Improvements Tab
          UiFeedbackForm(
            feedbackType: 'improvement',
            title: 'Suggest UI Improvement',
            description: 'Have an idea to make the interface better? We\'d love to hear it!',
            showPrioritySelector: true,
          ),
        ],
      ),
      floatingActionButton: _selectedTab == 0 
          ? FloatingActionButton.extended(
              onPressed: () => _showComponentTutorial(context),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Take Tour'),
              tooltip: 'Take a guided tour of UI components',
            )
          : null,
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('UI Lab Help'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHelpSection(
                title: 'Component Gallery',
                content: 'Browse all UI components used in the app. Tap any component to see details and provide specific feedback.',
              ),
              const SizedBox(height: 12),
              _buildHelpSection(
                title: 'Provide Feedback',
                content: 'Share your overall thoughts about the UI design, colors, typography, and user experience.',
              ),
              const SizedBox(height: 12),
              _buildHelpSection(
                title: 'Report UI Issues',
                content: 'Found a bug? Report it with details including what happened, what you expected, and optionally attach a screenshot.',
              ),
              const SizedBox(height: 12),
              _buildHelpSection(
                title: 'Suggest Improvements',
                content: 'Have ideas to make the interface better? Suggest improvements with priority levels to help us prioritize.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Pro Tip',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Be specific when providing feedback. Mention the exact screen, component, and what you\'d like to see changed. Screenshots are extremely helpful!',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Got it!'),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpSection({required String title, required String content}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          content,
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  void _showComponentTutorial(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'UI Component Tour',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTourStep(
                      number: 1,
                      title: 'Browse Components',
                      description: 'Scroll through all UI components organized by category (Buttons, Cards, Forms, etc.)',
                    ),
                    const SizedBox(height: 12),
                    _buildTourStep(
                      number: 2,
                      title: 'Preview States',
                      description: 'Tap on components to see different states (loading, error, disabled, active)',
                    ),
                    const SizedBox(height: 12),
                    _buildTourStep(
                      number: 3,
                      title: 'View Details',
                      description: 'See accessibility information, usage guidelines, and code examples',
                    ),
                    const SizedBox(height: 12),
                    _buildTourStep(
                      number: 4,
                      title: 'Provide Feedback',
                      description: 'Tap the feedback icon on any component to give specific feedback',
                    ),
                    const SizedBox(height: 12),
                    _buildTourStep(
                      number: 5,
                      title: 'Report Issues',
                      description: 'Found a problem? Use the bug report tab to submit detailed reports',
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Why This Matters',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your feedback helps us build a better app. When customers can see and comment on UI components, we can fix issues faster and improve the overall user experience.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Start Exploring'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTourStep({
    required int number,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            '$number',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}