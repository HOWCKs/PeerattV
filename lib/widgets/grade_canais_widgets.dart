import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/rede_canais_channel.dart';
import '../services/navigation_feedback.dart';
import '../theme/app_theme.dart';
import '../utils/category_helper.dart';

IconData gradeCanaisCategoryIcon(String? category) {
  final value = (category ?? '').trim().toLowerCase();
  if (value.contains('esport') || value.contains('sport')) {
    return Icons.sports_soccer_outlined;
  }
  if (value.contains('notícia') || value.contains('noticia') || value == 'news') {
    return Icons.newspaper_outlined;
  }
  if (value.contains('filme') || value.contains('movie')) {
    return Icons.movie_outlined;
  }
  if (value.contains('série') || value.contains('serie') || value == 'series') {
    return Icons.tv_outlined;
  }
  if (value.contains('música') || value.contains('musica') || value == 'music') {
    return Icons.music_note_outlined;
  }
  if (value.contains('infantil') || value == 'kids') {
    return Icons.child_care_outlined;
  }
  if (value.isEmpty ||
      value == 'não informado' ||
      value == 'nao informado' ||
      value == 'tipo não informado' ||
      value == 'tipo nao informado') {
    return Icons.help_outline;
  }
  return CategoryHelper.getIcon(value);
}

String gradeCanaisCategoryLabel(String? category) {
  final value = category?.trim();
  if (value == null ||
      value.isEmpty ||
      value.toLowerCase() == 'não informado' ||
      value.toLowerCase() == 'nao informado' ||
      value.toLowerCase() == 'tipo não informado' ||
      value.toLowerCase() == 'tipo nao informado') {
    return 'Tipo não informado';
  }
  return CategoryHelper.getLabel(value);
}

class GradeCanaisLogo extends StatelessWidget {
  final RedeCanaisChannel channel;
  final double size;

  const GradeCanaisLogo({
    super.key,
    required this.channel,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white12),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(size * 0.12),
      child: channel.logoUrl == null
          ? Icon(Icons.tv_outlined, color: AppColors.muted, size: size * 0.48)
          : CachedNetworkImage(
              imageUrl: channel.logoUrl!,
              fit: BoxFit.contain,
              placeholder: (context, url) => Center(
                child: SizedBox(
                  width: size * 0.3,
                  height: size * 0.3,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              errorWidget: (context, url, error) => Icon(
                Icons.tv_outlined,
                color: AppColors.muted,
                size: size * 0.48,
              ),
            ),
    );
  }
}

class GradeCanaisChannelCard extends StatefulWidget {
  final RedeCanaisChannel channel;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback? onFavoriteToggle;

  const GradeCanaisChannelCard({
    super.key,
    required this.channel,
    required this.isFavorite,
    required this.onTap,
    this.onFavoriteToggle,
  });

  @override
  State<GradeCanaisChannelCard> createState() => _GradeCanaisChannelCardState();
}

class _GradeCanaisChannelCardState extends State<GradeCanaisChannelCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final channel = widget.channel;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovering ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: _hovering ? AppColors.surfaceElevated : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _hovering ? AppColors.primary.withOpacity(0.65) : Colors.white12,
          ),
          boxShadow: _hovering
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.16),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ]
              : const [],
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GradeCanaisLogo(channel: channel, size: 52),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (channel.number != null)
                            Text(
                              'CANAL ${channel.number}',
                              style: const TextStyle(
                                color: AppColors.accent,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          const SizedBox(height: 3),
                          Text(
                            channel.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onFavoriteToggle != null)
                      IconButton(
                        tooltip: widget.isFavorite
                            ? 'Remover dos favoritos'
                            : 'Favoritar canal',
                        icon: Icon(
                          widget.isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: widget.isFavorite
                              ? Colors.pinkAccent
                              : AppColors.muted,
                          size: 20,
                        ),
                        onPressed: () {
                          NavigationFeedback.click();
                          widget.onFavoriteToggle!();
                        },
                      ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    Icon(
                      gradeCanaisCategoryIcon(channel.category),
                      size: 14,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        gradeCanaisCategoryLabel(channel.category),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: AppColors.primaryLight,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GradeCanaisChannelSidebar extends StatelessWidget {
  final List<RedeCanaisChannel> channels;
  final String currentChannelId;
  final ValueChanged<RedeCanaisChannel> onSelected;

  const GradeCanaisChannelSidebar({
    super.key,
    required this.channels,
    required this.currentChannelId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Row(
              children: [
                const Icon(Icons.format_list_bulleted_rounded, color: AppColors.accent),
                const SizedBox(width: 8),
                const Text(
                  'Canais',
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                Text(
                  '${channels.length}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.white12),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(8),
              itemCount: channels.length,
              separatorBuilder: (_, __) => const SizedBox(height: 4),
              itemBuilder: (context, index) {
                final channel = channels[index];
                final selected = channel.id == currentChannelId;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primary.withOpacity(0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? AppColors.primary.withOpacity(0.5) : Colors.transparent,
                    ),
                  ),
                  child: ListTile(
                    selected: selected,
                    onTap: () {
                      NavigationFeedback.click();
                      onSelected(channel);
                    },
                    leading: GradeCanaisLogo(channel: channel, size: 40),
                    title: Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? AppColors.text : AppColors.muted,
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      channel.number != null
                          ? 'Canal ${channel.number}'
                          : gradeCanaisCategoryLabel(channel.category),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted, fontSize: 10),
                    ),
                    trailing: Icon(
                      selected ? Icons.play_circle_rounded : Icons.chevron_right_rounded,
                      color: selected ? AppColors.accent : AppColors.muted,
                      size: 20,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
