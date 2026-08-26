import 'package:flutter/material.dart';

class CategoryInfo {
  final String key;
  final String label;
  final IconData icon;
  final Color color;

  const CategoryInfo({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class CategoryHelper {
  static const Map<String, CategoryInfo> _categories = {
    'news': CategoryInfo(
      key: 'news',
      label: 'Notícias',
      icon: Icons.newspaper,
      color: Colors.blueAccent,
    ),
    'sports': CategoryInfo(
      key: 'sports',
      label: 'Esportes',
      icon: Icons.sports_soccer,
      color: Colors.greenAccent,
    ),
    'movies': CategoryInfo(
      key: 'movies',
      label: 'Filmes',
      icon: Icons.movie_filter,
      color: Colors.amberAccent,
    ),
    'series': CategoryInfo(
      key: 'series',
      label: 'Séries',
      icon: Icons.tv,
      color: Colors.orangeAccent,
    ),
    'music': CategoryInfo(
      key: 'music',
      label: 'Música',
      icon: Icons.music_note,
      color: Colors.purpleAccent,
    ),
    'kids': CategoryInfo(
      key: 'kids',
      label: 'Infantil',
      icon: Icons.child_care,
      color: Colors.pinkAccent,
    ),
    'animation': CategoryInfo(
      key: 'animation',
      label: 'Animação',
      icon: Icons.animation,
      color: Colors.deepOrangeAccent,
    ),
    'documentary': CategoryInfo(
      key: 'documentary',
      label: 'Documentários',
      icon: Icons.explore,
      color: Colors.tealAccent,
    ),
    'entertainment': CategoryInfo(
      key: 'entertainment',
      label: 'Entretenimento',
      icon: Icons.theater_comedy,
      color: Colors.indigoAccent,
    ),
    'comedy': CategoryInfo(
      key: 'comedy',
      label: 'Comédia',
      icon: Icons.sentiment_very_satisfied,
      color: Colors.yellowAccent,
    ),
    'education': CategoryInfo(
      key: 'education',
      label: 'Educação',
      icon: Icons.school,
      color: Colors.lightBlueAccent,
    ),
    'culture': CategoryInfo(
      key: 'culture',
      label: 'Cultura',
      icon: Icons.museum,
      color: Colors.cyanAccent,
    ),
    'religious': CategoryInfo(
      key: 'religious',
      label: 'Religioso',
      icon: Icons.church,
      color: Colors.deepPurpleAccent,
    ),
    'lifestyle': CategoryInfo(
      key: 'lifestyle',
      label: 'Estilo de Vida',
      icon: Icons.spa,
      color: Colors.limeAccent,
    ),
    'cooking': CategoryInfo(
      key: 'cooking',
      label: 'Culinária',
      icon: Icons.restaurant,
      color: Colors.redAccent,
    ),
    'travel': CategoryInfo(
      key: 'travel',
      label: 'Viagens',
      icon: Icons.flight_takeoff,
      color: Colors.lightGreenAccent,
    ),
    'weather': CategoryInfo(
      key: 'weather',
      label: 'Clima',
      icon: Icons.cloud,
      color: Colors.blue,
    ),
    'shop': CategoryInfo(
      key: 'shop',
      label: 'Vendas',
      icon: Icons.shopping_bag,
      color: Colors.orange,
    ),
    'general': CategoryInfo(
      key: 'general',
      label: 'Variedades',
      icon: Icons.live_tv,
      color: Colors.white70,
    ),
  };

  static CategoryInfo getInfo(String categoryKey) {
    final key = categoryKey.trim().toLowerCase();
    return _categories[key] ??
        CategoryInfo(
          key: key,
          label: _capitalize(key),
          icon: Icons.category_outlined,
          color: Colors.white70,
        );
  }

  static String getLabel(String categoryKey) {
    return getInfo(categoryKey).label;
  }

  static IconData getIcon(String categoryKey) {
    return getInfo(categoryKey).icon;
  }

  static Color getColor(String categoryKey) {
    return getInfo(categoryKey).color;
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
