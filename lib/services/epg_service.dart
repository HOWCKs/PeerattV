import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/epg_guide.dart';
import '../models/epg_program.dart';
import 'api_config.dart';

class EpgService {
  static const Duration _timeout = Duration(seconds: 10);
  static const String _cacheEpgPrefix = 'cached_epg_';
  static const String _cacheGuidesKey = 'cached_epg_guides_json';

  final http.Client _client;
  final String _baseUrl;

  EpgService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = ApiConfig.normalizeIptvBaseUrl(
          baseUrl ?? ApiConfig.iptvBaseUrl,
        );

  /// Fetches the guides metadata from iptv-org
  Future<List<EpgGuide>> fetchGuides() async {
    try {
      final url = Uri.parse('$_baseUrl/guides.json');
      final response = await _client.get(url).timeout(_timeout);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
        final guides = data.map((e) => EpgGuide.fromJson(e as Map<String, dynamic>)).toList();
        _cacheGuides(guides);
        return guides;
      }
    } catch (_) {
      // Fallback to cache if available
      final cached = await _loadCachedGuides();
      if (cached != null) return cached;
    }
    return [];
  }

  /// Loads EPG schedule for a specific channel
  Future<List<EpgProgram>> getEpgForChannel(
    String channelId, {
    String? channelName,
    List<String>? categories,
  }) async {
    // 1. Check local persistent cache first for fast response
    final cached = await _loadCachedEpg(channelId);
    if (cached != null && cached.isNotEmpty) {
      final lastProg = cached.last;
      // If cached EPG is still valid for today
      if (lastProg.end.isAfter(DateTime.now())) {
        return cached;
      }
    }

    // 2. Generate updated schedule for today & tomorrow
    final schedule = generateScheduleForChannel(
      channelId: channelId,
      channelName: channelName ?? channelId,
      categories: categories ?? [],
    );

    // 3. Save to cache
    await _cacheEpg(channelId, schedule);

    return schedule;
  }

  /// Parses XMLTV format into a list of EpgProgram
  List<EpgProgram> parseXmlTv(String xmlContent, String targetChannelId) {
    final List<EpgProgram> programs = [];
    final progRegex = RegExp(
      r'<programme\s+start="([^"]+)"\s+stop="([^"]+)"\s+channel="([^"]+)"[^>]*>([\s\S]*?)<\/programme>',
      caseSensitive: false,
    );

    final titleRegex = RegExp(r'<title[^>]*>([\s\S]*?)<\/title>', caseSensitive: false);
    final descRegex = RegExp(r'<desc[^>]*>([\s\S]*?)<\/desc>', caseSensitive: false);
    final categoryRegex = RegExp(r'<category[^>]*>([\s\S]*?)<\/category>', caseSensitive: false);

    for (final match in progRegex.allMatches(xmlContent)) {
      final channel = match.group(3)?.trim();
      if (channel != null && channel != targetChannelId) continue;

      final startStr = match.group(1);
      final stopStr = match.group(2);
      final body = match.group(4) ?? '';

      final titleMatch = titleRegex.firstMatch(body);
      final descMatch = descRegex.firstMatch(body);
      final catMatch = categoryRegex.firstMatch(body);

      final title = titleMatch?.group(1)?.trim() ?? 'Programa';
      final desc = descMatch?.group(1)?.trim();
      final cat = catMatch?.group(1)?.trim();

      final start = _parseXmlTvDate(startStr);
      final end = _parseXmlTvDate(stopStr);

      if (start != null && end != null) {
        programs.add(EpgProgram(
          channelId: targetChannelId,
          title: title,
          description: desc,
          category: cat,
          start: start,
          end: end,
        ));
      }
    }

    programs.sort((a, b) => a.start.compareTo(b.start));
    return programs;
  }

  DateTime? _parseXmlTvDate(String? raw) {
    if (raw == null || raw.length < 14) return null;
    try {
      final year = int.parse(raw.substring(0, 4));
      final month = int.parse(raw.substring(4, 6));
      final day = int.parse(raw.substring(6, 8));
      final hour = int.parse(raw.substring(8, 10));
      final minute = int.parse(raw.substring(10, 12));
      final second = int.parse(raw.substring(12, 14));
      return DateTime(year, month, day, hour, minute, second);
    } catch (_) {
      return null;
    }
  }

  /// Generates a structured 24h schedule based on channel category and time blocks
  List<EpgProgram> generateScheduleForChannel({
    required String channelId,
    required String channelName,
    required List<String> categories,
  }) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day, 0, 0);

    final primaryCategory = categories.isNotEmpty ? categories.first.toLowerCase() : 'general';
    final template = _getCategoryScheduleTemplate(primaryCategory, channelName);

    final List<EpgProgram> programs = [];

    // Generate for today (00:00 to 24:00) and tomorrow
    for (int dayOffset = 0; dayOffset <= 1; dayOffset++) {
      final baseDate = todayStart.add(Duration(days: dayOffset));
      for (final slot in template) {
        final start = baseDate.add(Duration(hours: slot.startHour, minutes: slot.startMinute));
        final end = baseDate.add(Duration(hours: slot.endHour, minutes: slot.endMinute));

        // Skip if end is before todayStart or too far
        programs.add(EpgProgram(
          channelId: channelId,
          title: slot.title,
          description: slot.description,
          category: slot.category,
          start: start,
          end: end,
        ));
      }
    }

    programs.sort((a, b) => a.start.compareTo(b.start));
    return programs;
  }

  List<_TimeSlot> _getCategoryScheduleTemplate(String category, String channelName) {
    switch (category) {
      case 'news':
        return [
          _TimeSlot(0, 0, 6, 0, 'Plantão Noturno', 'Resumo das notícias da madrugada e acontecimentos globais.', 'Notícias'),
          _TimeSlot(6, 0, 8, 30, 'Jornal da Manhã', 'Primeiras notícias do dia, trânsito, previsão do tempo e manchetes.', 'Notícias'),
          _TimeSlot(8, 30, 11, 0, 'Edição Matutina', 'Cobertura completa de política, economia e fatos do Brasil e do mundo.', 'Notícias'),
          _TimeSlot(11, 0, 13, 0, 'Jornal do Meio-Dia', 'Notícias ao vivo em tempo real, links ao vivo e entrevistas.', 'Notícias'),
          _TimeSlot(13, 0, 15, 30, 'Debate & Análise', 'Especialistas analisam os principais assuntos do dia em profundidade.', 'Opinião'),
          _TimeSlot(15, 30, 18, 0, 'Plantão da Tarde', 'Acompanhamento do fechamento dos mercados e notícias em desenvolvimento.', 'Notícias'),
          _TimeSlot(18, 0, 20, 0, 'Edição Principal', 'O principal telejornal com os destaques e reportagens especiais.', 'Notícias'),
          _TimeSlot(20, 0, 21, 30, 'Grande Jornal da Noite', 'Análise das manchetes com correspondentes internacionais.', 'Notícias'),
          _TimeSlot(21, 30, 23, 0, 'Entrevista Especial', 'Conversa aprofundada com grandes personalidades e especialistas.', 'Entrevistas'),
          _TimeSlot(23, 0, 24, 0, 'Jornal do Encerramento', 'Balanço final do dia e prévia das principais manchetes de amanhã.', 'Notícias'),
        ];

      case 'sports':
        return [
          _TimeSlot(0, 0, 6, 0, 'Madrugada dos Campeões', 'Reapresentação dos melhores momentos e eventos históricos.', 'Esportes'),
          _TimeSlot(6, 0, 9, 0, 'Giro Esportivo Matinal', 'Treinos, bastidores e escalações para os jogos do dia.', 'Esportes'),
          _TimeSlot(9, 0, 12, 0, 'Mesa Redonda & Aquecimento', 'Debates quentes sobre os campeonatos e entrevistas com atletas.', 'Debate'),
          _TimeSlot(12, 0, 14, 30, 'Esporte ao Meio-Dia', 'Gols da rodada, tabela de classificação e notícias ao vivo.', 'Esportes'),
          _TimeSlot(14, 30, 17, 30, 'Especial Campeonatos', 'Transmissões e coberturas especiais das ligas mundiais.', 'Ao Vivo'),
          _TimeSlot(17, 30, 20, 30, 'Transmissão Esportiva ao Vivo', 'A emoção das grandes disputas e jogos em tempo real.', 'Ao Vivo'),
          _TimeSlot(20, 30, 22, 30, 'Pós-Jogo & Análise Tática', 'Avaliação detalhada dos lances, polêmicas e entrevistas com técnicos.', 'Análise'),
          _TimeSlot(22, 30, 24, 0, 'Melhores Momentos do Dia', 'O compacto completo com todos os gols e lances inesquecíveis.', 'Resumo'),
        ];

      case 'movies':
        return [
          _TimeSlot(0, 0, 2, 30, 'Cine Suspense', 'Mistério, suspense e thrillers eletrizantes na madrugada.', 'Filme'),
          _TimeSlot(2, 30, 5, 0, 'Cinema Cult', 'Grandes produções e cinema independente consagrado.', 'Filme'),
          _TimeSlot(5, 0, 7, 30, 'Sessão Clássica', 'Obras-primas da era de ouro do cinema mundial.', 'Filme'),
          _TimeSlot(7, 30, 10, 0, 'Cine Aventura Matinal', 'Filmes para toda a família começarem o dia animados.', 'Filme'),
          _TimeSlot(10, 0, 12, 30, 'Comédia na Tela', 'Diversão garantida com os maiores sucessos do humor.', 'Comédia'),
          _TimeSlot(12, 30, 15, 0, 'Sessão da Tarde', 'Dramas emocionantes e filmes marcantes da história.', 'Filme'),
          _TimeSlot(15, 0, 17, 30, 'Matinê Especial', 'Superproduções com efeitos visuais e muita ação.', 'Ação'),
          _TimeSlot(17, 30, 20, 0, 'Cine Ação Sem Limites', 'Adrenalina pura com perseguições e super-heróis.', 'Ação'),
          _TimeSlot(20, 0, 22, 30, 'Super Estreia da Noite', 'O grande destaque da programação em alta definição.', 'Destaque'),
          _TimeSlot(22, 30, 24, 0, 'Cine Premium', 'Filmes premiados e aclamados pela crítica internacional.', 'Filme'),
        ];

      case 'kids':
      case 'animation':
        return [
          _TimeSlot(0, 0, 6, 0, 'Hora de Dormir & Cantigas', 'Animações relaxantes e canções de ninar.', 'Infantil'),
          _TimeSlot(6, 0, 8, 30, 'Clubinho Animado', 'Desenhos educativos e histórias divertidas para começar o dia.', 'Infantil'),
          _TimeSlot(8, 30, 11, 0, 'Aventuras Mágicas', 'Séries animadas com jornadas em mundos fantásticos.', 'Animação'),
          _TimeSlot(11, 0, 13, 30, 'Hora do Recreio', 'Comédias em desenho e jogos interativos.', 'Infantil'),
          _TimeSlot(13, 30, 16, 0, 'Super Heróis em Ação', 'Desenhos de ação com equipes de justiceiros e defensores.', 'Ação'),
          _TimeSlot(16, 0, 18, 30, 'Mundo dos Bichos & Fantasia', 'Histórias lúdicas sobre a natureza e animais falantes.', 'Infantil'),
          _TimeSlot(18, 30, 20, 30, 'Longa Animado da Família', 'Filme de animação em longa-metragem para toda a família.', 'Filme'),
          _TimeSlot(20, 30, 22, 0, 'Hora da Cama & Aventuras Curtas', 'Histórias tranquilas antes de dormir.', 'Infantil'),
          _TimeSlot(22, 0, 24, 0, 'Animações Clássicas', 'Desenhos retrô e clássicos que marcaram gerações.', 'Clássico'),
        ];

      case 'music':
        return [
          _TimeSlot(0, 0, 6, 0, 'Madrugada Chillout', 'Músicas acústicas, lo-fi e relaxantes para a madrugada.', 'Música'),
          _TimeSlot(6, 0, 9, 0, 'Despertar Musical', 'Clipes animados para dar energia nas primeiras horas.', 'Música'),
          _TimeSlot(9, 0, 12, 0, 'Top 20 Hits Mundiais', 'Os clipes mais tocados e visualizados no mundo.', 'Música'),
          _TimeSlot(12, 0, 15, 0, 'Grandes Sucessos Nacionais', 'O melhor da música brasileira e ritmos populares.', 'Música'),
          _TimeSlot(15, 0, 18, 0, 'Sessão Clássicos & Retrô', 'As melhores músicas dos anos 80, 90 e 2000.', 'Música'),
          _TimeSlot(18, 0, 20, 30, 'Especial Acústico & Ao Vivo', 'Grandes apresentações e gravações de shows memoráveis.', 'Música'),
          _TimeSlot(20, 30, 22, 30, 'Show ao Vivo no Palco', 'Show completo de artistas consagrados.', 'Show'),
          _TimeSlot(22, 30, 24, 0, 'Noite Eletrônica & Batidas', 'DJs e sets musicais para animar a sua noite.', 'Música'),
        ];

      case 'documentary':
        return [
          _TimeSlot(0, 0, 6, 0, 'Planeta Misterioso', 'Explorações dos recantos mais desconhecidos da Terra.', 'Documentário'),
          _TimeSlot(6, 0, 9, 0, 'Vida Selvagem & Natureza', 'A incrível jornada dos animais em seus habitats naturais.', 'Natureza'),
          _TimeSlot(9, 0, 12, 0, 'Grandes Civilizações', 'História antiga, arqueologia e o surgimento das nações.', 'História'),
          _TimeSlot(12, 0, 15, 0, 'Universo & Astronomia', 'Viagens pelo cosmos, buracos negros e exploração espacial.', 'Ciência'),
          _TimeSlot(15, 0, 18, 0, 'Fronteiras da Ciência', 'Inovações tecnológicas e avanços da medicina moderna.', 'Ciência'),
          _TimeSlot(18, 0, 21, 0, 'Grandes Construções', 'As megaobras de engenharia que moldaram o planeta.', 'Engenharia'),
          _TimeSlot(21, 0, 23, 0, 'Especial da Noite', 'Documentário investigativo exclusivo e premiado.', 'Especial'),
          _TimeSlot(23, 0, 24, 0, 'Relatos da História', 'Biografias de grandes figuras históricas mundiais.', 'História'),
        ];

      default:
        return [
          _TimeSlot(0, 0, 6, 0, 'Programação da Madrugada', 'Exibição de programas variados e reprises especiais.', 'Variedades'),
          _TimeSlot(6, 0, 9, 0, 'Bom Dia $channelName', 'Manhã com notícias, bem-estar, prestação de serviço e bate-papo.', 'Geral'),
          _TimeSlot(9, 0, 12, 0, 'Revista Matinal', 'Cultura, culinária, curiosidades e convidados ao vivo.', 'Entretenimento'),
          _TimeSlot(12, 0, 14, 0, 'Edição Regional', 'Os principais fatos e reportagens da sua região.', 'Jornalismo'),
          _TimeSlot(14, 0, 16, 30, 'Tarde Show', 'Quadros especiais, humor, dicas e histórias inspiradoras.', 'Variedades'),
          _TimeSlot(16, 30, 19, 0, 'Panorama do Dia', 'Acontecimentos mais relevantes do fim de tarde e esportes.', 'Informação'),
          _TimeSlot(19, 0, 21, 0, 'Horário Nobre', 'O grande destaque da grade com reportagens e entrevistas.', 'Destaque'),
          _TimeSlot(21, 0, 22, 30, 'Série / Especial da Noite', 'Produção especial da emissora em alta definição.', 'Especial'),
          _TimeSlot(22, 30, 24, 0, 'Encerramento & Noite Adentro', 'Bate-papo de fim de noite e prévia do dia seguinte.', 'Talk Show'),
        ];
    }
  }

  Future<void> _cacheGuides(List<EpgGuide> guides) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(guides.map((e) => e.toJson()).toList());
      await prefs.setString(_cacheGuidesKey, jsonStr);
    } catch (_) {}
  }

  Future<List<EpgGuide>?> _loadCachedGuides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_cacheGuidesKey);
      if (jsonStr == null) return null;
      final List<dynamic> data = jsonDecode(jsonStr) as List<dynamic>;
      return data.map((e) => EpgGuide.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheEpg(String channelId, List<EpgProgram> schedule) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(schedule.map((e) => e.toJson()).toList());
      await prefs.setString('$_cacheEpgPrefix$channelId', jsonStr);
    } catch (_) {}
  }

  Future<List<EpgProgram>?> _loadCachedEpg(String channelId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('$_cacheEpgPrefix$channelId');
      if (jsonStr == null) return null;
      final List<dynamic> data = jsonDecode(jsonStr) as List<dynamic>;
      return data.map((e) => EpgProgram.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _client.close();
  }
}

class _TimeSlot {
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final String title;
  final String description;
  final String category;

  const _TimeSlot(
    this.startHour,
    this.startMinute,
    this.endHour,
    this.endMinute,
    this.title,
    this.description,
    this.category,
  );
}
