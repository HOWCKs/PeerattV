import 'package:flutter/material.dart';
import '../models/stream.dart';

/// Placeholder para Etapa 4 - será implementado com video_player na Etapa 5
class VideoPlayerWidget extends StatelessWidget {
  final ChannelStream stream;
  final Function(String)? onError;

  const VideoPlayerWidget({super.key, required this.stream, this.onError});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.play_circle_fill, size: 64, color: Colors.white70),
            const SizedBox(height: 12),
            Text(
              'Player HLS será implementado na Etapa 5',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              stream.url,
              style: const TextStyle(color: Colors.white38, fontSize: 11),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            if (stream.isHls)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.green.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                child: const Text('HLS • m3u8', style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }
}
