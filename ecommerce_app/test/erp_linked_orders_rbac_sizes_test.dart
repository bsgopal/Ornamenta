import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/customer/screens/customer_custom_order_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_product_form_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_sku_settings_screen.dart';
import 'package:ecommerce_app/features/owner/widgets/order_media_preview.dart';
import 'package:ecommerce_app/utils/token_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Linked order numbers, RBAC access & item-based sizes', () {
    test(
      'ERP models parse linked Customer, Custom & Workshop order numbers',
      () {
        final wo = WorkshopOrderModel.fromJson({
          'id': 'wo-1',
          'orderNumber': 'WO-KAR01-71E63A-20261211183045-A1B',
          'customerOrderId': 'ord-1',
          'customOrderId': 'cord-1',
          'customerOrderNumber': 'ORD-2026-F1E2D3',
          'customOrderNumber': 'CORD-71E63A-20261211183045-9F2A',
          'erpOrderNumber': 'ERP-261211-0001',
          'customerName': 'Arul',
          'kaarigarId': 'KAR-01',
          'kaarigarName': 'Master Goldsmith',
          'issuedAt': '2026-12-11T18:30:45Z',
        });
        expect(wo.customerOrderNumber, 'ORD-2026-F1E2D3');
        expect(wo.customOrderNumber, 'CORD-71E63A-20261211183045-9F2A');
        expect(wo.erpOrderNumber, 'ERP-261211-0001');

        final erpOrd = ErpCustomerOrderModel.fromJson({
          'id': 'ord-1',
          'orderNumber': 'ORD-2026-F1E2D3',
          'customerId': 'c-1',
          'customerName': 'Arul',
          'placedAt': '2026-12-11T18:00:00Z',
          'linkedWorkshopOrderNumbers': 'WO-KAR01-71E63A-20261211183045-A1B',
          'erpOrderNumber': 'ERP-261211-0001',
        });
        expect(
          erpOrd.linkedWorkshopOrderNumbers,
          'WO-KAR01-71E63A-20261211183045-A1B',
        );
        expect(erpOrd.erpOrderNumber, 'ERP-261211-0001');

        final customOrd = CustomOrderModel.fromJson({
          'id': 'cord-1',
          'customOrderNumber': 'CORD-71E63A-20261211183045-9F2A',
          'customerId': 'c-1',
          'customerName': 'Arul',
          'assignedShopOrderId': 'wo-1',
          'assignedShopOrderNumber': 'WO-KAR01-71E63A-20261211183045-A1B',
          'erpOrderNumber': 'ERP-261211-0001',
        });
        expect(
          customOrd.assignedShopOrderNumber,
          'WO-KAR01-71E63A-20261211183045-A1B',
        );
        expect(customOrd.erpOrderNumber, 'ERP-261211-0001');

        final skuCfg = SkuBatchConfigModel.fromJson({
          'customerOrderPattern': '{PREFIX}-{YY}{MM}-{SEQ}',
          'customerOrderPrefix': 'ORN',
          'customOrderPattern': '{PREFIX}-{CUSTID}-{RAND}',
          'customOrderPrefix': 'CUS',
          'kaarigarOrderPattern': '{PREFIX}-{KAARIGARID}-{SEQ}',
          'kaarigarOrderPrefix': 'JOB',
          'erpOrderPattern': '{PREFIX}-{YY}{MM}{DD}-{SEQ}',
          'erpOrderPrefix': 'ERP',
          'erpOrderSeqDigits': 5,
          'erpOrderStartSeq': 10,
          'erpOrderResetScope': 'monthly',
        });
        expect(skuCfg.customerOrderPrefix, 'ORN');
        expect(skuCfg.customOrderPrefix, 'CUS');
        expect(skuCfg.kaarigarOrderPrefix, 'JOB');
        expect(skuCfg.erpOrderPrefix, 'ERP');
        expect(skuCfg.erpOrderSeqDigits, 5);
        expect(skuCfg.erpOrderStartSeq, 10);
        expect(skuCfg.erpOrderResetScope, 'monthly');
        expect(skuCfg.toJson()['erpOrderResetScope'], 'monthly');
      },
    );

    test(
      'RBAC canAccess enforces staff profile permissions for non-super-admins while Admin has full access',
      () async {
        SharedPreferences.setMockInitialValues({});
        final erp = ErpStore(
          client: MockClient((req) async {
            if (req.url.path.contains('/sku')) {
              return http.Response('{"sku":"GLD-22-001"}', 200);
            }
            return http.Response('[]', 200);
          }),
        );
        erp.currentStaffProfile = StaffPermissionProfileModel(
          userId: 'staff-1',
          userName: 'Billing Clerk',
          phone: '9999900001',
          isActive: true,
          permissions: {
            'orders': {'view': true, 'edit': true, 'create': false},
            'billing': {'view': true, 'edit': false, 'create': true},
          },
        );

        await TokenManager.saveToken('tok', role: 'seller_staff');
        expect(
          erp.canAccess(isOwner: true, screen: 'orders', action: 'edit'),
          isTrue,
        );
        expect(
          erp.canAccess(isOwner: true, screen: 'billing', action: 'edit'),
          isFalse,
        );
        expect(
          erp.canAccess(isOwner: true, screen: 'billing', action: 'create'),
          isTrue,
        );
        expect(
          erp.canAccess(isOwner: true, screen: 'workshop', action: 'edit'),
          isFalse,
        );

        // Super Admin ('admin') bypasses staff profile restrictions cleanly
        await TokenManager.saveToken('tok', role: 'admin');
        expect(erp.isSuperAdmin, isTrue);
        expect(
          erp.canAccess(isOwner: true, screen: 'billing', action: 'edit'),
          isTrue,
        );
        expect(
          erp.canAccess(isOwner: true, screen: 'workshop', action: 'delete'),
          isTrue,
        );
        await TokenManager.clearToken();
      },
    );

    testWidgets(
      'CustomOrderAssignmentPreviewCard shows full customer order specs, images and videos',
      (tester) async {
        final order = CustomOrderModel(
          id: 'cord-media-1',
          customOrderNumber: 'CORD-71E63A-20261211183045-A1',
          customerId: 'c-1',
          customerName: 'Arul',
          customerPhone: '8667395753',
          assignedShopOrderNumber: 'WO-KAR01-71E63A-20261211183045-X9',
          erpOrderNumber: 'ERP-261211-0001',
          items: [
            const CustomOrderItem(
              id: 'i-1',
              itemName: '22K GOLD Ring',
              metal: 'GOLD',
              purity: '22K',
              quantity: 2,
              grossWeightMinGrams: 8.5,
              grossWeightMaxGrams: 9.5,
              designImages: ['https://example.com/ring.gif'],
              designVideos: ['https://example.com/ring.mp4'],
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CustomOrderAssignmentPreviewCard(order: order),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.textContaining('CORD-71E63A-20261211183045-A1'), findsOneWidget);
        expect(
          find.textContaining('ERP: ERP-261211-0001'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Kaarigar WO: WO-KAR01-71E63A-20261211183045-X9'),
          findsOneWidget,
        );
        expect(find.textContaining('22K GOLD Ring (Qty: 2)'), findsOneWidget);
        expect(find.textContaining('Attached Customer Media (1 image(s) · 1 video(s))'), findsOneWidget);
        expect(find.text('Video 1'), findsOneWidget);
      },
    );

    testWidgets(
      'Custom Order & Stock Creation show Size field ONLY when selected Item has Sizes in Master Hub',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final config = BusinessConfigProvider();
        await config.load();
        final commerce = CommerceStore(seedDemoData: false);
        await tester.runAsync(() async {
          await Future.wait([
            commerce.savePurity(
              const PurityMasterEntry(
                id: 'pur-22',
                metalId: '',
                name: '22K',
                karat: '22K',
                fineness: 916,
                hallmarkStandard: 'BIS 916',
              ),
            ),
            commerce.saveMetal(
              const MetalMasterEntry(
                id: 'met-gold',
                name: 'GOLD',
                shortCode: 'GLD',
                purityId: 'pur-22',
                purityKarat: '22K',
              ),
            ),
            commerce.saveItemMaster(
              const ItemMasterEntry(
                id: 'item-ring',
                name: 'Ring',
                shortCode: 'RNG',
                metalId: 'met-gold',
                metalName: 'GOLD',
                purityKarat: '22K',
              ),
            ),
            commerce.saveItemMaster(
              const ItemMasterEntry(
                id: 'item-chain',
                name: 'Chain',
                shortCode: 'CHN',
                metalId: 'met-gold',
                metalName: 'GOLD',
                purityKarat: '22K',
              ),
            ),
            commerce.saveSize(
              const SizeMasterEntry(
                id: 'siz-r14',
                category: 'Ring',
                sizeLabel: '14',
                standardMm: '17.2 mm',
              ),
            ),
          ]);
        });

        final erp = ErpStore(
          client: MockClient((req) async {
            if (req.url.path.contains('/sku')) {
              return http.Response('{"sku":"GLD-22-001"}', 200);
            }
            return http.Response('[]', 200);
          }),
        );
        final auth = AuthProvider();

        Future<void> pumpHost(Widget child) async {
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: commerce),
                ChangeNotifierProvider.value(value: erp),
                ChangeNotifierProvider.value(value: auth),
                ChangeNotifierProvider.value(value: config),
              ],
              child: MaterialApp(home: child),
            ),
          );
          await tester.pumpAndSettle();
        }

        // 1. Custom Order Screen — Size hidden until Item with Sizes ('Ring') is chosen
        await pumpHost(const CustomerCustomOrderScreen());
        await tester.tap(find.text('New Custom Order').first);
        await tester.pumpAndSettle();

        expect(find.text('9. SIZE / DIMENSION'), findsNothing);

        // Select Item 'Chain' (has NO sizes in Master Hub) -> Size still hidden
        await tester.tap(find.text('Select jewellery item'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chain').last);
        await tester.pumpAndSettle();
        expect(find.text('9. SIZE / DIMENSION'), findsNothing);

        // Select Item 'Ring' (HAS size 14 in Master Hub) -> Size field appears
        await tester.tap(find.text('Chain').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ring').last);
        await tester.pumpAndSettle();
        expect(find.text('9. SIZE / DIMENSION'), findsOneWidget);

        // Close Custom Order dialog before pumping Stock Creation
        await tester.tap(find.byIcon(Icons.close).first);
        await tester.pumpAndSettle();

        // 2. Stock Creation Screen — Size hidden when 'Chain' picked, visible when 'Ring' picked
        await pumpHost(const OwnerProductFormScreen(productId: null));
        expect(find.byKey(const ValueKey('product-size-selector')), findsNothing);

        await tester.ensureVisible(
          find.byKey(const ValueKey('product-item-selector')),
        );
        await tester.tap(find.byKey(const ValueKey('product-item-selector')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Chain (CHN)').last);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('product-size-selector')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('product-item-selector')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Ring (RNG)').last);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('product-size-selector')), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerSkuSettingsScreen configures ERP, Customer, Custom, and Kaarigar Order formats',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final erp = ErpStore(
          client: MockClient((req) async {
            if (req.url.path.contains('/settings/sku-batch')) {
              return http.Response(
                '{"skuFormatMode":"alphanumeric","seqMode":"numeric","pattern":"{METAL}-{ITEM}-{SEQ}","delimiter":"-","seqDigits":4,"startSeq":1,"scope":"per_metal_item","batchFormatMode":"alphanumeric","batchSeqMode":"numeric","batchPattern":"{PREFIX}-{YY}{MM}{DD}-{SEQ}","batchPrefix":"BAT","batchDelimiter":"-","batchSeqDigits":3,"batchStartSeq":1,"batchResetScope":"daily","customerOrderPattern":"{PREFIX}-{YYYY}-{RAND}","customerOrderPrefix":"ORD","customOrderPattern":"{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}","customOrderPrefix":"CORD","kaarigarOrderPattern":"{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}","kaarigarOrderPrefix":"WO","erpOrderPattern":"{PREFIX}-{YY}{MM}{DD}-{SEQ}","erpOrderPrefix":"ERP","erpOrderSeqDigits":4,"erpOrderStartSeq":1,"erpOrderResetScope":"daily"}',
                200,
              );
            }
            return http.Response('[]', 200);
          }),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [ChangeNotifierProvider.value(value: erp)],
            child: const MaterialApp(home: OwnerSkuSettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('SKU, Batch & Order Numbering Studio'),
          findsOneWidget,
        );
        expect(
          find.text('3. Internal ERP Master Order # Format (Linked 3-Way Key)'),
          findsOneWidget,
        );
        expect(
          find.text('4. Customer Order # Format (Checkout & Reservations)'),
          findsOneWidget,
        );
        expect(
          find.text('5. Customer Custom Design Order # Format'),
          findsOneWidget,
        );
        expect(
          find.text('6. Kaarigar / Workshop Order # Format'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'OwnerProductFormScreen cascades Metal -> Item -> Design immediately and clears incompatible selections',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final commerce = CommerceStore(seedDemoData: false);
        await tester.runAsync(() async {
          await Future.wait([
            commerce.saveMetal(
              const MetalMasterEntry(
                id: 'met-gld',
                name: 'Gold',
                shortCode: 'GLD',
                purityKarat: '22K',
              ),
            ),
            commerce.saveMetal(
              const MetalMasterEntry(
                id: 'met-rgd',
                name: 'Rose Gold',
                shortCode: 'RGD',
                purityKarat: '18K',
              ),
            ),
            commerce.saveItemMaster(
              const ItemMasterEntry(
                id: 'ite-bng',
                name: 'Bangle',
                shortCode: 'BNG',
                metalId: 'met-gld',
                metalName: 'Gold',
              ),
            ),
            commerce.saveItemMaster(
              const ItemMasterEntry(
                id: 'ite-ear',
                name: 'Stud Earring',
                shortCode: 'EAR',
                metalId: 'met-rgd',
                metalName: 'Rose Gold',
              ),
            ),
            commerce.saveCategoryMaster(
              const CategoryMasterEntry(
                id: 'cat-nak',
                name: 'Peacock Nakshi',
                shortCode: 'NAK',
                itemId: 'ite-ear',
                itemName: 'Stud Earring',
                metalName: 'Rose Gold',
              ),
            ),
            commerce.saveCategoryMaster(
              const CategoryMasterEntry(
                id: 'cat-rf',
                name: 'Royal Filigree',
                shortCode: 'RF',
                itemId: 'ite-rng',
                itemName: 'Ring',
                metalName: 'Gold',
              ),
            ),
          ]);
        });
        final erp = ErpStore(
          client: MockClient((req) async {
            if (req.url.path.contains('generate-sku') ||
                req.url.path.contains('sku/next')) {
              return http.Response('{"sku":"RGD-EAR-0001"}', 200);
            }
            return http.Response('[]', 200);
          }),
        );
        final auth = AuthProvider()..signInAsDemo(UserRole.owner);
        final config = BusinessConfigProvider();
        await tester.runAsync(() => config.load());

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: commerce),
              ChangeNotifierProvider.value(value: erp),
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: config),
            ],
            child: const MaterialApp(
              home: OwnerProductFormScreen(productId: null),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Pick Gold -> Item Bangle
        await tester.tap(find.byKey(const ValueKey('product-metal-selector')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Gold (GLD)').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('product-item-selector')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Bangle (BNG)'), findsOneWidget);
        expect(find.textContaining('Stud Earring (EAR)'), findsNothing);
        await tester.tap(find.textContaining('Bangle (BNG)').last);
        await tester.pumpAndSettle();

        // Switch Metal to Rose Gold -> clears Bangle & shows only Rose Gold items
        await tester.tap(find.byKey(const ValueKey('product-metal-selector')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Rose Gold (RGD)').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('product-item-selector')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Stud Earring (EAR)'), findsOneWidget);
        expect(find.textContaining('Bangle (BNG)'), findsNothing);
        await tester.tap(find.textContaining('Stud Earring (EAR)').last);
        await tester.pumpAndSettle();

        // Design dropdown immediately shows Stud Earring designs only
        await tester.tap(find.byKey(const ValueKey('product-design-selector')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Peacock Nakshi (NAK)'), findsOneWidget);
        expect(find.textContaining('Royal Filigree (RF)'), findsNothing);
        await tester.tap(find.textContaining('Peacock Nakshi (NAK)').last);
        await tester.pumpAndSettle();
      },
    );
  });
}
