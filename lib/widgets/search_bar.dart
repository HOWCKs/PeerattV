import 'package:flutter/material.dart';

class ChannelSearchBar extends StatefulWidget {
  final String initialQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const ChannelSearchBar({
    super.key,
    required this.initialQuery,
    required this.onChanged,
    required this.onClear,
  });

  @override
  State<ChannelSearchBar> createState() => _ChannelSearchBarState();
}

class _ChannelSearchBarState extends State<ChannelSearchBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant ChannelSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery) {
      _controller.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: 'Buscar por nome, país, categoria...',
        hintStyle: const TextStyle(color: Colors.white54),
        prefixIcon: const Icon(Icons.search, color: Colors.white54),
        suffixIcon: _controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.white54),
                onPressed: () {
                  _controller.clear();
                  widget.onClear();
                },
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF1E1E1E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

class FilterChips extends StatelessWidget {
  final List<String> countries;
  final List<String> categories;
  final String? selectedCountry;
  final String? selectedCategory;
  final ValueChanged<String?> onCountryChanged;
  final ValueChanged<String?> onCategoryChanged;
  final VoidCallback onClearFilters;

  const FilterChips({
    super.key,
    required this.countries,
    required this.categories,
    required this.selectedCountry,
    required this.selectedCategory,
    required this.onCountryChanged,
    required this.onCategoryChanged,
    required this.onClearFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildDropdown(
                context,
                label: 'País',
                icon: Icons.flag,
                value: selectedCountry,
                items: countries,
                onChanged: onCountryChanged,
              ),
              const SizedBox(width: 12),
              _buildDropdown(
                context,
                label: 'Categoria',
                icon: Icons.category,
                value: selectedCategory,
                items: categories,
                onChanged: onCategoryChanged,
              ),
              const SizedBox(width: 12),
              if (selectedCountry != null || selectedCategory != null)
                ActionChip(
                  label: const Text('Limpar'),
                  avatar: const Icon(Icons.clear, size: 18),
                  onPressed: onClearFilters,
                  backgroundColor: Colors.white10,
                  labelStyle: const TextStyle(color: Colors.white),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(
    BuildContext context, {
    required String label,
    required IconData icon,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    // Limit items for performance, show first 100 + search? For MVP show all in dropdown
    final displayItems = items.take(200).toList();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          hint: Row(
            children: [
              Icon(icon, size: 18, color: Colors.white54),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: Colors.white70)),
            ],
          ),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white54),
          dropdownColor: const Color(0xFF2A2A2A),
          style: const TextStyle(color: Colors.white),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text('Todos $label'),
            ),
            ...displayItems.map((e) => DropdownMenuItem<String?>(
                  value: e,
                  child: Text(e, overflow: TextOverflow.ellipsis),
                )),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}
