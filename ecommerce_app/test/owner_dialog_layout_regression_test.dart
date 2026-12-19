// Regression: the four AlertDialog spots that previously hit a layout
// exception must open and switch state cleanly.
//
// AlertDialog wraps its content in IntrinsicWidth (dialog.dart:925), so a
// widget inside it may be asked for an intrinsic size or a DRY layout before
// its first wet layout. That is only fatal when the widget cannot answer:
//
//   * _RenderSegmentedButton.computeDryLayout reads this.constraints
//     -> "Bad state: A RenderObject does not have any constraints before it
//     has been laid out". Reached through RenderWrap, whose four intrinsic
//     methods are all implemented with getDryLayout (wrap.dart:516/532/540/556).
//     Fix: no Wrap around segmented controls (owner_orders_screen.dart).
//
//   * _RenderLayoutBuilder.computeMaxIntrinsicHeight
//     -> "LayoutBuilder does not support returning intrinsic dimensions."
//     Reached when an infinite-extent query passes through AspectRatio
//     (proxy_box.dart:519 forwards unless the extent is finite).
//     Fix: a tight SizedBox in front of the LayoutBuilder
//     (media_library_picker_dialog.dart).
//
//   * RenderFlex overflow inside a DropdownButtonFormField: the box must
//     leave room for the widest item plus DropdownButton's ~60px of internal
//     chrome (content padding + suffix arrow). Latent until the crash above
//     stopped aborting layout. Fix: widen the boxes.
//
//   * RenderFlex overflow in the media picker's Focus row (label +
//     "Center (50/50)" button in a ~385px pane). Fix: Expanded on the label
//     so it wraps instead of pushing the button out.
//
// Font note: `flutter test` forces the "Ahem" font, where every glyph is a
// square of exactly `fontSize` (binding.dart:2778) - roughly 2x the width of
// a proportional production font. Overflow reported here is therefore the
// worst case: it matches production at ~200% system text scaling (the top of
// Android's accessibility range). The widened boxes are sized for that case;
// at 1.0x production text fits with room to spare.
//
// A bare SegmentedButton / LayoutBuilder as a direct flex child is fine: the
// query it receives is computeMaxIntrinsicHeight, which those render objects
// answer without touching this.constraints. These tests pin that distinction.
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_orders_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_sales_returns_screen.dart';
import 'package:ecommerce_app/features/owner/widgets/home_live_preview_dialog.dart';
import 'package:ecommerce_app/features/owner/widgets/media_library_picker_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<BusinessConfigProvider> loadConfig() async {
    final config = BusinessConfigProvider();
    await config.load();
    return config;
  }

  /// Records every framework error report while forwarding it to the
  /// binding. Forwarding matters: the test binding stores the first error in
  /// `_pendingExceptionDetails` and asserts it is non-null when the test
  /// finishes, so swallowing errors outright hangs the run.
  /// `stop()` must be called before the final `expect` (binding.dart:1927).
  ({List<String> errors, void Function() stop}) captureErrors() {
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.toString());
      previous?.call(details);
    };

    void stop() => FlutterError.onError = previous;
    addTearDown(stop);
    return (errors: errors, stop: stop);
  }

  void expectNoFrameworkErrors(List<String> errors) {
    for (final error in errors) {
      // ignore: avoid_print
      print('==== FRAMEWORK ERROR ====\n$error');
    }
    expect(errors, isEmpty, reason: 'see the printed framework errors above');
  }

  testWidgets('create-order dialog opens, switches modes and lays out cleanly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider()..signInAsDemo(UserRole.owner);
    final config = await loadConfig();
    final store = CommerceStore();
    final capture = captureErrors();

    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<ErpStore>(create: (_) => ErpStore()),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerOrdersScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('+ New'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Create Customer Order / Stock Reservation'),
      findsOneWidget,
    );

    // Saved -> walk-in rebuilds the field column (the old Wrap path).
    await tester.tap(find.text('Normal / Walk-In Customer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Order kind + rate mode (the two segmented controls that were wrapped).
    await tester.tap(find.text('Custom Made-to-Order'));
    await tester.pump();
    await tester.tap(find.text('Custom Rate (Billing Day)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The wrapped-rate explainer swaps copy with the mode.
    expect(
      find.textContaining('CUSTOM RATE: No rate locked now'),
      findsOneWidget,
    );

    capture.stop();
    expectNoFrameworkErrors(capture.errors);
  });

  testWidgets('media library picker dialog lays out cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final config = await loadConfig();
    final store = CommerceStore();
    final capture = captureErrors();

    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: ctx,
                  builder: (_) => const MediaLibraryPickerDialog(),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(AlertDialog), findsOneWidget);

    capture.stop();
    expectNoFrameworkErrors(capture.errors);
  });

  testWidgets('home live preview dialog lays out cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final config = await loadConfig();
    final store = CommerceStore();
    final capture = captureErrors();

    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => HomeLivePreviewDialog.show(ctx),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(AlertDialog), findsOneWidget);

    // Toggle the viewport switch (the SegmentedButton sits in the title Row).
    await tester.tap(find.text('Mobile 375px'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    capture.stop();
    expectNoFrameworkErrors(capture.errors);
  });

  testWidgets('sales return dialog lays out cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider()..signInAsDemo(UserRole.owner);
    final config = await loadConfig();
    final store = CommerceStore();
    final erp = ErpStore();
    final capture = captureErrors();

    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerSalesReturnsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('+ Process Return'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.text('Record Sales Return & Credit Note'),
      findsOneWidget,
    );

    // Toggle the disposition segmented control (inside the dialog content).
    await tester.tap(find.text('Workshop Melt / Redesign'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    capture.stop();
    expectNoFrameworkErrors(capture.errors);
  });
}
