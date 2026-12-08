import 'dart:convert';

import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/subscription/presentation/subscription_panel.dart';
import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/finder_checks.dart';

class _Workspace extends Workspace {
  _Workspace({required super.api});

  int synchronizations = 0;
  @override
  Future<void> sync({bool refreshCourses = false}) async {
    synchronizations++;
  }
}

void main() {
  const account = Session(
    origin: 'https://notebook.example',
    email: 'prof@example.test',
    token: 'token',
  );
  test('un autre serveur et le carnet local ne proposent pas les achats de cette distribution', () {
    check(SubscriptionPanel.keyFor(account)).isNull;
    check(SubscriptionPanel.keyFor(const Session.local())).isNull;
  });

  testWidgets(
    'le paiement web utilise le carnet choisi et revérifie le droit au retour',
    (tester) async {
      final opened = <String>[];
      final requests = <http.Request>[];
      const browser = MethodChannel('plugins.flutter.io/url_launcher');
      final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(browser, (call) async {
        check(call.method).equals('launch');
        check(call.arguments['headers'] as Map<dynamic, dynamic>).isEmpty;
        opened.add(call.arguments['url'] as String);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(browser, null));
      var active = false;
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'enabled': true, 'active': active}),
          200,
        );
      });
      addTearDown(client.close);
      final w = _Workspace(api: AgendaApi(client: client))..session = account;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => w)],
          child: MaterialApp(
            builder: (context, child) => LatteFrame(child: child),
            home: const Scaffold(
              body: SubscriptionPanel(session: account, apiKey: null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      check(find.text('Restaurer mes achats')).findsNothing();
      await tester.tap(find.text('Souscrire sur le web'));
      await tester.pumpAndSettle();
      check(opened.single).equals('${account.origin}/inscription');
      check(requests.single.method).equals('GET');
      check(requests.single.url.toString()).equals('${account.origin}/api/billing');
      active = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      check(requests).length.equals(2);
      check(requests.last.method).equals('POST');
      check(requests.last.url.toString()).equals('${account.origin}/api/billing/refresh');
      check(requests.last.headers['Authorization']).equals('Bearer token');
      check(w.synchronizations).equals(1);
      check(find.text('Souscrire sur le web')).findsNothing();
      await tester.tap(find.text('Gérer mon abonnement sur le web'));
      await tester.pumpAndSettle();
      check(Uri.parse(opened.last).path).equals('/connexion');
      check(Uri.parse(opened.last).queryParameters['suivant']).equals('/carnet/compte');
    },
  );

  for (final String? key in [null, 'appl_fixture']) {
    testWidgets('un compte dispensé affiche son accès offert sans ouvrir la boutique (clé $key)', (tester) async {
      final List<String> calls = [];
      const channel = MethodChannel('purchases_flutter');
      final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final client = MockClient((request) async {
        calls.add(request.url.path);
        return http.Response(jsonEncode({'enabled': false, 'active': true, 'exempt': true}), 200);
      });
      addTearDown(client.close);
      final workspace = Workspace(api: AgendaApi(client: client))..session = account;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => workspace)],
          child: MaterialApp(
            builder: (context, child) => LatteFrame(child: child),
            home: Scaffold(
              body: SubscriptionPanel(session: account, apiKey: key),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      check(calls).deepEquals(['/api/billing']);
      check(find.text('Accès offert par ce serveur.')).findsOne();
      check(find.text('Gérer mon abonnement')).findsNothing();
      check(find.text('Gérer mon abonnement sur le web')).findsNothing();
      check(find.text('Restaurer mes achats')).findsNothing();
      check(find.text('Souscrire sur le web')).findsNothing();
    });
  }

  testWidgets('le choix annuel transmet le package affiché au paiement natif', (tester) async {
    const String user = 'test-user';
    final List<String> purchases = [];
    Map<String, Object> package(String cycle, double price, String label) => {
      'identifier': cycle,
      'packageType': cycle.toUpperCase(),
      'product': {
        'identifier': 'carnet:$cycle',
        'description': 'Carnet',
        'title': 'Carnet',
        'price': price,
        'priceString': label,
        'currencyCode': 'EUR',
      },
      'presentedOfferingContext': {'offeringIdentifier': 'default'},
    };
    const channel = MethodChannel('purchases_flutter');
    final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isConfigured':
          return true;
        case 'getAppUserID':
          return user;
        case 'getOfferings':
          return {
            'all': {},
            'current': {
              'identifier': 'default',
              'serverDescription': 'Carnet',
              'metadata': {},
              'availablePackages': [],
              'monthly': package('monthly', 0.99, '0,99 €'),
              'annual': package('annual', 9.99, '9,99 €'),
            },
          };
        case 'purchasePackage':
          purchases.add(call.arguments['packageIdentifier'] as String);
          throw PlatformException(code: '1'); // The store sheet was cancelled.
        default:
          throw StateError(call.method);
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final client = MockClient((_) async => http.Response(jsonEncode({'enabled': true, 'active': false, 'appUserId': user}), 200));
    addTearDown(client.close);
    final workspace = Workspace(api: AgendaApi(client: client))..session = account;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((_) => workspace)],
        child: MaterialApp(
          builder: (context, child) => LatteFrame(child: child),
          home: const Scaffold(
            body: SubscriptionPanel(session: account, apiKey: 'appl_fixture'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    check(find.text('Souscrire · 0,99 € / mois')).findsOne();
    await tester.tap(find.text('Annuel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Souscrire · 9,99 € / an'));
    await tester.pumpAndSettle();
    check(purchases).deepEquals(['annual']);
  });

  testWidgets('restaurer un achat attend la confirmation du serveur', (
    tester,
  ) async {
    const id = 'opaque-user';
    final calls = <String>[];
    final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('purchases_flutter');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'isConfigured' => true,
        'getAppUserID' => id,
        'getOfferings' => {'all': {}, 'currentOfferingId': null},
        'restorePurchases' => {
          'entitlements': {'all': {}, 'active': {}},
          'allPurchaseDates': {},
          'activeSubscriptions': ['monthly'],
          'allPurchasedProductIdentifiers': ['monthly'],
          'nonSubscriptionTransactions': [],
          'firstSeen': '2026-01-01',
          'originalAppUserId': id,
          'allExpirationDates': {},
          'requestDate': '2026-01-01',
        },
        _ => throw StateError(call.method),
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final client = MockClient((request) async {
      check(request.headers['Authorization']).equals('Bearer token');
      calls.add(request.url.path);
      return http.Response(
        jsonEncode({'enabled': true, 'active': false, 'appUserId': id}),
        200,
      );
    });
    addTearDown(client.close);
    final w = Workspace(api: AgendaApi(client: client))..session = account;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((_) => w)],
        child: MaterialApp(
          builder: (context, child) => LatteFrame(child: child),
          home: const Scaffold(
            body: SubscriptionPanel(session: account, apiKey: 'appl_fixture'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurer mes achats'));
    await tester.pumpAndSettle();
    check(calls).containsEqualInOrder([
      'getOfferings',
      'restorePurchases',
      '/api/billing/refresh',
    ]);
    check(find.text('Votre carnet synchronisé est actif.')).findsNothing();
    check(find.text('Aucun abonnement actif retrouvé pour ce compte.')).findsOne();
  });
}
