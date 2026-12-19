import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';

/// UI Feedback Form - Collects feedback from users about UI components
/// 
/// Supports different types of feedback:
/// 1. General feedback
/// 2. Bug reports
/// 3. Improvement suggestions
class UiFeedbackForm extends StatefulWidget {
  final String feedbackType; // 'general', 'bug', 'improvement'
  final String title;
  final String description;
  final bool showScreenshotOption;
  final bool showSeveritySelector;
  final bool showPrioritySelector;
  final String? componentId;
  final String? componentName;

  const UiFeedbackForm({
    super.key,
    required this.feedbackType,
    required this.title,
    required this.description,
    this.showScreenshotOption = false,
    this.showSeveritySelector = false,
    this.showPrioritySelector = false,
    this.componentId,
    this.componentName,
  });

  @override
  State<UiFeedbackForm> createState() => _UiFeedbackFormState();
}

class _UiFeedbackFormState extends State<UiFeedbackForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _stepsToReproduceController = TextEditingController();
  final _expectedBehaviorController = TextEditingController();
  final _suggestionController = TextEditingController();

  String _selectedSeverity = 'medium';
  String _selectedPriority = 'medium';
  bool _includeScreenshot = false;
  bool _allowContact = true;
  bool _isSubmitting = false;

  final List<Map<String, dynamic>> _severityLevels = [
    {
      'value': 'low',
      'label': 'Low',
      'description': 'Minor issue, doesn\'t affect functionality',
      'color': Colors.blue,
      'icon': Icons.info,
    },
    {
      'value': 'medium',
      'label': 'Medium',
      'description': 'Noticeable issue, affects some users',
      'color': Colors.orange,
      'icon': Icons.warning,
    },
    {
      'value': 'high',
      'label': 'High',
      'description': 'Major issue, affects most users',
      'color': Colors.red,
      'icon': Icons.error,
    },
    {
      'value': 'critical',
      'label': 'Critical',
      'description': 'Blocks functionality completely',
      'color': Colors.purple,
      'icon': Icons.dangerous,
    },
  ];

  final List<Map<String, dynamic>> _priorityLevels = [
    {
      'value': 'low',
      'label': 'Low',
      'description': 'Nice to have, can wait',
      'color': Colors.blue,
    },
    {
      'value': 'medium',
      'label': 'Medium',
      'description': 'Should be addressed soon',
      'color': Colors.orange,
    },
    {
      'value': 'high',
      'label': 'High',
      'description': 'Important, address as soon as possible',
      'color': Colors.red,
    },
    {
      'value': 'urgent',
      'label': 'Urgent',
      'description': 'Critical for business/users',
      'color': Colors.purple,
    },
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _stepsToReproduceController.dispose();
    _expectedBehaviorController.dispose();
    _suggestionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Component info (if provided)
            if (widget.componentId != null || widget.componentName != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.widgets,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.componentName != null)
                            Text(
                              widget.componentName!,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          if (widget.componentId != null)
                            Text(
                              'Component ID: ${widget.componentId}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Title field
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title*',
                hintText: 'Brief summary of your feedback',
                prefixIcon: Icon(Icons.title),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a title';
                }
                if (value.trim().length < 5) {
                  return 'Title should be at least 5 characters';
                }
                return null;
              },
              maxLength: 100,
            ),

            const SizedBox(height: 16),

            // Description field
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description*',
                hintText: 'Detailed description of your feedback',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.description),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a description';
                }
                if (value.trim().length < 20) {
                  return 'Please provide more details (at least 20 characters)';
                }
                return null;
              },
              maxLines: 5,
              maxLength: 1000,
            ),

            // Bug-specific fields
            if (widget.feedbackType == 'bug') ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _stepsToReproduceController,
                decoration: const InputDecoration(
                  labelText: 'Steps to Reproduce',
                  hintText: '1. Go to...\n2. Click on...\n3. Observe...',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.list),
                ),
                maxLines: 4,
                maxLength: 500,
              ),

              const SizedBox(height: 16),
              TextFormField(
                controller: _expectedBehaviorController,
                decoration: const InputDecoration(
                  labelText: 'Expected Behavior',
                  hintText: 'What should have happened instead?',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.check_circle),
                ),
                maxLines: 3,
                maxLength: 300,
              ),
            ],

            // Improvement-specific field
            if (widget.feedbackType == 'improvement') ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _suggestionController,
                decoration: const InputDecoration(
                  labelText: 'Your Suggestion',
                  hintText: 'How would you improve this?',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.lightbulb),
                ),
                maxLines: 4,
                maxLength: 500,
              ),
            ],

            // Severity selector (for bugs)
            if (widget.showSeveritySelector) ...[
              const SizedBox(height: 24),
              Text(
                'Severity Level',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _severityLevels.map((level) {
                  final isSelected = _selectedSeverity == level['value'];
                  return FilterChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(level['icon'], size: 16),
                        const SizedBox(width: 6),
                        Text(level['label']),
                      ],
                    ),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedSeverity = level['value']),
                    backgroundColor: isSelected
                        ? (level['color'] as Color).withOpacity(0.2)
                        : null,
                    selectedColor: (level['color'] as Color).withOpacity(0.3),
                    checkmarkColor: level['color'],
                    tooltip: level['description'],
                  );
                }).toList(),
              ),
            ],

            // Priority selector (for improvements)
            if (widget.showPrioritySelector) ...[
              const SizedBox(height: 24),
              Text(
                'Priority Level',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _priorityLevels.map((level) {
                  final isSelected = _selectedPriority == level['value'];
                  return FilterChip(
                    label: Text(level['label']),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedPriority = level['value']),
                    backgroundColor: isSelected
                        ? (level['color'] as Color).withOpacity(0.2)
                        : null,
                    selectedColor: (level['color'] as Color).withOpacity(0.3),
                    checkmarkColor: level['color'],
                    tooltip: level['description'],
                  );
                }).toList(),
              ),
            ],

            // Screenshot option
            if (widget.showScreenshotOption) ...[
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.camera_alt,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Include Screenshot',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Switch(
                            value: _includeScreenshot,
                            onChanged: (value) => setState(() => _includeScreenshot = value),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Screenshots help us understand and fix issues faster. If enabled, you\'ll be able to take or upload a screenshot before submitting.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Contact permission
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.contact_support,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Contact Permission',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Switch(
                          value: _allowContact,
                          onChanged: (value) => setState(() => _allowContact = value),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Allow us to contact you for clarifications about this feedback. We may reach out via email or in-app notification.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Tips for good feedback
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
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
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Tips for Great Feedback',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildTip(
                    'Be specific',
                    'Mention exact screens, components, and what you want to change',
                  ),
                  const SizedBox(height: 8),
                  _buildTip(
                    'Provide context',
                    'Explain when and how you encountered the issue',
                  ),
                  const SizedBox(height: 8),
                  _buildTip(
                    'Suggest solutions',
                    'If you have ideas for fixes or improvements, share them',
                  ),
                  if (widget.feedbackType == 'bug') ...[
                    const SizedBox(height: 8),
                    _buildTip(
                      'Include steps',
                      'Clear steps to reproduce help us fix issues faster',
                    ),
                  ],
                ],
              ),
            ),

            // Submit button
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitFeedback,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.send),
                label: Text(_isSubmitting ? 'Submitting...' : 'Submit Feedback'),
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildTip(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '• $title',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          content,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Future<void> _submitFeedback() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);

    // Simulate API call delay
    await Future.delayed(const Duration(seconds: 2));

    // In a real implementation, this would:
    // 1. Capture screenshot if enabled
    // 2. Upload to server
    // 3. Create feedback ticket
    // 4. Show success message

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${widget.title} submitted successfully!'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );

    // Reset form
    _formKey.currentState!.reset();
    _titleController.clear();
    _descriptionController.clear();
    _stepsToReproduceController.clear();
    _expectedBehaviorController.clear();
    _suggestionController.clear();
    setState(() {
      _selectedSeverity = 'medium';
      _selectedPriority = 'medium';
      _includeScreenshot = false;
      _isSubmitting = false;
    });
  }
}