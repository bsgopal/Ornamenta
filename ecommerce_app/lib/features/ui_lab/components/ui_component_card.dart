import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';

/// Card for displaying UI components in the gallery
class UiComponentCard extends StatelessWidget {
  final Map<String, dynamic> component;
  final VoidCallback onTap;

  const UiComponentCard({
    super.key,
    required this.component,
    required this.onTap,
  });

  // Get color for category
  Color _getCategoryColor(String category) {
    switch (category) {
      case 'buttons':
        return Colors.green;
      case 'cards':
        return Colors.purple;
      case 'forms':
        return Colors.orange;
      case 'navigation':
        return Colors.red;
      case 'product':
        return Colors.teal;
      case 'home':
        return Colors.indigo;
      case 'shopping':
        return Colors.amber;
      case 'utility':
        return Colors.brown;
      default:
        return Colors.blue;
    }
  }

  // Get icon for category
  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'buttons':
        return Icons.touch_app;
      case 'cards':
        return Icons.view_quilt;
      case 'forms':
        return Icons.edit_note;
      case 'navigation':
        return Icons.navigation;
      case 'product':
        return Icons.shopping_bag;
      case 'home':
        return Icons.home;
      case 'shopping':
        return Icons.shopping_cart;
      case 'utility':
        return Icons.build;
      default:
        return Icons.widgets;
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryColor = _getCategoryColor(component['category']);
    final categoryIcon = _getCategoryIcon(component['category']);
    
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with category indicator
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: categoryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: categoryColor.withOpacity(0.3),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      categoryIcon,
                      size: 18,
                      color: categoryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          component['category'].toString().toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                            color: categoryColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          component['name'],
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Description
              Text(
                component['description'],
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              
              const Spacer(),
              
              // States indicator (if available)
              if (component['states'] != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      'States:',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: (component['states'] as List)
                          .take(3)
                          .map((state) => Chip(
                                label: Text(state),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                labelPadding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                              ))
                          .toList(),
                    ),
                  ],
                ),
              
              // Usage hint
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Tap to view details & feedback',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
    );
  }
}