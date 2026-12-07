import 'dart:convert';

import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/features/notebook/data/agenda_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('un carnet protégé exige la preuve, un carnet classique peut envoyer le code immédiatement', () async {
    const String email = 'prof@example.invalid';
    for (final (protected, cancel) in [(true, false), (true, true), (false, false)]) {
      int attempts = 0;
      int challenges = 0;
      final api = AgendaApi(
        client: MockClient((r) async {
          attempts++;
          expect(r.url.toString(), 'https://mon-carnet.example/api/auth/request');
          final Map<String, dynamic> data = jsonDecode(r.body) as Map<String, dynamic>;
          expect(data['email'], email);
          if (protected && attempts == 1) {
            return http.Response('{"data":{"message":"Vérification requise"}}', 428);
          }
          expect(data['challengeToken'], protected ? 'proof' : null);
          return http.Response('{"ok":true}', 200);
        }),
      );
      final bool sent = await api.requestCode(
        'https://mon-carnet.example',
        email,
        challenge: () async {
          challenges++;
          return cancel ? null : 'proof';
        },
      );
      expect(sent, !cancel);
      expect(attempts, protected && !cancel ? 2 : 1);
      expect(challenges, protected ? 1 : 0);
    }
  });

  test('un refus ou une panne ne déclenche pas de boucle de vérification', () async {
    final api = AgendaApi(client: MockClient((_) async => http.Response('{}', 503)));
    await expectLater(api.requestCode('https://mon-carnet.example', 'prof@example.invalid', challenge: () async => fail('challenge inattendu')), throwsA(isA<ApiException>()));
  });
}
