import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecommerce_app/core/catalog_repository.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_layout.dart';
import 'package:ecommerce_app/features/home/theme_presets.dart';
import 'package:ecommerce_app/features/main_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_home_builder_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LiveHomeHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.idleTimeout = Duration.zero;
    return client;
  }
}

class _InMemoryRepo implements CatalogRepository {
  Map<String, Object?>? saved;

  @override
  Future<Map<String, Object?>?> read() async => saved;

  @override
  Future<void> write(Map<String, Object?> payload) async {
    saved = Map<String, Object?>.from(payload);
  }

  @override
  Future<void> clear() async => saved = null;
}

class _LiveOwnerCmsRepository implements CatalogRepository {
  _LiveOwnerCmsRepository({
    required this.baseUrl,
    required this.ownerToken,
    required this.basePayload,
  });

  final String baseUrl;
  final String ownerToken;
  final Map<String, Object?> basePayload;
  final Map<String, Object?> emptyDefaultsForNewKeys = {};
  int writeCount = 0;

  @override
  Future<Map<String, Object?>?> read() async =>
      Map<String, Object?>.from(basePayload);

  @override
  Future<void> write(Map<String, Object?> payload) async {
    for (final entry in payload.entries) {
      if (!basePayload.containsKey(entry.key)) {
        emptyDefaultsForNewKeys[entry.key] = switch (entry.value) {
          List _ => <Object?>[],
          Map _ => <String, Object?>{},
          _ => null,
        };
      }
    }
    final merged = <String, Object?>{
      ...basePayload,
      ...payload,
    };
    final res = await http.put(
      Uri.parse('$baseUrl/api/v1/owner/cms'),
      headers: {
        'Authorization': 'Bearer $ownerToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'payload': merged}),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('CMS PUT failed: ${res.statusCode} ${res.body}');
    }
    writeCount += 1;
  }

  @override
  Future<void> clear() async {}
}

Future<Map<String, dynamic>> _loginOtp(String base, String phone) async {
  final req = await http.post(
    Uri.parse('$base/api/v1/auth/otp/request'),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone}),
  );
  if (req.statusCode != 200 && req.statusCode != 202) {
    throw StateError('OTP request failed ($phone): ${req.statusCode} ${req.body}');
  }
  final ver = await http.post(
    Uri.parse('$base/api/v1/auth/otp/verify'),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone, 'code': '123456'}),
  );
  if (ver.statusCode != 200) {
    throw StateError('OTP verify failed ($phone): ${ver.statusCode} ${ver.body}');
  }
  return Map<String, dynamic>.from(jsonDecode(ver.body) as Map);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Live CMS + WebSocket: Home Builder section CRUD, visibility & homeTokens sync to Customer in realtime',
    () async {
      final prevOverrides = HttpOverrides.current;
      HttpOverrides.global = _LiveHomeHttpOverrides();
      addTearDown(() => HttpOverrides.global = prevOverrides);
      SharedPreferences.setMockInitialValues({});

      const base = String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://127.0.0.1:5080',
      );
      final wsBase = base.replaceFirst('http', 'ws');

      final ownerAuth = await _loginOtp(base, '+919894840711');
      final custAuth = await _loginOtp(base, '+918667395753');
      final ownerToken = ownerAuth['accessToken'] as String;
      final custToken = custAuth['accessToken'] as String;
      final custUserId = (custAuth['user'] as Map)['id'].toString();

      final cmsGet = await http.get(
        Uri.parse('$base/api/v1/owner/cms'),
        headers: {'Authorization': 'Bearer $ownerToken'},
      );
      expect(cmsGet.statusCode, 200);
      final decodedBody = jsonDecode(cmsGet.body) as Map<String, dynamic>;
      final originalPayloadRaw = decodedBody['payload'] as String? ?? '{}';
      final originalPayloadMap = (jsonDecode(originalPayloadRaw) as Map)
          .cast<String, Object?>();

      final ownerRepo = _LiveOwnerCmsRepository(
        baseUrl: base,
        ownerToken: ownerToken,
        basePayload: originalPayloadMap,
      );
      final ownerStore = CommerceStore(repository: ownerRepo, seedDemoData: false);
      await ownerStore.loadCms();
      final custStore = CommerceStore(seedDemoData: false);

      final custWs = await WebSocket.connect(
        '$wsBase/api/v1/realtime?access_token=$custToken',
      );
      final custEvents = <Map<String, dynamic>>[];
      final custSub = custWs.listen((raw) {
        if (raw is! String) return;
        final ev = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        custEvents.add(ev);
        custStore.handleRealtimeEvent(
          ev,
          isOwner: false,
          isKaarigar: false,
          currentUserId: custUserId,
        );
      });

      try {
        final standardIds = HomeLayout.standard().sections.map((s) => s.id).toList();
        final createdId = ownerStore.createHomeSection(
          const HomeSectionContent(
            sectionId: 'ws_atelier_edit',
            sectionName: 'E2E Atelier Edit',
            eyebrow: 'CURATED CAMPAIGN',
            title: 'Live Verified Gold Selection',
            templateId: 'campaign_band',
            background: 'band',
            visibleOn: 'both',
          ),
          standardFallbackOrder: standardIds,
        );
        ownerStore.setHomeSectionContent(
          const HomeSectionContent(
            sectionId: 'services',
            sectionName: 'Desktop Concierge Only',
            title: 'Private Showroom Services',
            visibleOn: 'desktop',
          ),
        );
        ownerStore.setHomeSectionVisible('social', false);
        ownerStore.applyHomeTokensPreset(
          kHomeThemePresets.firstWhere((p) => p.id == 'royal_bridal_maroon'),
        );

        final saved = await ownerStore.flushPersist();
        expect(saved, isTrue, reason: ownerStore.lastPersistError ?? 'CMS save failed');
        expect(ownerRepo.writeCount, greaterThan(0));

        final deadline = DateTime.now().add(const Duration(seconds: 6));
        while (DateTime.now().isBefore(deadline)) {
          if (custEvents.any(
                (ev) => ev['type'] == 'shop.storefront.updated',
              ) &&
              custStore.homeSectionContentFor(createdId)?.title ==
                  'Live Verified Gold Selection') {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }

        expect(
          custStore.homeSectionContentFor(createdId)?.title,
          'Live Verified Gold Selection',
        );
        expect(
          custStore.homeSectionContentFor('services')?.visibleOn,
          'desktop',
        );
        expect(custStore.homeSectionHidden.contains('social'), isTrue);
        expect(custStore.homeTokens.presetId, 'royal_bridal_maroon');

        // Verify shopper CMS HTTP GET returns persisted Home Builder edits.
        final shopperCmsRes = await http.get(
          Uri.parse('$base/api/v1/owner/cms'),
          headers: {'Authorization': 'Bearer $custToken'},
        );
        expect(shopperCmsRes.statusCode, 200);
        final shopperDecoded = jsonDecode(
          (jsonDecode(shopperCmsRes.body) as Map)['payload'] as String,
        ) as Map<String, dynamic>;
        final contents = (shopperDecoded['homeSectionContents'] as List)
            .cast<Map<String, dynamic>>();
        expect(
          contents.any(
            (c) =>
                c['sectionId'] == createdId &&
                c['title'] == 'Live Verified Gold Selection' &&
                c['templateId'] == 'campaign_band',
          ),
          isTrue,
        );
        expect(
          (shopperDecoded['homeHidden'] as List).contains('social'),
          isTrue,
        );
        expect(
          (shopperDecoded['homeTokens'] as Map)['presetId'],
          'royal_bridal_maroon',
        );
      } finally {
        await custSub.cancel();
        await custWs.close();
        ownerStore.dispose();
        custStore.dispose();
        final restorePayload = <String, Object?>{
          ...ownerRepo.emptyDefaultsForNewKeys,
          ...originalPayloadMap,
        };
        final restoreRes = await http.put(
          Uri.parse('$base/api/v1/owner/cms'),
          headers: {
            'Authorization': 'Bearer $ownerToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'payload': restorePayload}),
        );
        expect(restoreRes.statusCode, 200);
      }
    },
  );

  testWidgets(
    'OwnerHomeBuilderScreen exposes all 20 sections + Create flow and MainScreen honours device visibility on Desktop & Mobile',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = BusinessConfigProvider();
      await config.load();
      addTearDown(config.dispose);

      final repo = _InMemoryRepo();
      final ownerStore = CommerceStore(repository: repo, seedDemoData: false)
        ..seedProducts(DemoCatalog.build(config.config.categories));
      addTearDown(ownerStore.dispose);

      final auth = AuthProvider()..signInAsDemo(UserRole.owner);
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: ownerStore),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: const Scaffold(body: OwnerHomeBuilderScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final standardIds = HomeLayout.standard().sections.map((s) => s.id).toList();
      expect(standardIds.length, 20);
      for (final id in standardIds) {
        final row = find.byKey(ValueKey('home-section-row-$id'));
        if (row.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            row,
            320,
            scrollable: find.byType(Scrollable).first,
            maxScrolls: 20,
          );
        }
        expect(
          row,
          findsOneWidget,
          reason: 'Home Builder section table is missing row for "$id"',
        );
        expect(
          find.byKey(ValueKey('home-section-edit-$id')),
          findsOneWidget,
          reason: 'Missing Edit control for "$id"',
        );
      }

      // Scroll back to top and create a custom editorial section through the Owner UI.
      final mainScroll = find.byType(Scrollable).first;
      (tester.state<ScrollableState>(mainScroll)).position.jumpTo(0);
      await tester.pumpAndSettle();

      final createBtn = find.byKey(const ValueKey('home-builder-create-section-btn'));
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Section Name (for builder & eyebrow)'),
        'E2E Atelier Edit',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Display Heading (shown on storefront)'),
        'Live Verified Gold Selection',
      );
      await tester.tap(find.byKey(const ValueKey('create-tpl-campaign_band')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('create-section-confirm-btn')));
      await tester.pumpAndSettle();

      final created = ownerStore.homeSectionContents
          .firstWhere((c) => c.sectionName == 'E2E Atelier Edit');
      expect(created.templateId, 'campaign_band');

      // Apply desktop-only override on a built-in section and hide another built-in section.
      ownerStore.setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'services',
          sectionName: 'Desktop Concierge Only',
          title: 'Private Showroom Services',
          visibleOn: 'desktop',
        ),
      );
      ownerStore.setHomeSectionVisible('social', false);

      Widget wrapStorefront() => MultiProvider(
            providers: [
              ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
              ChangeNotifierProvider<CommerceStore>.value(value: ownerStore),
              ChangeNotifierProvider<AuthProvider>.value(
                value: AuthProvider()..signInAsDemo(UserRole.customer),
              ),
            ],
            child: MaterialApp(
              theme: config.config.getTheme(),
              home: const Scaffold(body: MainScreen()),
            ),
          );

      Future<void> scrollFinderIntoView(Finder scrollable, Finder target) async {
        final state = tester.state<ScrollableState>(scrollable);
        for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
          final next = (state.position.pixels + 350).clamp(
            0.0,
            state.position.maxScrollExtent,
          );
          if ((next - state.position.pixels).abs() < 1) break;
          state.position.jumpTo(next);
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      // Desktop (1280x900)
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpWidget(wrapStorefront());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final desktopScroll = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ).first;
      await scrollFinderIntoView(
        desktopScroll,
        find.byKey(const ValueKey('home-section-services')),
      );
      expect(
        find.byKey(const ValueKey('home-section-services')),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('home-section-services'))).height,
        greaterThan(0),
        reason: 'Built-in section with visibleOn=desktop must render on desktop',
      );
      await scrollFinderIntoView(
        desktopScroll,
        find.text('Live Verified Gold Selection'),
      );
      expect(find.text('Live Verified Gold Selection'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-section-social')), findsNothing);
      expect(tester.takeException(), isNull);

      // Mobile (390x844): built-in desktop-only section `services` must collapse to 0px & skip children.
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(wrapStorefront());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final mobileScroll = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ).first;
      await scrollFinderIntoView(
        mobileScroll,
        find.text('Live Verified Gold Selection'),
      );
      expect(find.text('Live Verified Gold Selection'), findsOneWidget);
      final servicesMobile = find.byKey(const ValueKey('home-section-services'));
      if (servicesMobile.evaluate().isNotEmpty) {
        expect(
          tester.getSize(servicesMobile).height,
          0,
          reason: 'Built-in section with visibleOn=desktop must collapse to 0px on mobile',
        );
      }
      expect(
        find.descendant(
          of: servicesMobile,
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
