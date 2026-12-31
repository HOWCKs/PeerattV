import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/rede_canais_channel.dart';
import '../providers/favorites_provider.dart';
import '../services/navigation_feedback.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import '../widgets/grade_canais_widgets.dart';
import 'grade_canais_player_screen.dart';

class GradeCanaisHubScreen extends StatelessWidget {
  final RedeCanaisChannel channel;
  final List<RedeCanaisChannel> channels;

  const GradeCanaisHubScreen({
    super.key,
    required this.channel,
    this.channels = const [],
  });

  List<RedeCanaisChannel> get _channelList =>
      channels.isEmpty ? [channel] : channels;

  RedeCanaisChannel? get _nextChannel {
    final index = _channelList.indexWhere((item) => item.id == channel.id);
    if (index < 0 || index + 1 >= _channelList.length) return null;
    return _channelList[index + 1];
  }

  RedeCanaisChannel? get _previousChannel {
    final index = _channelList.indexWhere((item) => item.id == channel.id);
    if (index <= 0) return null;
    return _channelList[index - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('GradeCanais')),
      body: Consumer<FavoritesProvider>(
        builder: (context, favorites, _) {
          final isFavorite = favorites.isFavorite(channel.id);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - value)),
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withOpacity(0.32),
                          AppColors.surfaceElevated,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        GradeCanaisLogo(channel: channel, size: 96),
                        const SizedBox(height: 18),
                        Text(
                          channel.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (channel.number != null)
                              _HubBadge(
                                icon: Icons.tag_rounded,
                                label: 'Canal ${channel.number}',
                              ),
                            _HubBadge(
                              icon: gradeCanaisCategoryIcon(channel.category),
                              label: gradeCanaisCategoryLabel(channel.category),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => _openPlayer(context),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Assistir agora'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      NavigationFeedback.click();
                      favorites.toggleFavorite(channel.id);
                    },
                    icon: Icon(
                      isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFavorite ? Colors.pinkAccent : AppColors.primaryLight,
                    ),
                    label: Text(isFavorite ? 'Favorito' : 'Favoritar canal'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.text,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _previousChannel == null
                              ? null
                              : () => _openChannel(context, _previousChannel!),
                          icon: const Icon(Icons.skip_previous_rounded),
                          label: const Text('Anterior'),
                          style: _hubButtonStyle(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _nextChannel == null
                              ? null
                              : () => _openChannel(context, _nextChannel!),
                          icon: const Icon(Icons.skip_next_rounded),
                          label: const Text('Próximo canal'),
                          style: _hubButtonStyle(),
                        ),
                      ),
                    ],
                  ),
                  if (_nextChannel == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Este é o último canal da lista atual.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                    ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () => _openOriginalPage(context),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Abrir página original da fonte'),
                    style: _hubButtonStyle(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'A reprodução nativa depende de um stream público encontrado na página do canal. Se não houver um stream compatível, use a página original.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  ButtonStyle _hubButtonStyle() => OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: Colors.white24),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );

  void _openPlayer(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => GradeCanaisPlayerScreen(
          channel: channel,
          channels: _channelList,
        ),
      ),
    );
  }

  void _openChannel(BuildContext context, RedeCanaisChannel next) {
    Navigator.of(context).pushReplacement(
      AppPageRoute<void>(
        builder: (_) => GradeCanaisHubScreen(
          channel: next,
          channels: _channelList,
        ),
      ),
    );
  }

  Future<void> _openOriginalPage(BuildContext context) async {
    NavigationFeedback.click();
    final uri = Uri.parse(channel.pageUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir a página original.')),
      );
    }
  }
}

class _HubBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HubBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryLight),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: AppColors.text, fontSize: 11)),
        ],
      ),
    );
  }
}
