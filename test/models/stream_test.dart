import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/stream.dart';

void main() {
  group('ChannelStream model', () {
    test('fromJson parses correctly', () {
      final json = {
        'channel': 'TestChannel.us',
        'title': 'Test Stream',
        'url': 'https://example.com/stream.m3u8',
        'quality': '720p',
      };

      final stream = ChannelStream.fromJson(json);

      expect(stream.channel, 'TestChannel.us');
      expect(stream.title, 'Test Stream');
      expect(stream.url, 'https://example.com/stream.m3u8');
      expect(stream.quality, '720p');
      expect(stream.isHls, true);
      expect(stream.isValidUrl, true);
    });

    test('isHls detection', () {
      final hls = ChannelStream(title: 'HLS', url: 'https://example.com/live.m3u8');
      final mp4 = ChannelStream(title: 'MP4', url: 'https://example.com/video.mp4');
      final empty = ChannelStream(title: 'Empty', url: '');

      expect(hls.isHls, true);
      expect(mp4.isHls, false);
      expect(empty.isValidUrl, false);
    });

    test('handles http_referrer legacy field', () {
      final json = {
        'channel': 'Test.us',
        'url': 'https://example.com/stream.m3u8',
        'http_referrer': 'https://example.com',
      };

      final stream = ChannelStream.fromJson(json);
      expect(stream.referrer, 'https://example.com');
    });

    test('toJson roundtrip', () {
      final original = ChannelStream(
        channel: 'Test.us',
        title: 'Test',
        url: 'https://example.com/stream.m3u8',
        quality: '1080p',
      );

      final json = original.toJson();
      final restored = ChannelStream.fromJson(json);

      expect(restored.channel, original.channel);
      expect(restored.url, original.url);
      expect(restored.quality, original.quality);
    });
  });
}
