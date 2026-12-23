import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kostku/core/services/place_search_service.dart';

void main() {
  test('explicit search returns real response choices, rejects invalid coordinates, and caches', () async {
    int requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.url.queryParameters['q'], 'Peterongan, Jombang');
      return http.Response(
        jsonEncode([
          {
            'name': 'Peterongan',
            'display_name': 'Peterongan, Jombang, Jawa Timur',
            'lat': '-7.53',
            'lon': '112.28',
            'category': 'boundary',
            'address': {'county': 'Jombang', 'state': 'Jawa Timur'},
            'boundingbox': ['-7.55', '-7.51', '112.26', '112.30'],
          },
          {
            'name': 'Peterongan',
            'display_name': 'Peterongan, Semarang, Jawa Tengah',
            'lat': '-6.99',
            'lon': '110.43',
            'addresstype': 'suburb',
            'address': {'city': 'Semarang', 'state': 'Jawa Tengah'},
          },
          {
            'name': 'invalid',
            'display_name': 'invalid',
            'lat': '999',
            'lon': '999',
          },
        ]),
        200,
      );
    });
    addTearDown(client.close);
    final service = PlaceSearchService(
      client: client,
      endpoint: Uri.parse('https://example.test/search'),
    );
    final first = await service.search('Peterongan, Jombang');
    expect(first, hasLength(1));
    expect(first.first.label, contains('Jombang'));
    expect(first.first.bounds!.contains(-7.53, 112.28), isTrue);
    expect(first.any((place) => place.label.contains('Semarang')), isFalse);
    expect(await service.search('Peterongan, Jombang'), same(first));
    expect(requests, 1);
  });
  test('provider failure is explicit, never a guessed location', () async {
    final client = MockClient((_) async => http.Response('unavailable', 503));
    addTearDown(client.close);
    final service = PlaceSearchService(
      client: client,
      endpoint: Uri.parse('https://example.test/search'),
    );
    await expectLater(
      service.search('Jombang'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test(
    'Photon decodes longitude first and includes administrative address',
    () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['q'], 'Gedangan Mojowarno Jombang');
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.2, -7.5],
                },
                'properties': {
                  'name': 'Gedangan',
                  'district': 'Mojowarno',
                  'county': 'Jombang',
                  'state': 'Jawa Timur',
                  'country': 'Indonesia',
                  'osm_value': 'village',
                  'extent': [112.19, -7.49, 112.21, -7.51],
                },
              },
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [110.4, -7.0],
                },
                'properties': {'name': 'Gedangan', 'county': 'Semarang'},
              },
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      final service = PlaceSearchService(
        client: client,
        endpoint: Uri.parse('https://example.test/api'),
      );
      final found = await service.search('Gedangan Mojowarno Jombang');
      expect(found, hasLength(1));
      expect(
        found.single.label,
        'Gedangan, Mojowarno, Jombang, Jawa Timur, Indonesia',
      );
      expect(found.single.latitude, -7.5);
      expect(found.single.longitude, 112.2);
      expect(found.single.bounds!.contains(-7.5, 112.2), isTrue);
      expect(found.single.matchNote, isNull);
    },
  );

  test(
    'single-name ambiguity prefers Jombang but preserves honest alternatives',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [110.4, -7.0],
                },
                'properties': {'name': 'Peterongan', 'county': 'Semarang'},
              },
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.2, -7.5],
                },
                'properties': {'name': 'Peterongan', 'county': 'Jombang'},
              },
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      final service = PlaceSearchService(
        client: client,
        endpoint: Uri.parse('https://example.test/api'),
      );
      final found = await service.search('Peterongan');
      expect(found, hasLength(2));
      expect(found.first.label, contains('Jombang'));
      expect(found.last.label, contains('Semarang'));
    },
  );

  test(
    'shorter retrieval never silently substitutes an unrelated region',
    () async {
      final queries = <String>[];
      final client = MockClient((request) async {
        queries.add(request.url.queryParameters['q']!);
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [110.4, -7.0],
                },
                'properties': {'name': 'Peterongan', 'county': 'Semarang'},
              },
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      final service = PlaceSearchService(
        client: client,
        endpoint: Uri.parse('https://example.test/api'),
      );
      final found = await service.search('Peterongan Jombang');
      expect(found, isEmpty);
      expect(queries, ['Peterongan Jombang', 'peterongan']);
    },
  );

  test(
    'partially verified locality is not returned as a matching district',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.2, -7.5],
                },
                'properties': {'name': 'Gedangan', 'county': 'Jombang'},
              },
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      final service = PlaceSearchService(
        client: client,
        endpoint: Uri.parse('https://example.test/api'),
      );
      final found = await service.search('Gedangan Mojowarno Jombang');
      expect(found, isEmpty);
    },
  );

  test(
    'postcode resolves only a documented Gedangan; exclude roads and schools',
    () async {
      // Synthetic coordinates: the application never hardcodes actual points.
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.30, -7.49],
                },
                'properties': {
                  'name': 'Gedangan',
                  'osm_value': 'hamlet',
                  'county': 'Jombang',
                  'state': 'East Java',
                  'country': 'Indonesia',
                  'postcode': '61481',
                },
              },
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.29, -7.60],
                },
                'properties': {
                  'name': 'Gedangan',
                  'osm_value': 'village',
                  'city': 'Jombang',
                  'state': 'East Java',
                  'country': 'Indonesia',
                  'postcode': '61475',
                },
              },
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [112.31, -7.50],
                },
                'properties': {
                  'name': 'Jalan Alas Gedangan',
                  'osm_value': 'road',
                  'county': 'Jombang',
                  'state': 'East Java',
                  'country': 'Indonesia',
                  'postcode': '61475',
                },
              },
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [110.50, -7.51],
                },
                'properties': {
                  'name': 'SD N 02 Jombang',
                  'street': 'Jalan Gedangan',
                  'locality': 'Gedangan',
                  'county': 'Boyolali',
                  'state': 'Central Java',
                  'country': 'Indonesia',
                  'postcode': '57362',
                },
              },
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      final service = PlaceSearchService(
        client: client,
        endpoint: Uri.parse('https://example.test/api'),
      );
      final found = await service.search('Gedangan Mojowarno Jombang');
      expect(found, hasLength(1));
      expect(
        found.single.label,
        'Gedangan, Mojowarno, Jombang, Jawa Timur, 61475, Indonesia',
      );
      expect(found.single.administrativeReference, contains('Pemkab Jombang'));
      expect(found.single.latitude, -7.60);
      expect(found.single.longitude, 112.29);
    },
  );

  test(
    'same postcode with conflicting district never authorizes enrichment',
    () {
      final place = PlaceSelection.fromPhotonFeature({
        'geometry': {
          'type': 'Point',
          'coordinates': [112.29, -7.60],
        },
        'properties': {
          'name': 'Gedangan',
          'osm_value': 'village',
          'district': 'Kecamatan Lain',
          'county': 'Jombang',
          'state': 'East Java',
          'country': 'Indonesia',
          'postcode': '61475',
        },
      });
      expect(place?.administrativeReference, isNull);
      expect(place?.label, isNot(contains('Mojowarno')));
    },
  );

  test(
    'street names and school names do not substitute geographic qualifiers',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'Point',
                  'coordinates': [110.5, -7.5],
                },
                'properties': {
                  'name': 'Gedangan',
                  'street': 'Jalan Jombang',
                  'county': 'Boyolali',
                  'state': 'Central Java',
                  'osm_value': 'village',
                },
              },
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      final service = PlaceSearchService(
        client: client,
        endpoint: Uri.parse('https://example.test/api'),
      );
      expect(await service.search('Gedangan Jombang'), isEmpty);
    },
  );
}
