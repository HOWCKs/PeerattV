class CountryHelper {
  static const Map<String, String> _countryNamesPt = {
    'BR': 'Brasil',
    'US': 'Estados Unidos',
    'PT': 'Portugal',
    'ES': 'Espanha',
    'AR': 'Argentina',
    'GB': 'Reino Unido',
    'UK': 'Reino Unido',
    'FR': 'França',
    'DE': 'Alemanha',
    'IT': 'Itália',
    'MX': 'México',
    'CA': 'Canadá',
    'CL': 'Chile',
    'CO': 'Colômbia',
    'PE': 'Peru',
    'UY': 'Uruguai',
    'PY': 'Paraguai',
    'BO': 'Bolívia',
    'EC': 'Equador',
    'VE': 'Venezuela',
    'AO': 'Angola',
    'MZ': 'Moçambique',
    'CV': 'Cabo Verde',
    'JP': 'Japão',
    'CN': 'China',
    'KR': 'Coreia do Sul',
    'RU': 'Rússia',
    'AU': 'Austrália',
    'IN': 'Índia',
    'NL': 'Holanda',
    'BE': 'Bélgica',
    'CH': 'Suíça',
    'AT': 'Áustria',
    'SE': 'Suécia',
    'NO': 'Noruega',
    'DK': 'Dinamarca',
    'FI': 'Finlândia',
    'IE': 'Irlanda',
    'TR': 'Turquia',
    'GR': 'Grécia',
    'PL': 'Polônia',
    'ZA': 'África do Sul',
    'EG': 'Egito',
    'MA': 'Marrocos',
    'IL': 'Israel',
    'AE': 'Emirados Árabes',
    'SA': 'Arábia Saudita',
    'NZ': 'Nova Zelândia',
    'INT': 'Internacional',
    'XX': 'Desconhecido',
  };

  /// Converts a two-letter country code (e.g. "BR", "US") to a flag emoji (e.g. 🇧🇷, 🇺🇸).
  static String getCountryFlag(String countryCode) {
    if (countryCode.isEmpty) return '🌐';
    final code = countryCode.trim().toUpperCase();
    if (code == 'INT' || code == 'XX' || code.length != 2) return '🌐';

    final int firstLetter = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
    final int secondLetter = code.codeUnitAt(1) - 0x41 + 0x1F1E6;

    if (firstLetter < 0x1F1E6 || firstLetter > 0x1F1FF ||
        secondLetter < 0x1F1E6 || secondLetter > 0x1F1FF) {
      return '🌐';
    }

    return String.fromCharCode(firstLetter) + String.fromCharCode(secondLetter);
  }

  /// Returns the Portuguese name of the country if available, or the code.
  static String getCountryName(String countryCode) {
    if (countryCode.isEmpty) return 'Todos';
    final code = countryCode.trim().toUpperCase();
    return _countryNamesPt[code] ?? code;
  }

  /// Returns a formatted label like "🇧🇷 Brasil (BR)" or "🇺🇸 Estados Unidos (US)".
  static String getCountryDisplayLabel(String countryCode) {
    if (countryCode.isEmpty) return 'Todos';
    final code = countryCode.trim().toUpperCase();
    final flag = getCountryFlag(code);
    final name = getCountryName(code);
    if (name == code) {
      return '$flag $code';
    }
    return '$flag $name ($code)';
  }
}
