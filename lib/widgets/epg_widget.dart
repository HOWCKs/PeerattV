import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../models/epg_program.dart';
import '../providers/epg_provider.dart';
import '../utils/category_helper.dart';
import 'epg_timeline_sheet.dart';

class EpgNowPlayingCard extends StatefulWidget {
  final EnrichedChannel enrichedChannel;

  const EpgNowPlayingCard({
    super.key,
    required this.enrichedChannel,
  });

  @override
  State<EpgNowPlayingCard> createState() => _EpgNowPlayingCardState();
}

class _EpgNowPlayingCardState extends State<EpgNowPlayingCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EpgProvider>().loadEpgForChannel(
            widget.enrichedChannel.channel.id,
            channelName: widget.enrichedChannel.channel.name,
            categories: widget.enrichedChannel.channel.categories,
          );
    });
  }

  @override
  void didUpdateWidget(covariant EpgNowPlayingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enrichedChannel.channel.id != widget.enrichedChannel.channel.id) {
      context.read<EpgProvider>().loadEpgForChannel(
            widget.enrichedChannel.channel.id,
            channelName: widget.enrichedChannel.channel.name,
            categories: widget.enrichedChannel.channel.categories,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EpgProvider>(
      builder: (context, epgProvider, _) {
        final channelId = widget.enrichedChannel.channel.id;
        final liveProg = epgProvider.getLiveProgram(channelId);
        final nextProg = epgProvider.getNextProgram(channelId);
        final isLoading = epgProvider.isChannelLoading(channelId);

        if (isLoading && liveProg == null) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 10),
                Text(
                  'Carregando guia de programação (EPG)...',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          );
        }

        if (liveProg == null) {
          return const SizedBox.shrink();
        }

        final catColor = CategoryHelper.getColor(liveProg.category ?? 'general');

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.deepPurpleAccent.withOpacity(0.3)),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with LIVE badge and button
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.redAccent, width: 1),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, color: Colors.redAccent, size: 8),
                        SizedBox(width: 5),
                        Text(
                          'NO AR AGORA',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (liveProg.category != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: catColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        liveProg.category!,
                        style: TextStyle(color: catColor, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  const Spacer(),
                  InkWell(
                    onTap: () => _openFullSchedule(context),
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_month, color: Colors.deepPurpleAccent, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Grade 24h',
                            style: TextStyle(
                              color: Colors.deepPurpleAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Title and schedule time
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      liveProg.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    liveProg.timeRangeFormatted,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),

              if (liveProg.description != null && liveProg.description!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  liveProg.description!,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              const SizedBox(height: 10),

              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: liveProg.progress,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.deepPurpleAccent),
                  minHeight: 5,
                ),
              ),
              const SizedBox(height: 6),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Início: ${liveProg.start.hour.toString().padLeft(2, '0')}:${liveProg.start.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                  Text(
                    liveProg.remainingFormatted,
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Fim: ${liveProg.end.hour.toString().padLeft(2, '0')}:${liveProg.end.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ],
              ),

              // Next upcoming preview
              if (nextProg != null) ...[
                const SizedBox(height: 10),
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.skip_next, size: 16, color: Colors.white38),
                    const SizedBox(width: 6),
                    const Text(
                      'A seguir: ',
                      style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    Expanded(
                      child: Text(
                        '${nextProg.title} (${nextProg.start.hour.toString().padLeft(2, '0')}:${nextProg.start.minute.toString().padLeft(2, '0')})',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _openFullSchedule(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EpgTimelineSheet(enrichedChannel: widget.enrichedChannel),
    );
  }
}
