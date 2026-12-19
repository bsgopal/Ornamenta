import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/store/commerce_store.dart';
import '../../../widgets/product_card.dart';
import '../../../features/catalogue/screens/catalogue_screen.dart';
import '../../../features/home/home_sections.dart';
import '../../cart/screens/cart_screen.dart';
import '../../product/screens/product_detail_screen.dart';
import 'ui_component_card.dart';

/// Component Gallery - Shows all UI components used in the app
/// 
/// Organized by categories:
/// 1. Buttons & Controls
/// 2. Cards & Containers
/// 3. Forms & Inputs
/// 4. Navigation
/// 5. Product Display
/// 6. Homepage Sections
/// 7. Shopping Experience
/// 8. Utility Components
class ComponentGallery extends StatefulWidget {
  const ComponentGallery({super.key});

  @override
  State<ComponentGallery> createState() => _ComponentGalleryState();
}

class _ComponentGalleryState extends State<ComponentGallery> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'all';

  // Component categories
  final List<Map<String, dynamic>> _categories = [
    {
      'id': 'all',
      'name': 'All Components',
      'icon': Icons.dashboard,
      'color': Colors.blue,
    },
    {
      'id': 'buttons',
      'name': 'Buttons & Controls',
      'icon': Icons.touch_app,
      'color': Colors.green,
    },
    {
      'id': 'cards',
      'name': 'Cards & Containers',
      'icon': Icons.view_quilt,
      'color': Colors.purple,
    },
    {
      'id': 'forms',
      'name': 'Forms & Inputs',
      'icon': Icons.edit_note,
      'color': Colors.orange,
    },
    {
      'id': 'navigation',
      'name': 'Navigation',
      'icon': Icons.navigation,
      'color': Colors.red,
    },
    {
      'id': 'product',
      'name': 'Product Display',
      'icon': Icons.shopping_bag,
      'color': Colors.teal,
    },
    {
      'id': 'home',
      'name': 'Homepage Sections',
      'icon': Icons.home,
      'color': Colors.indigo,
    },
    {
      'id': 'shopping',
      'name': 'Shopping Experience',
      'icon': Icons.shopping_cart,
      'color': Colors.amber,
    },
    {
      'id': 'utility',
      'name': 'Utility Components',
      'icon': Icons.build,
      'color': Colors.brown,
    },
  ];

  // Sample components data
  final List<Map<String, dynamic>> _components = [
    // Buttons & Controls
    {
      'id': 'button-primary',
      'name': 'Primary Button',
      'category': 'buttons',
      'description': 'Main call-to-action button used throughout the app',
      'usage': 'For primary actions like Add to Cart, Checkout, Submit',
      'accessibility': 'High contrast, clear label, sufficient touch target',
      'states': ['enabled', 'disabled', 'loading', 'pressed'],
      'codeExample': '''
FilledButton(
  onPressed: () => _addToCart(product),
  child: const Text('Add to Cart'),
)''',
    },
    {
      'id': 'button-secondary',
      'name': 'Secondary Button',
      'category': 'buttons',
      'description': 'Secondary action button with outline style',
      'usage': 'For less prominent actions like Cancel, Back, View Details',
      'accessibility': 'Good color contrast, clear visual distinction',
      'states': ['enabled', 'disabled', 'pressed'],
    },
    {
      'id': 'filter-chip',
      'name': 'Filter Chip',
      'category': 'buttons',
      'description': 'Selectable filter chips for category selection',
      'usage': 'Category filtering, price range selection, metal type filters',
      'accessibility': 'Selected state clearly indicated, keyboard navigable',
    },

    // Cards & Containers
    {
      'id': 'product-card',
      'name': 'Product Card',
      'category': 'cards',
      'description': 'Product display card used in catalogue and search results',
      'usage': 'Show product image, name, price, SKU, MOQ, and quick actions',
      'accessibility': 'Product info structured, image alt text, clear actions',
    },
    {
      'id': 'category-card',
      'name': 'Category Card',
      'category': 'cards',
      'description': 'Circular category card with icon and name',
      'usage': 'Shop by category section on homepage',
      'accessibility': 'Entire card clickable, clear visual feedback',
    },
    {
      'id': 'cart-item-card',
      'name': 'Cart Item Card',
      'category': 'cards',
      'description': 'Item card in shopping cart with quantity controls',
      'usage': 'Cart screen, mini-cart, order summary',
      'accessibility': 'Quantity controls accessible, clear price display',
    },

    // Forms & Inputs
    {
      'id': 'search-bar',
      'name': 'Search Bar',
      'category': 'forms',
      'description': 'Prominent search input with category dropdown',
      'usage': 'Main search functionality throughout the app',
      'accessibility': 'Clear labels, autocomplete suggestions, keyboard shortcuts',
    },
    {
      'id': 'quantity-selector',
      'name': 'Quantity Selector',
      'category': 'forms',
      'description': 'Numeric input with increment/decrement buttons',
      'usage': 'Product detail, cart, bulk ordering',
      'accessibility': 'Keyboard input, clear increment/decrement buttons',
    },

    // Navigation
    {
      'id': 'bottom-bar',
      'name': 'Bottom Navigation Bar',
      'category': 'navigation',
      'description': 'Main navigation for mobile devices',
      'usage': 'Home, Catalogue, Cart, Account navigation',
      'accessibility': 'Clear labels, active state indication, sufficient spacing',
    },
    {
      'id': 'breadcrumbs',
      'name': 'Breadcrumb Navigation',
      'category': 'navigation',
      'description': 'Hierarchical navigation showing current location',
      'usage': 'Category navigation, checkout steps',
      'accessibility': 'Keyboard navigable, clear current location',
    },

    // Product Display
    {
      'id': 'product-image-carousel',
      'name': 'Product Image Carousel',
      'category': 'product',
      'description': 'Interactive image gallery for product photos',
      'usage': 'Product detail screen, image browsing',
      'accessibility': 'Keyboard navigation, image descriptions',
    },
    {
      'id': 'price-display',
      'name': 'Price Display Component',
      'category': 'product',
      'description': 'Shows wholesale price, discount, and MOQ',
      'usage': 'Product cards, detail pages, cart',
      'accessibility': 'Clear price breakdown, discount calculation visible',
    },

    // Homepage Sections
    {
      'id': 'hero-banner',
      'name': 'Hero Banner',
      'category': 'home',
      'description': 'Promotional banner at top of homepage',
      'usage': 'Featured collections, seasonal promotions',
      'accessibility': 'Text contrast with background, clear CTAs',
    },
    {
      'id': 'category-rail',
      'name': 'Category Rail',
      'category': 'home',
      'description': 'Horizontal scrolling category selector',
      'usage': 'Shop by category section',
      'accessibility': 'Horizontal scrolling accessible, clear category names',
    },
    {
      'id': 'product-rail',
      'name': 'Product Rail',
      'category': 'home',
      'description': 'Horizontal scrolling product showcase',
      'usage': 'Best sellers, new arrivals, trending products',
      'accessibility': 'Product info clear, scroll indicators visible',
    },

    // Shopping Experience
    {
      'id': 'mini-cart',
      'name': 'Mini Cart',
      'category': 'shopping',
      'description': 'Floating cart preview with quick actions',
      'usage': 'Cart access from any screen',
      'accessibility': 'Clear item count, easy dismiss, keyboard accessible',
    },
    {
      'id': 'checkout-progress',
      'name': 'Checkout Progress',
      'category': 'shopping',
      'description': 'Multi-step checkout process indicator',
      'usage': 'Checkout flow, order tracking',
      'accessibility': 'Current step clearly indicated, progress understandable',
    },

    // Utility Components
    {
      'id': 'loading-skeleton',
      'name': 'Loading Skeleton',
      'category': 'utility',
      'description': 'Content placeholder during loading',
      'usage': 'Initial page loads, data fetching',
      'accessibility': 'Indicates loading state, no misleading content',
    },
    {
      'id': 'empty-state',
      'name': 'Empty State',
      'category': 'utility',
      'description': 'Message shown when no content is available',
      'usage': 'Empty cart, no search results, no orders',
      'accessibility': 'Clear explanation, helpful next steps',
    },
    {
      'id': 'error-state',
      'name': 'Error State',
      'category': 'utility',
      'description': 'Error message with recovery options',
      'usage': 'Network errors, validation failures, server errors',
      'accessibility': 'Clear error description, actionable recovery steps',
    },
  ];

  List<Map<String, dynamic>> get _filteredComponents {
    var filtered = _components;
    
    // Filter by search query
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((component) {
        return component['name'].toLowerCase().contains(_searchQuery.toLowerCase()) ||
               component['description'].toLowerCase().contains(_searchQuery.toLowerCase());
      }).toList();
    }
    
    // Filter by category
    if (_selectedCategory != 'all') {
      filtered = filtered.where((component) {
        return component['category'] == _selectedCategory;
      }).toList();
    }
    
    return filtered;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredComponents = _filteredComponents;
    
    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.all(16),
          child: SearchBar(
            controller: _searchController,
            hintText: 'Search UI components...',
            onChanged: (value) => setState(() => _searchQuery = value),
            trailing: [
              if (_searchQuery.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  tooltip: 'Clear search',
                ),
            ],
          ),
        ),
        
        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: _categories.map((category) {
              final isSelected = _selectedCategory == category['id'];
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(category['name']),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedCategory = category['id']),
                  avatar: Icon(category['icon'], size: 16),
                  backgroundColor: isSelected
                      ? (category['color'] as Color).withOpacity(0.2)
                      : null,
                  selectedColor: (category['color'] as Color).withOpacity(0.3),
                  checkmarkColor: category['color'],
                  showCheckmark: false,
                ),
              );
            }).toList(),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // Results Count
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Showing ${filteredComponents.length} component${filteredComponents.length != 1 ? 's' : ''}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // Component Grid
        Expanded(
          child: filteredComponents.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off,
                        size: 64,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No components found',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (_searchQuery.isNotEmpty)
                        Text(
                          'Try a different search term',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: filteredComponents.length,
                  itemBuilder: (context, index) {
                    final component = filteredComponents[index];
                    return UiComponentCard(
                      component: component,
                      onTap: () => _showComponentDetails(context, component),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showComponentDetails(BuildContext context, Map<String, dynamic> component) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ComponentDetailSheet(
        component: component,
        onProvideFeedback: () => _showFeedbackForm(context, component),
      ),
    );
  }

  void _showFeedbackForm(BuildContext context, Map<String, dynamic> component) {
    Navigator.of(context).pop(); // Close the detail sheet
    
    // In a real implementation, this would navigate to a feedback form
    // pre-filled with the component ID and name
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Feedback form for ${component['name']}'),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () {
            // Navigate to feedback form
          },
        ),
      ),
    );
  }
}

/// Component Detail Sheet
class _ComponentDetailSheet extends StatelessWidget {
  final Map<String, dynamic> component;
  final VoidCallback onProvideFeedback;

  const _ComponentDetailSheet({
    required this.component,
    required this.onProvideFeedback,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      component['name'],
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      component['description'],
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Category Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              component['category'].toString().toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Details
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Usage
                  if (component['usage'] != null) ...[
                    _buildDetailSection(
                      context,
                      title: 'Usage',
                      content: component['usage'],
                      icon: Icons.settings_applications,
                    ),
                    const SizedBox(height: 16),
                  ],
                  
                  // Accessibility
                  if (component['accessibility'] != null) ...[
                    _buildDetailSection(
                      context,
                      title: 'Accessibility',
                      content: component['accessibility'],
                      icon: Icons.accessibility,
                    ),
                    const SizedBox(height: 16),
                  ],
                  
                  // States
                  if (component['states'] != null) ...[
                    _buildDetailSection(
                      context,
                      title: 'States',
                      content: (component['states'] as List).join(', '),
                      icon: Icons.toggle_on,
                    ),
                    const SizedBox(height: 16),
                  ],
                  
                  // Code Example
                  if (component['codeExample'] != null) ...[
                    _buildDetailSection(
                      context,
                      title: 'Code Example',
                      content: component['codeExample'],
                      icon: Icons.code,
                      isCode: true,
                    ),
                    const SizedBox(height: 16),
                  ],
                  
                  // Live Preview Section
                  _buildLivePreviewSection(context),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onProvideFeedback,
                  icon: const Icon(Icons.feedback),
                  label: const Text('Provide Feedback'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.visibility),
                  label: const Text('Close'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSection(
    BuildContext context, {
    required String title,
    required String content,
    required IconData icon,
    bool isCode = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        isCode
            ? Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  content,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            : Text(
                content,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                ),
              ),
      ],
    );
  }

  Widget _buildLivePreviewSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.visibility, size: 16),
            const SizedBox(width: 8),
            Text(
              'Live Preview',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Theme.of(context).dividerColor,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Component Preview',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 12),
              // Here you would show a live preview of the component
              // For now, show a placeholder
              Container(
                height: 100,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.construction,
                      size: 32,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Preview coming soon',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Note: In the final version, this will show an interactive preview of the component with different states.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}