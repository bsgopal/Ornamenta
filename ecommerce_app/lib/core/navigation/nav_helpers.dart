import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Navigates to [location] when a router is available.
///
/// Uses [router.go] for primary storefront destinations (home, catalogue,
/// orders, profile, cart, etc.) so old screens are cleanly disposed from memory
/// instead of accumulating stacked layers on Flutter Web canvas.
/// Pushes only for true modal/detail routes (product detail, checkout flow).
void navTo(BuildContext context, String location) {
  final router = GoRouter.maybeOf(context);
  if (router == null) return;

  final isDetail = location.startsWith('/product/') ||
      location.startsWith('/order/') ||
      location.startsWith('/erp-order/') ||
      location.contains('/new') ||
      location.contains('/edit') ||
      location == '/checkout';

  if (isDetail) {
    router.push(location);
  } else {
    router.go(location);
  }
}

/// Same as [navTo] but replaces the stack (used for "back to home" style hops).
void navGo(BuildContext context, String location) {
  final router = GoRouter.maybeOf(context);
  if (router == null) return;
  router.go(location);
}

/// Navigates back safely whether or not GoRouter has an active stack entry.
void navBack(BuildContext context, {String? fallback}) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    if (router.canPop()) {
      router.pop();
      return;
    }
    final path = router.routeInformationProvider.value.uri.path;
    final target = fallback ??
        (path.startsWith('/owner')
            ? '/owner'
            : path.startsWith('/kaarigar')
                ? '/kaarigar'
                : '/app');
    router.go(target);
    return;
  }
  Navigator.of(context).maybePop();
}
