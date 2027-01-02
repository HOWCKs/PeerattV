import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/navigation_feedback.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import 'grade_canais_screen.dart';
import 'home_screen.dart';
import 'kodi_host_screen.dart';

class AppHomeScreen extends StatelessWidget {
  const AppHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF11142A), AppColors.background],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Row(
                children: [
                  if (wide)
                    SizedBox(
                      width: 220,
                      child: _HomeSidebar(
                        onGradeCanais: () => _openGradeCanais(context),
                        onAssistir: () => _openAssistir(context),
                        onKodi: () => _openKodi(context),
                      ),
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(wide ? 36 : 20),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 360),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 18 * (1 - value)),
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [AppColors.primary, AppColors.accent],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.live_tv_rounded, color: Colors.white),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'BurnTV',
                                  style: TextStyle(
                                    color: AppColors.text,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 36),
                            const Text(
                              'Sua TV, do seu jeito.',
                              style: TextStyle(
                                color: AppColors.text,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Escolha uma experiência para começar.',
                              style: TextStyle(color: AppColors.muted, fontSize: 15),
                            ),
                            const SizedBox(height: 28),
                            _HomeChoiceCard(
                              autofocus: true,
                              title: 'GradeCanais',
                              subtitle: 'Catálogo em grade, filtros e favoritos.',
                              icon: Icons.grid_view_rounded,
                              color: AppColors.primary,
                              onTap: () => _openGradeCanais(context),
                            ),
                            const SizedBox(height: 16),
                            _HomeChoiceCard(
                              title: 'Assistir',
                              subtitle: 'Canais IPTV, EPG e reprodução existente.',
                              icon: Icons.play_circle_outline_rounded,
                              color: AppColors.accent,
                              onTap: () => _openAssistir(context),
                            ),
                            const SizedBox(height: 16),
                            _HomeChoiceCard(
                              title: 'Kodi Isolado',
                              subtitle: 'Controle do runtime Kodi e add-ons instalados.',
                              icon: Icons.tv_rounded,
                              color: Color(0xFF818CF8),
                              onTap: () => _openKodi(context),
                            ),
                            const SizedBox(height: 28),
                            const Text(
                              'Use somente conteúdo autorizado. A reprodução nativa depende dos streams públicos publicados pela fonte.',
                              style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _openGradeCanais(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(builder: (_) => const GradeCanaisScreen()),
    );
  }

  void _openAssistir(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(builder: (_) => const HomeScreen()),
    );
  }

  void _openKodi(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(builder: (_) => const KodiHostScreen()),
    );
  }
}

class _HomeSidebar extends StatelessWidget {
  final VoidCallback onGradeCanais;
  final VoidCallback onAssistir;
  final VoidCallback onKodi;

  const _HomeSidebar({
    required this.onGradeCanais,
    required this.onAssistir,
    required this.onKodi,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface.withOpacity(0.92),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 26, 20, 30),
            child: Row(
              children: [
                Icon(Icons.live_tv_rounded, color: AppColors.primaryLight),
                SizedBox(width: 10),
                Text(
                  'BurnTV',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          _SidebarItem(
            icon: Icons.home_outlined,
            label: 'Início',
            selected: true,
            onTap: () {
              NavigationFeedback.click();
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
          _SidebarItem(
            icon: Icons.grid_view_rounded,
            label: 'GradeCanais',
            onTap: onGradeCanais,
          ),
          _SidebarItem(
            icon: Icons.play_circle_outline_rounded,
            label: 'Assistir',
            onTap: onAssistir,
          ),
          _SidebarItem(
            icon: Icons.tv_rounded,
            label: 'Kodi Isolado',
            onTap: onKodi,
          ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Conteúdo público\ne autorizado.',
              style: TextStyle(color: AppColors.muted, fontSize: 11, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    this.selected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          selected: selected,
          onTap: onTap,
          leading: Icon(
            icon,
            color: selected ? AppColors.primaryLight : AppColors.muted,
          ),
          title: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.text : AppColors.muted,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeChoiceCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool autofocus;

  const _HomeChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.autofocus = false,
  });

  @override
  State<_HomeChoiceCard> createState() => _HomeChoiceCardState();
}

class _HomeChoiceCardState extends State<_HomeChoiceCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      descendantsAreFocusable: false,
      onKeyEvent: (node, event) {
        if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                event.logicalKey == LogicalKeyboardKey.space)) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovering ? -3 : 0, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              widget.color.withOpacity(_hovering ? 0.24 : 0.14),
              AppColors.surfaceElevated,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _hovering ? widget.color.withOpacity(0.7) : Colors.white12,
          ),
          boxShadow: _hovering
              ? [
                  BoxShadow(
                    color: widget.color.withOpacity(0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ]
              : const [],
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: widget.color.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Icon(widget.icon, color: widget.color, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: widget.color),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
