import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/category_helper.dart';
import '../utils/country_helper.dart';

class ChannelSearchBar extends StatefulWidget {
  final String initialQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final Duration debounceDuration;
  final String hintText;

  const ChannelSearchBar({
    super.key,
    required this.initialQuery,
    required this.onChanged,
    required this.onClear,
    this.debounceDuration = const Duration(milliseconds: 300),
    this.hintText = 'Buscar por nome, país, categoria...',
  });

  @override
  State<ChannelSearchBar> createState() => _ChannelSearchBarState();
}

class _ChannelSearchBarState extends State<ChannelSearchBar> {
  late final TextEditingController _controller;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant ChannelSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery && _controller.text != widget.initialQuery) {
      _controller.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onTextChange(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(widget.debounceDuration, () {
      widget.onChanged(value);
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _onTextChange,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: const TextStyle(color: Colors.white54, fontSize: 14),
        prefixIcon: const Icon(Icons.search, color: Colors.deepPurpleAccent),
        suffixIcon: _controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.white54),
                onPressed: () {
                  _controller.clear();
                  widget.onClear();
                  setState(() {});
                },
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF1E1E1E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}

class FilterChips extends StatelessWidget {
  final List<String> countries;
  final List<String> categories;
  final String? selectedCountry;
  final String? selectedCategory;
  final bool onlyHls;
  final ValueChanged<String?> onCountryChanged;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<bool> onOnlyHlsChanged;
  final VoidCallback onClearFilters;

  const FilterChips({
    super.key,
    required this.countries,
    required this.categories,
    required this.selectedCountry,
    required this.selectedCategory,
    this.onlyHls = false,
    required this.onCountryChanged,
    required this.onCategoryChanged,
    required this.onOnlyHlsChanged,
    required this.onClearFilters,
  });

  @override
  Widget build(BuildContext context) {
    final hasActiveFilter = selectedCountry != null || selectedCategory != null || onlyHls;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Country Dropdown
          _buildCountryDropdown(context),
          const SizedBox(width: 8),

          // Category Dropdown
          _buildCategoryDropdown(context),
          const SizedBox(width: 8),

          // Only HLS Filter Chip
          FilterChip(
            selected: onlyHls,
            label: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.hd, size: 16, color: Colors.greenAccent),
                SizedBox(width: 4),
                Text('Apenas HLS', style: TextStyle(fontSize: 12)),
              ],
            ),
            selectedColor: Colors.deepPurple.withOpacity(0.4),
            backgroundColor: const Color(0xFF1E1E1E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: onlyHls ? Colors.deepPurpleAccent : Colors.white12,
              ),
            ),
            onSelected: onOnlyHlsChanged,
          ),
          const SizedBox(width: 8),

          // Clear Filters Action Chip
          if (hasActiveFilter)
            ActionChip(
              label: const Text('Limpar', style: TextStyle(fontSize: 12, color: Colors.white)),
              avatar: const Icon(Icons.clear, size: 16, color: Colors.white70),
              onPressed: onClearFilters,
              backgroundColor: Colors.white10,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Colors.white24),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCountryDropdown(BuildContext context) {
    final sortedCountries = List<String>.from(countries)
      ..sort((a, b) => CountryHelper.getCountryName(a).compareTo(CountryHelper.getCountryName(b)));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: selectedCountry != null ? Colors.deepPurple.withOpacity(0.3) : const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selectedCountry != null ? Colors.deepPurpleAccent : Colors.white12,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: selectedCountry,
          hint: const Row(
            children: [
              Icon(Icons.flag_outlined, size: 16, color: Colors.white70),
              SizedBox(width: 6),
              Text('País', style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 20),
          dropdownColor: const Color(0xFF2A2A2A),
          style: const TextStyle(color: Colors.white, fontSize: 13),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.public, size: 16, color: Colors.white70),
                  SizedBox(width: 6),
                  Text('Todos os Países'),
                ],
              ),
            ),
            ...sortedCountries.map((c) => DropdownMenuItem<String?>(
                  value: c,
                  child: Text(
                    CountryHelper.getCountryDisplayLabel(c),
                    overflow: TextOverflow.ellipsis,
                  ),
                )),
          ],
          onChanged: onCountryChanged,
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown(BuildContext context) {
    final sortedCategories = List<String>.from(categories)
      ..sort((a, b) => CategoryHelper.getLabel(a).compareTo(CategoryHelper.getLabel(b)));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: selectedCategory != null ? Colors.deepPurple.withOpacity(0.3) : const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selectedCategory != null ? Colors.deepPurpleAccent : Colors.white12,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: selectedCategory,
          hint: const Row(
            children: [
              Icon(Icons.category_outlined, size: 16, color: Colors.white70),
              SizedBox(width: 6),
              Text('Categoria', style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 20),
          dropdownColor: const Color(0xFF2A2A2A),
          style: const TextStyle(color: Colors.white, fontSize: 13),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tv, size: 16, color: Colors.white70),
                  SizedBox(width: 6),
                  Text('Todas as Categorias'),
                ],
              ),
            ),
            ...sortedCategories.map((cat) {
              final info = CategoryHelper.getInfo(cat);
              return DropdownMenuItem<String?>(
                value: cat,
                child: Row(
                  children: [
                    Icon(info.icon, size: 16, color: info.color),
                    const SizedBox(width: 6),
                    Text(info.label, overflow: TextOverflow.ellipsis),
                  ],
                ),
              );
            }),
          ],
          onChanged: onCategoryChanged,
        ),
      ),
    );
  }
}
