import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../models/epg_program.dart';
import '../providers/epg_provider.dart';
import '../utils/category_helper.dart';
import 'loading_view.dart';

class EpgTimelineSheet extends StatefulWidget {
  final EnrichedChannel enrichedChannel;

  const EpgTimelineSheet({
    super.key,
    required this.enrichedChannel,
  });

  @override
  State<EpgTimelineSheet> createState() => _EpgTimelineSheetState();
}

class _EpgTimelineSheetState extends State<EpgTimelineSheet> {
  int _selectedDayIndex = 0; // 0 = Hoje, 1 = Amanhã

  @override
  Widget build(BuildContext context) {
    final channel = widget.enrichedChannel.channel;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF1E1E1E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Drag handle
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(Icons.schedule, color: Colors.deepPurpleAccent, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Guia de Programação (EPG)',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            channel.name,
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Day Selector Tabs
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildDayTab(0, 'Hoje'),
                    const SizedBox(width: 8),
                    _buildDayTab(1, 'Amanhã'),
                  ],
                ),
              ),

              const SizedBox(height: 8),
              const Divider(color: Colors.white12, height: 1),

              // Program timeline list
              Expanded(
                child: Consumer<EpgProvider>(
                  builder: (context, epgProvider, _) {
                    final allPrograms = epgProvider.getSchedule(channel.id);
                    final isLoading = epgProvider.isChannelLoading(channel.id);

                    if (allPrograms.isEmpty && isLoading) {
                      return const LoadingView(
                        message: 'Carregando grade de programação...',
                        variant: LoadingViewVariant.inline,
                      );
                    }

                    if (allPrograms.isEmpty) {
                      return const Center(
                        child: Text(
                          'Nenhuma programação disponível para este canal.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      );
                    }

                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final targetDate = today.add(Duration(days: _selectedDayIndex));

                    final dayPrograms = allPrograms.where((p) {
                      final pDay = DateTime(p.start.year, p.start.month, p.start.day);
                      return pDay.isAtSameMomentAs(targetDate);
                    }).toList();

                    if (dayPrograms.isEmpty) {
                      return const Center(
                        child: Text(
                          'Nenhuma programação encontrada para esta data.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      itemCount: dayPrograms.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final prog = dayPrograms[index];
                        return _buildProgramItem(prog);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDayTab(int index, String label) {
    final isSelected = _selectedDayIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedDayIndex = index),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.deepPurple : Colors.white10,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white70,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgramItem(EpgProgram prog) {
    final isLive = prog.isLive;
    final isPast = prog.isPast;
    final catColor = CategoryHelper.getColor(prog.category ?? 'general');

    return Container(
      decoration: BoxDecoration(
        color: isLive
            ? Colors.deepPurple.withOpacity(0.2)
            : (isPast ? Colors.white.withOpacity(0.02) : const Color(0xFF252525)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isLive
              ? Colors.deepPurpleAccent
              : (isPast ? Colors.transparent : Colors.white12),
          width: isLive ? 1.5 : 1,
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Time badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isLive ? Colors.deepPurple : Colors.white10,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  prog.timeRangeFormatted,
                  style: TextStyle(
                    color: isLive ? Colors.white : (isPast ? Colors.white38 : Colors.white70),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              if (isLive) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'AO VIVO',
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
              ],

              if (prog.category != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: catColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    prog.category!,
                    style: TextStyle(color: catColor, fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ),
              ],

              const Spacer(),

              if (isLive)
                Text(
                  prog.remainingFormatted,
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            prog.title,
            style: TextStyle(
              color: isPast ? Colors.white54 : Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),

          if (prog.description != null && prog.description!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              prog.description!,
              style: TextStyle(
                color: isPast ? Colors.white30 : Colors.white60,
                fontSize: 12,
              ),
            ),
          ],

          if (isLive) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: prog.progress,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.deepPurpleAccent),
                minHeight: 4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
