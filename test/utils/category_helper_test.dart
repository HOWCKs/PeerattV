import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/utils/category_helper.dart';

void main() {
  group('CategoryHelper', () {
    test('getInfo returns mapped values for known categories', () {
      final news = CategoryHelper.getInfo('news');
      expect(news.label, 'Notícias');
      expect(news.icon, Icons.newspaper);
      expect(news.color, Colors.blueAccent);

      final sports = CategoryHelper.getInfo('sports');
      expect(sports.label, 'Esportes');
      expect(sports.icon, Icons.sports_soccer);

      final movies = CategoryHelper.getInfo('movies');
      expect(movies.label, 'Filmes');
      expect(movies.icon, Icons.movie_filter);
    });

    test('getInfo handles case insensitivity and fallback for unknown category', () {
      final uppercase = CategoryHelper.getInfo('NEWS');
      expect(uppercase.label, 'Notícias');

      final unknown = CategoryHelper.getInfo('custom_cat');
      expect(unknown.label, 'Custom_cat');
      expect(unknown.icon, Icons.category_outlined);
    });

    test('getLabel and getColor helpers', () {
      expect(CategoryHelper.getLabel('kids'), 'Infantil');
      expect(CategoryHelper.getColor('kids'), Colors.pinkAccent);
    });
  });
}
