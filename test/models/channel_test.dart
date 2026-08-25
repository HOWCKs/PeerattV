import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/channel.dart';

void main() {
  group('Channel model', () {
    test('fromJson parses correctly', () {
      final json = {
        'id': 'TestChannel.us',
        'name': 'Test Channel',
        'alt_names': ['TC', 'Test'],
        'network': 'Test Network',
        'owners': ['Owner1'],
        'country': 'US',
        'categories': ['news', 'general'],
        'is_nsfw': false,
        'website': 'https://example.com',
      };

      final channel = Channel.fromJson(json);

      expect(channel.id, 'TestChannel.us');
      expect(channel.name, 'Test Channel');
      expect(channel.altNames, ['TC', 'Test']);
      expect(channel.network, 'Test Network');
      expect(channel.country, 'US');
      expect(channel.categories, ['news', 'general']);
      expect(channel.isNsfw, false);
      expect(channel.website, 'https://example.com');
    });

    test('fromJson handles missing optional fields', () {
      final json = {
        'id': 'Minimal.id',
        'name': 'Minimal',
        'country': 'BR',
      };

      final channel = Channel.fromJson(json);

      expect(channel.id, 'Minimal.id');
      expect(channel.name, 'Minimal');
      expect(channel.country, 'BR');
      expect(channel.altNames, isEmpty);
      expect(channel.categories, isEmpty);
      expect(channel.isNsfw, false);
    });

    test('searchableText contains relevant fields', () {
      final channel = Channel(
        id: 'ABC.us',
        name: 'News Channel',
        altNames: ['NC'],
        owners: [],
        country: 'US',
        broadcastArea: [],
        languages: [],
        categories: ['news'],
        isNsfw: false,
      );

      final searchable = channel.searchableText;
      expect(searchable, contains('news channel'));
      expect(searchable, contains('abc.us'));
      expect(searchable, contains('nc'));
    });

    test('toJson roundtrip', () {
      final original = Channel(
        id: 'Test.id',
        name: 'Test',
        altNames: ['Alt'],
        network: 'Net',
        owners: ['Owner'],
        country: 'BR',
        categories: ['sports'],
        isNsfw: false,
        broadcastArea: [],
        languages: ['por'],
      );

      final json = original.toJson();
      final restored = Channel.fromJson(json);

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.country, original.country);
    });
  });
}
