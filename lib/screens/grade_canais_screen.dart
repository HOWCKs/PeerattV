import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/rede_canais_channel.dart';
import '../providers/favorites_provider.dart';
import '../providers/rede_canais_provider.dart';
import '../services/navigation_feedback.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import '../widgets/error_view.dart';
import '../widgets/grade_canais_widgets.dart';
import '../widgets/loading_view.dart';
import '../widgets/search_bar.dart';
import 'grade_canais_hub_screen.dart';

class GradeCanaisScreen extends StatefulWidget {
  const GradeCanaisScreen({super.key});

  @override
  State<GradeCanaisScreen> createState() => _GradeCanaisScreenState();
}

class _GradeCanaisScreenState extends State<GradeCanaisScreen> {
  bool _showFavoritesOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final provider = context.read<RedeCanaisProvider>();
        if (provider.channels.isEmpty &&
            provider.state != RedeCanaisLoadState.loading) {
          provider.loadChannels();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('GradeCanais'),
        actions: [
          IconButton(
            tooltip: 'Atualizar canais',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              NavigationFeedback.click();
              context.read<RedeCanaisProvider>().loadChannels();
            },
          ),
        ],
      ),
      body: Consumer2<RedeCanaisProvider, FavoritesProvider>(
        builder: (context, provider, favorites, _) {
          final visibleChannels = _visibleChannels(provider, favorites);
          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Row(
                children: [
                  if (wide)
                    SizedBox(
                      width: 236,
                      child: _CategorySidebar(
                        provider: provider,
                        showFavoritesOnly: _showFavoritesOnly,
                        onCategorySelected: provider.setCategory,
                        onFavoritesSelected: _toggleFavoritesOnly,
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: Column(
                            children: [
                              ChannelSearchBar(
                                initialQuery: provider.searchQuery,
                                onChanged: provider.setSearchQuery,
                                onClear: provider.clearSearch,
                                hintText: 'Buscar por nome, categoria ou descrição...',
                              ),
                              if (!wide) ...[
                                const SizedBox(height: 10),
                                _MobileFilters(
                                  provider: provider,
                                  showFavoritesOnly: _showFavoritesOnly,
                                  onCategorySelected: provider.setCategory,
                                  onFavoritesSelected: _toggleFavoritesOnly,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    '${visibleChannels.length} de ${provider.channels.length} canais',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (provider.selectedCategory != null ||
                                      _showFavoritesOnly ||
                                      provider.searchQuery.isNotEmpty)
                                    TextButton.icon(
                                      onPressed: _clearFilters,
                                      icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                                      label: const Text('Limpar filtros'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.primaryLight,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Colors.white12),
                        Expanded(
                          child: _buildContent(provider, visibleChannels, favorites),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  List<RedeCanaisChannel> _visibleChannels(
    RedeCanaisProvider provider,
    FavoritesProvider favorites,
  ) {
    final channels = provider.filteredChannels;
    if (!_showFavoritesOnly) return channels;
    return channels
        .where((channel) => favorites.isFavorite(channel.id))
        .toList();
  }

  Widget _buildContent(
    RedeCanaisProvider provider,
    List<RedeCanaisChannel> channels,
    FavoritesProvider favorites,
  ) {
    if (provider.state == RedeCanaisLoadState.initial ||
        (provider.state == RedeCanaisLoadState.loading &&
            provider.channels.isEmpty)) {
      return const LoadingView(
        message: 'Carregando GradeCanais...',
        variant: LoadingViewVariant.skeleton,
      );
    }

    if (provider.state == RedeCanaisLoadState.error &&
        provider.channels.isEmpty) {
      return ErrorView(
        message: provider.errorMessage ?? 'Não foi possível carregar o catálogo.',
        onRetry: provider.retry,
      );
    }

    if (channels.isEmpty) {
      final hasFilters = _showFavoritesOnly ||
          provider.searchQuery.isNotEmpty ||
          provider.selectedCategory != null;
      return EmptyView(
        message: _showFavoritesOnly && provider.channels.isNotEmpty
            ? 'Você ainda não favoritou canais nesta visão.'
            : hasFilters
                ? 'Nenhum canal corresponde aos filtros atuais.'
                : 'Nenhum canal disponível no catálogo no momento.',
        onClearFilters: hasFilters ? _clearFilters : null,
      );
    }

    return RefreshIndicator(
      onRefresh: provider.loadChannels,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final crossAxisCount = width >= 1200
              ? 4
              : width >= 760
                  ? 3
                  : width >= 480
                      ? 2
                      : 1;
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: 0.86,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: channels.length,
            itemBuilder: (context, index) {
              final channel = channels[index];
              return GradeCanaisChannelCard(
                channel: channel,
                isFavorite: favorites.isFavorite(channel.id),
                onFavoriteToggle: () => favorites.toggleFavorite(channel.id),
                onTap: () => Navigator.of(context).push(
                  AppPageRoute<void>(
                    builder: (_) => GradeCanaisHubScreen(
                      channel: channel,
                      channels: channels,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _toggleFavoritesOnly() {
    NavigationFeedback.click();
    setState(() => _showFavoritesOnly = !_showFavoritesOnly);
  }

  void _clearFilters() {
    NavigationFeedback.click();
    context.read<RedeCanaisProvider>().clearFilters();
    if (_showFavoritesOnly) {
      setState(() => _showFavoritesOnly = false);
    }
  }
}

class _CategorySidebar extends StatelessWidget {
  final RedeCanaisProvider provider;
  final bool showFavoritesOnly;
  final ValueChanged<String?> onCategorySelected;
  final VoidCallback onFavoritesSelected;

  const _CategorySidebar({
    required this.provider,
    required this.showFavoritesOnly,
    required this.onCategorySelected,
    required this.onFavoritesSelected,
  });

  @override
  Widget build(BuildContext context) {
    final categories = provider.availableCategories;
    return Container(
      color: AppColors.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              'TIPOS DE CANAL',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          _CategoryTile(
            label: 'Todos os tipos',
            icon: Icons.grid_view_rounded,
            selected: provider.selectedCategory == null,
            onTap: () {
              NavigationFeedback.click();
              onCategorySelected(null);
            },
          ),
          ...categories.map(
            (category) => _CategoryTile(
              label: gradeCanaisCategoryLabel(category),
              icon: gradeCanaisCategoryIcon(category),
              selected: provider.selectedCategory == category,
              onTap: () {
                NavigationFeedback.click();
                onCategorySelected(category);
              },
            ),
          ),
          if (categories.isEmpty ||
              (categories.length == 1 &&
                  categories.first == RedeCanaisProvider.uncategorizedCategory)) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                'O catálogo não publica tipos estruturados para estes canais.',
                style: TextStyle(color: AppColors.muted, fontSize: 11, height: 1.4),
              ),
            ),
          ],
          const Divider(height: 28, color: Colors.white12),
          _CategoryTile(
            label: 'Somente favoritos',
            icon: Icons.favorite_border_rounded,
            selected: showFavoritesOnly,
            onTap: onFavoritesSelected,
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          dense: true,
          selected: selected,
          onTap: onTap,
          leading: Icon(
            icon,
            size: 20,
            color: selected ? AppColors.primaryLight : AppColors.muted,
          ),
          title: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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

class _MobileFilters extends StatelessWidget {
  final RedeCanaisProvider provider;
  final bool showFavoritesOnly;
  final ValueChanged<String?> onCategorySelected;
  final VoidCallback onFavoritesSelected;

  const _MobileFilters({
    required this.provider,
    required this.showFavoritesOnly,
    required this.onCategorySelected,
    required this.onFavoritesSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChip(
            label: 'Todos',
            icon: Icons.grid_view_rounded,
            selected: provider.selectedCategory == null,
            onSelected: () {
              NavigationFeedback.click();
              onCategorySelected(null);
            },
          ),
          const SizedBox(width: 8),
          ...provider.availableCategories.map(
            (category) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _FilterChip(
                label: gradeCanaisCategoryLabel(category),
                icon: gradeCanaisCategoryIcon(category),
                selected: provider.selectedCategory == category,
                onSelected: () {
                  NavigationFeedback.click();
                  onCategorySelected(category);
                },
              ),
            ),
          ),
          _FilterChip(
            label: 'Favoritos',
            icon: Icons.favorite_border_rounded,
            selected: showFavoritesOnly,
            onSelected: onFavoritesSelected,
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      selected: selected,
      label: Text(label, style: const TextStyle(fontSize: 12)),
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? AppColors.primaryLight : AppColors.muted,
      ),
      onSelected: (_) => onSelected(),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primary.withOpacity(0.28),
      side: BorderSide(
        color: selected ? AppColors.primary : Colors.white12,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}
