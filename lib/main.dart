import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'providers/addon_provider.dart';
import 'providers/channel_provider.dart';
import 'providers/epg_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/m3u_playlist_provider.dart';
import 'providers/recent_channels_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/license_provider.dart';
import 'screens/main_menu_screen.dart';
import 'widgets/license_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PeerattVApp());
}

class PeerattVApp extends StatelessWidget {
  const PeerattVApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => LicenseProvider()..load()),
        ..._providers(),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          // Garante load das preferências antes do 1º frame.
          if (!settings.loaded) {
            SchedulerBinding.instance.addPostFrameCallback((_) {
              context.read<SettingsProvider>().load();
            });
          }
          final bg = settings.oledEnabled ? const Color(0xFF000000) : const Color(0xFF121212);
          final bar = settings.oledEnabled ? const Color(0xFF000000) : const Color(0xFF1E1E1E);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(settings.fontScale),
            ),
            child: MaterialApp(
              title: 'PeerattV',
              debugShowCheckedModeBanner: false,
              theme: ThemeData.dark(useMaterial3: true).copyWith(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.deepPurple,
                  brightness: Brightness.dark,
                ),
                scaffoldBackgroundColor: bg,
                appBarTheme: AppBarTheme(backgroundColor: bar, elevation: 0),
                cardTheme: CardTheme(
                  color: settings.oledEnabled
                      ? const Color(0xFF0A0A0A)
                      : const Color(0xFF1E1E1E),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              home: const LicenseGate(child: MainMenuScreen()),
            ),
          );
        },
      ),
    );
  }

  /// Sem genérico fixo: usar `SingleChildWidget` preserva o tipo de cada
  /// provider (Consumer<ChannelProvider> precisa do tipo exato).
  List<SingleChildWidget> _providers() {
    return [
      ChangeNotifierProvider(create: (_) => ChannelProvider()),
      ChangeNotifierProvider(create: (_) => FavoritesProvider()),
      ChangeNotifierProvider(create: (_) => RecentChannelsProvider()),
      ChangeNotifierProvider(create: (_) => EpgProvider()),
      ChangeNotifierProvider(create: (_) => M3uPlaylistProvider()),
      ChangeNotifierProvider(create: (_) => AddonProvider()),
    ];
  }
}
