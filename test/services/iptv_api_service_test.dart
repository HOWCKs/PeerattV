import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/iptv_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:convert';

void main() {
  group('IptvApiService', () {
    test('fetchChannels parses list', () async {
      final mockClient = MockClient((request) async {
        final data = [
          {
            'id': 'Test.us',
            'name': 'Test Channel',
            'country': 'US',
            'categories': ['news'],
            'is_nsfw': false,
          }
        ];
        return http.Response(jsonEncode(data), 200);
      });

      final service = IptvApiService(client: mockClient);
      final channels = await service.fetchChannels();

      expect(channels.length, 1);
      expect(channels.first.id, 'Test.us');
      expect(channels.first.name, 'Test Channel');
    });

    test('fetchChannels uses the configured metadata base URL', () async {
      final mockClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://worker.example/api/iptv/channels.json',
        );
        return http.Response('[]', 200);
      });

      final service = IptvApiService(
        client: mockClient,
        baseUrl: 'https://worker.example/api/iptv/',
      );
      final channels = await service.fetchChannels();

      expect(channels, isEmpty);
      service.dispose();
    });

    test('fetchStreams parses list', () async {
      final mockClient = MockClient((request) async {
        final data = [
          {
            'channel': 'Test.us',
            'url': 'https://example.com/stream.m3u8',
            'title': 'Test Stream',
          }
        ];
        return http.Response(jsonEncode(data), 200);
      });

      final service = IptvApiService(client: mockClient);
      final streams = await service.fetchStreams();

      expect(streams.length, 1);
      expect(streams.first.url, 'https://example.com/stream.m3u8');
    });

    test('fetchLogos parses list', () async {
      final mockClient = MockClient((request) async {
        final data = [
          {
            'channel': 'Test.us',
            'url': 'https://example.com/logo.png',
            'in_use': true,
          }
        ];
        return http.Response(jsonEncode(data), 200);
      });

      final service = IptvApiService(client: mockClient);
      final logos = await service.fetchLogos();

      expect(logos.length, 1);
      expect(logos.first.channel, 'Test.us');
    });

    test('throws ApiException on non-200', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Not Found', 404);
      });

      final service = IptvApiService(client: mockClient);

      await expectLater(service.fetchChannels(), throwsA(isA<ApiException>()));
    });

    test('throws ApiException on timeout', () async {
      final mockClient = MockClient((request) async {
        await Future.delayed(const Duration(seconds: 20));
        return http.Response('[]', 200);
      });

      final service = IptvApiService(client: mockClient);

      await expectLater(service.fetchChannels(), throwsA(isA<ApiException>()));
    }, timeout: const Timeout(Duration(seconds: 25)));
  });
}
