import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kostku/core/services/reverse_address_service.dart';

void main() {
  test(
    'reverse sends original coordinates and parses formatted address',
    () async {
      final service = ReverseAddressService(
        apiKey: 'test-only',
        useOnline: true,
        client: MockClient((request) async {
          expect(request.url.host, 'api.geoapify.com');
          expect(request.url.queryParameters['lat'], '-7.54');
          expect(request.url.queryParameters['lon'], '112.23');
          return http.Response(
            jsonEncode({
              'results': [
                {'formatted': 'Alamat uji, Jombang', 'county': 'Jombang'},
              ],
            }),
            200,
          );
        }),
      );
      final result = await service.reverse(-7.54, 112.23);
      expect(result?.address, 'Alamat uji, Jombang');
      expect(result?.area, 'Jombang');
    },
  );

  test('unconfigured web reverse never sends coordinates', () async {
    final service = ReverseAddressService(
      apiKey: '',
      useOnline: true,
      photonUrl: '',
      client: MockClient(
        (request) async => throw StateError('Unexpected HTTP request'),
      ),
    );
    expect(service.available, isFalse);
    expect(await service.reverse(-7.54, 112.23), isNull);
  });

  test('empty provider response is not an invented address', () async {
    final service = ReverseAddressService(
      apiKey: 'test-only',
      useOnline: true,
      client: MockClient(
        (request) async => http.Response('{"results":[]}', 200),
      ),
    );
    expect(await service.reverse(-7.54, 112.23), isNull);
  });

  test(
    'web reverse works without Geoapify key via configured Photon',
    () async {
      final client = MockClient((request) async {
        expect(request.url.host, 'example.test');
        expect(request.url.queryParameters['lat'], '-7.54');
        expect(request.url.queryParameters['lon'], '112.23');
        expect(request.url.queryParameters.containsKey('apiKey'), isFalse);
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.24, -7.55],
                },
                'properties': {
                  'name': 'Jalan Uji',
                  'county': 'Jombang',
                  'country': 'Indonesia',
                },
              },
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      final service = ReverseAddressService(
        apiKey: '',
        useOnline: true,
        photonUrl: 'https://example.test/reverse',
        client: client,
      );
      expect(service.available, isTrue);
      expect(service.requiresOnlineConsent, isTrue);
      final result = await service.reverse(-7.54, 112.23);
      expect(result?.address, 'Jalan Uji, Jombang, Indonesia');
      expect(result?.source, contains('Photon'));
    },
  );

  test('401 falls back to Photon without forwarding key', () async {
    final hosts = <String>[];
    final client = MockClient((request) async {
      hosts.add(request.url.host);
      if (request.url.host == 'api.geoapify.com') {
        return http.Response('unauthorized', 401);
      }
      expect(request.url.queryParameters.containsKey('apiKey'), isFalse);
      return http.Response('{"features":[]}', 200);
    });
    addTearDown(client.close);
    final service = ReverseAddressService(
      apiKey: 'test-only',
      useOnline: true,
      photonUrl: 'https://example.test/reverse',
      client: client,
    );
    expect(await service.reverse(-7.54, 112.23), isNull);
    expect(hosts, ['api.geoapify.com', 'example.test']);
  });

  test(
    'reverse enriches verified village only and keeps original request point',
    () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['lat'], '-7.6');
        expect(request.url.queryParameters['lon'], '112.29');
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.28, -7.61],
                },
                'properties': {
                  'name': 'Gedangan',
                  'osm_value': 'village',
                  'county': 'Jombang',
                  'state': 'East Java',
                  'postcode': '61475',
                  'country': 'Indonesia',
                },
              },
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      final service = ReverseAddressService(
        apiKey: '',
        useOnline: true,
        photonUrl: 'https://example.test/reverse',
        client: client,
      );
      final result = await service.reverse(-7.6, 112.29);
      expect(
        result?.address,
        'Gedangan, Mojowarno, Jombang, Jawa Timur, 61475, Indonesia',
      );
      expect(result?.source, contains('Pemkab Jombang'));
    },
  );
}
