import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/providers/settings_provider.dart';
import 'package:peerattv/utils/nav_sounds.dart';
import 'package:peerattv/utils/haptics.dart';
import 'package:peerattv/widgets/empty_state.dart';
import 'package:peerattv/widgets/skeleton.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Haptics.enabled = true;
  });

  group('SettingsProvider (haptics)', () {
    test('default é habilitado e toggle persiste', () async {
      final settings = SettingsProvider();
      await settings.load();
      expect(settings.hapticsEnabled, isTrue);
      expect(Haptics.enabled, isTrue);

      await settings.setHapticsEnabled(false);
      expect(settings.hapticsEnabled, isFalse);
      expect(Haptics.enabled, isFalse);

      // nova instância lê o valor persistido
      final settings2 = SettingsProvider();
      await settings2.load();
      expect(settings2.hapticsEnabled, isFalse);
    });
  });

  group('Widgets de UX', () {
    testWidgets('EmptyStateWidget mostra ação e responde ao toque',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: EmptyStateWidget(
            icon: Icons.favorite_rounded,
            title: 'Nenhum favorito',
            message: 'Toque no coração dos canais.',
            actionLabel: 'Explorar',
            onAction: () => tapped = true,
          ),
        ),
      ));

      expect(find.text('Nenhum favorito'), findsOneWidget);
      expect(find.text('Toque no coração dos canais.'), findsOneWidget);

      await tester.tap(find.text('Explorar'));
      expect(tapped, isTrue);
    });

    testWidgets('Skeleton renderiza shimmer sem quebrar', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SkeletonMenuGrid()),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(ShimmerBox), findsWidgets);

      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SkeletonChannelList(count: 3)),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(SkeletonChannelCard), findsNWidgets(3));
    });
  });

  group('SettingsProvider — Pacote C', () {
    test('tema OLED, fonte e sons persistem', () async {
      final settings = SettingsProvider();
      await settings.load();
      expect(settings.oledEnabled, isFalse);
      expect(settings.fontScale, 1.0);
      expect(settings.navSounds, isFalse);

      await settings.setOledEnabled(true);
      expect(settings.themeMode, AppThemeMode.oled);
      expect(settings.oledEnabled, isTrue);

      await settings.setFontScale(1.3);
      await settings.setNavSounds(true);
      expect(NavSounds.enabled, isTrue);

      final s2 = SettingsProvider();
      await s2.load();
      expect(s2.oledEnabled, isTrue);
      expect(s2.fontScale, 1.3);
      expect(s2.navSounds, isTrue);
      expect(s2.themeMode, AppThemeMode.oled);
    });
  });
}
