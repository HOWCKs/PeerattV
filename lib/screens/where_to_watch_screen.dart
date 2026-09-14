import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/settings_provider.dart';
import '../services/watchmode_service.dart';
import '../ui/engraved_icon.dart';
import '../ui/neu.dart';
import '../utils/haptics.dart';
import '../widgets/app_snackbars.dart';

/// Seção "Onde Assistir" — integração Watchmode.
///
/// Busca um filme/série e mostra em quais serviços está disponível
/// (Netflix, Prime, Disney+…) com link direto para abrir.
class WhereToWatchScreen extends StatefulWidget {
  const WhereToWatchScreen({super.key});

  @override
  State<WhereToWatchScreen> createState() => _WhereToWatchScreenState();
}

class _WhereToWatchScreenState extends State<WhereToWatchScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatchmodeService _service = WatchmodeService();

  List<WatchmodeTitle>? _results;
  List<WatchmodeSource>? _sources;
  WatchmodeDetails? _details;
  WatchmodeTitle? _selected;
  bool _loading = false;
  bool _loadingSources = false;
  String? _error;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _service.dispose();
    super.dispose();
  }

  Future<void> _doSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;
    Haptics.light();
    setState(() {
      _loading = true;
      _error = null;
      _results = null;
      _selected = null;
      _sources = null;
      _details = null;
    });
    try {
      final results = await _service.search(q);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
        if (results.isEmpty) {
          _error = 'Nenhum título encontrado para "$q".';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Falha na busca: $e';
      });
    }
  }

  Future<void> _openTitle(WatchmodeTitle t) async {
    Haptics.medium();
    setState(() {
      _selected = t;
      _loadingSources = true;
      _sources = null;
      _details = null;
    });
    try {
      final sources = await _service.sources(t.wmId);
      WatchmodeDetails? details;
      try {
        details = await _service.details(t.wmId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _sources = WatchmodeService.dedupeByService(sources);
        _details = details;
        _loadingSources = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSources = false;
        AppSnack.error(context, 'Falha ao buscar onde assistir: $e');
      });
    }
  }

  Future<void> _openUrl(String url) async {
    Haptics.light();
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) AppSnack.error(context, 'Não foi possível abrir o link.');
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'sub':
        return NeuTheme.accent;
      case 'free':
        return NeuTheme.accent2;
      case 'rent':
        return Colors.amberAccent;
      case 'buy':
        return Colors.lightGreenAccent;
      default:
        return Colors.white54;
    }
  }

  @override
  Widget build(BuildContext context) {
    final oled = context.watch<SettingsProvider>().oledEnabled;

    return Scaffold(
      backgroundColor: NeuTheme.bg(oled),
      appBar: AppBar(
        backgroundColor: NeuTheme.bg(oled),
        title: Row(
          children: [
            EngravedIcon(
              icon: Icons.play_circle_outline_rounded,
              oled: oled,
              color: NeuTheme.accent2,
              size: 24,
            ),
            const SizedBox(width: 8),
            const Text('Onde Assistir',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // ===== Busca neu =====
            Row(
              children: [
                Expanded(
                  child: NeuField(
                    oled: oled,
                    borderRadius: BorderRadius.circular(16),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    child: TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _doSearch(),
                      style: const TextStyle(color: NeuTheme.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'Filme ou série… ex.: Interstellar',
                        hintStyle: TextStyle(color: NeuTheme.textFaint),
                        prefixIcon: Icon(Icons.search_rounded,
                            color: NeuTheme.accent),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                NeuPressable(
                  oled: oled,
                  accentBorder: NeuTheme.accent2,
                  padding: const EdgeInsets.all(12),
                  onTap: _doSearch,
                  child: const Icon(Icons.arrow_forward_rounded,
                      color: NeuTheme.accent2),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text(
                WatchmodeConfig.attribution,
                style: TextStyle(fontSize: 9.5, color: NeuTheme.textFaint),
              ),
            ),
            const SizedBox(height: 14),

            if (_loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              NeuBox(
                oled: oled,
                child: Row(
                  children: [
                    const EngravedIcon(
                        icon: Icons.search_off_rounded,
                        oled: false,
                        color: NeuTheme.danger),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_error!,
                          style: const TextStyle(
                              fontSize: 12.5,
                              color: NeuTheme.textSecondary)),
                    ),
                  ],
                ),
              )
            else if (_results != null) ...[
              // ===== Resultados =====
              const Text('RESULTADOS',
                  style: TextStyle(
                      fontSize: 10.5,
                      letterSpacing: 1,
                      color: NeuTheme.textFaint)),
              const SizedBox(height: 8),
              for (final t in _results!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: NeuPressable(
                    oled: oled,
                    accentBorder: _selected?.wmId == t.wmId
                        ? NeuTheme.accent2
                        : null,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    onTap: () => _openTitle(t),
                    child: Row(
                      children: [
                        EngravedIcon(
                          icon: t.isSeries
                              ? Icons.tv_outlined
                              : Icons.movie_outlined,
                          oled: oled,
                          color: t.isSeries
                              ? Colors.lightBlueAccent
                              : NeuTheme.accent,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: NeuTheme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5),
                              ),
                              Text(
                                '${t.isSeries ? "Série" : "Filme"}'
                                '${t.year != null ? " • ${t.year}" : ""}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: NeuTheme.textFaint),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            size: 18, color: NeuTheme.textFaint),
                      ],
                    ),
                  ),
                ),
            ],

            // ===== Onde assistir (fontes) =====
            if (_loadingSources)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_selected != null && _sources != null) ...[
              const SizedBox(height: 10),
              Text(
                'ONDE ASSISTIR "${_selected!.name.toUpperCase()}"',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 1,
                    color: NeuTheme.textFaint),
              ),
              const SizedBox(height: 10),

              // Metadados
              if (_details != null)
                NeuBox(
                  oled: oled,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (_details!.userRating != null)
                            _statChip(
                                '⭐ ${_details!.userRating!.toStringAsFixed(1)}'),
                          if (_details!.year != null)
                            _statChip('${_details!.year}'),
                          if (_details!.runtimeMinutes != null)
                            _statChip('${_details!.runtimeMinutes} min'),
                        ],
                      ),
                      if (_details!.plot != null &&
                          _details!.plot!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          _details!.plot!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12,
                              color: NeuTheme.textSecondary,
                              height: 1.4),
                        ),
                      ],
                    ],
                  ),
                ),

              if (_sources!.isEmpty)
                NeuBox(
                  oled: oled,
                  child: Row(
                    children: [
                      const EngravedIcon(
                          icon: Icons.not_listed_location_rounded,
                          oled: false,
                          color: NeuTheme.textFaint),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Nenhum serviço de streaming conhecido tem este '
                          'título no catálogo da região.',
                          style: TextStyle(
                              fontSize: 12.5,
                              color: NeuTheme.textSecondary),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final s in _sources!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: NeuPressable(
                      oled: oled,
                      accentBorder:
                          _typeColor(s.type).withOpacity(0.45),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      onTap: () => _openUrl(s.webUrl),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: NeuTheme.pressedGradient(oled),
                              border: Border.all(
                                  color:
                                      _typeColor(s.type).withOpacity(0.5)),
                            ),
                            child: Center(
                              child: Text(
                                s.name.isNotEmpty
                                    ? s.name[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                    color: _typeColor(s.type),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: NeuTheme.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: _typeColor(s.type)
                                        .withOpacity(0.12),
                                    borderRadius:
                                        BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    s.typeLabel,
                                    style: TextStyle(
                                        fontSize: 9.5,
                                        color: _typeColor(s.type),
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.open_in_new_rounded,
                              size: 16, color: NeuTheme.textFaint),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statChip(String text) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: NeuTheme.accent.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: const TextStyle(
                fontSize: 11, color: NeuTheme.textSecondary)),
      ),
    );
  }
}
