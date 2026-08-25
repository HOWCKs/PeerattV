import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/channel.dart';
import 'package:peerattv/models/enriched_channel.dart';
import 'package:peerattv/models/stream.dart';

void main() {
  group('EnrichedChannel model', () {
    late Channel channel;
    late List<ChannelStream> streams;

    setUp(() {
      channel = Channel(
        id: 'Test.us',
        name: 'Test Channel',
        altNames: [],
        owners: [],
        country: 'US',
        broadcastArea: [],
        languages: [],
        categories: ['news'],
        isNsfw: false,
      );

      streams = [
        ChannelStream(channel: 'Test.us', title: 'SD', url: 'https://example.com/sd.m3u8', quality: '480p'),
        ChannelStream(channel: 'Test.us', title: 'HD', url: 'https://example.com/hd.m3u8', quality: '720p'),
        ChannelStream(channel: 'Test.us', title: 'FHD', url: 'https://example.com/fhd.m3u8', quality: '1080p'),
      ];
    });

    test('bestStream prefers higher quality HLS', () {
      final enriched = EnrichedChannel(channel: channel, streams: streams, logoUrl: null);

      expect(enriched.hasStream, true);
      expect(enriched.hasHlsStream, true);
      expect(enriched.bestStream?.quality, '1080p');
    });

    test('hasStream false when no streams', () {
      final enriched = EnrichedChannel(channel: channel, streams: [], logoUrl: null);

      expect(enriched.hasStream, false);
      expect(enriched.hasHlsStream, false);
      expect(enriched.bestStream, isNull);
    });

    test('bestStream fallback to valid non-HLS', () {
      final nonHls = [
        ChannelStream(channel: 'Test.us', title: 'MP4', url: 'https://example.com/video.mp4'),
      ];
      final enriched = EnrichedChannel(channel: channel, streams: nonHls, logoUrl: null);

      expect(enriched.hasHlsStream, false);
      expect(enriched.hasStream, true);
      expect(enriched.bestStream?.url, 'https://example.com/video.mp4');
    });
  });
}
