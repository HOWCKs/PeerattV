import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/channel_provider.dart';
import 'providers/epg_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/recent_channels_provider.dart';
import 'providers/rede_canais_provider.dart';
import 'screens/app_home_screen.dart';
import 'services/navigation_feedback.dart';
import 'services/rede_canais_snapshot.dart';
import 'theme/app_theme.dart';
import 'widgets/tv_navigation_scope.dart';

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
        ChangeNotifierProvider(create: (_) => ChannelProvider()),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(create: (_) => RecentChannelsProvider()),
        ChangeNotifierProvider(create: (_) => EpgProvider()),
        ChangeNotifierProvider(create: (_) => RedeCanaisProvider(
              snapshotLoader: loadRedeCanaisSnapshot,
            )),
      ],
      child: MaterialApp(
        title: 'BurnTV',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        navigatorObservers: [NavigationFeedbackObserver()],
        home: const TvNavigationScope(child: AppHomeScreen()),
      ),
    );
  }
}
