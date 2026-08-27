import 'package:flutter/material.dart';

import '../services/kodi_settings_service.dart';

/// Formulário nativo Flutter gerado a partir do `resources/settings.xml`
/// de um add-on Kodi (text/senha/bool/enum/labelenum + separadores).
///
/// Ao salvar, devolve `Map<String, String>` (id → valor) via Navigator.
class KodiSettingsPage extends StatefulWidget {
  final String addonName;
  final KodiSettingsTemplate template;
  final Map<String, String> initialValues;

  const KodiSettingsPage({
    super.key,
    required this.addonName,
    required this.template,
    required this.initialValues,
  });

  @override
  State<KodiSettingsPage> createState() => _KodiSettingsPageState();
}

class _KodiSettingsPageState extends State<KodiSettingsPage> {
  late final Map<String, TextEditingController> _controllers;
  late final Map<String, String> _values;

  @override
  void initState() {
    super.initState();
    _controllers = {};
    _values = {...widget.initialValues};
    for (final field in widget.template.fields) {
      if (!field.isEditable || field.isChoice) continue;
      final initial = (_values[field.id] ?? field.defaultValue ?? '');
      _controllers[field.id] = TextEditingController(text: initial);
      if (field.isChoice) continue;
    }
    // escolhas (enum/labelenum): valor inicial = preenchido ou default
    for (final field in widget.template.fields) {
      if (!field.isEditable || !field.isChoice) continue;
      if (!_values.containsKey(field.id)) {
        final def = field.defaultValue;
        if (def != null && field.values.contains(def)) {
          _values[field.id] = def;
        } else if (field.values.isNotEmpty) {
          _values[field.id] = field.values.first;
        }
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = <String, String>{..._values};
    for (final entry in _controllers.entries) {
      values[entry.key] = entry.value.text.trim();
    }
    // remove vazios de campos opcionais
    values.removeWhere((_, v) => v.isEmpty);
    Navigator.pop(context, values);
  }

  @override
  Widget build(BuildContext context) {
    final editableCount =
        widget.template.fields.where((f) => f.isEditable).length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Configurar ${widget.addonName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '$editableCount campo(s) do settings.xml',
              style: const TextStyle(fontSize: 11, color: Colors.white38),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Salvar',
            icon: const Icon(Icons.check_rounded, color: Colors.tealAccent),
            onPressed: _save,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.tealAccent,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.save_rounded),
        label: const Text('Salvar e importar'),
        onPressed: _save,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          for (final field in widget.template.fields) _buildField(field),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Os valores ficam salvos no aparelho e podem ser reeditados a '
              'qualquer momento.',
              style: TextStyle(fontSize: 11, color: Colors.white30),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(KodiSettingField field) {
    if (field.type == 'lsep' || field.type == 'sep') {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              field.label.toUpperCase(),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.deepPurpleAccent,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            const Divider(height: 1, color: Colors.white12),
          ],
        ),
      );
    }

    if (!field.isEditable) {
      if (field.type == 'action') {
        return const SizedBox.shrink(); // ações rodam scripts no Kodi
      }
    }

    switch (field.type) {
      case 'bool':
        final value = (_values[field.id] ?? field.defaultValue ?? 'false') == 'true';
        return SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Text(
            field.label,
            style: const TextStyle(fontSize: 14, color: Colors.white),
          ),
          value: value,
          activeColor: Colors.deepPurpleAccent,
          onChanged: (v) => setState(() => _values[field.id] = v ? 'true' : 'false'),
        );
      case 'enum':
      case 'labelenum':
        final options =
            field.values.isNotEmpty ? field.values : <String>[_values[field.id] ?? ''];
        var current = _values[field.id] ?? field.defaultValue;
        if (!options.contains(current)) current = options.isNotEmpty ? options.first : null;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: DropdownButtonFormField<String>(
            value: current,
            decoration: InputDecoration(
              labelText: field.label,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (final opt in options)
                DropdownMenuItem(value: opt, child: Text(opt, style: const TextStyle(fontSize: 13))),
            ],
            onChanged: (v) => setState(() => _values[field.id] = v ?? ''),
          ),
        );
      case 'action':
        return const SizedBox.shrink();
      default:
        // text, number, path, folder...
        final controller = _controllers[field.id]!;
        final isNumber = field.type == 'number';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: TextField(
            controller: controller,
            obscureText: field.hidden,
            keyboardType: isNumber ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(
              labelText: field.label + (field.hidden ? ' (senha)' : ''),
              hintText: field.defaultValue,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        );
    }
  }
}
