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

  /// Returns a normalized country code without using flag emoji.
  static String getCountryCode(String countryCode) {
    final code = countryCode.trim().toUpperCase();
    if (code.isEmpty) return 'XX';
    if (code == 'INT' || code == 'XX') return code;
    if (code.length != 2 || !RegExp(r'^[A-Z]{2}$').hasMatch(code)) return 'XX';
    return code;
  }

  /// Returns the Portuguese name of the country if available, or the original code.
  static String getCountryName(String countryCode) {
    final rawCode = countryCode.trim().toUpperCase();
    if (rawCode.isEmpty) return 'Todos';
    final code = getCountryCode(rawCode);
    if (code == 'XX' && rawCode != 'XX') return rawCode;
    return _countryNamesPt[code] ?? rawCode;
  }

  /// Returns a label such as "Brasil (BR)" without emoji flags.
  static String getCountryDisplayLabel(String countryCode) {
    final rawCode = countryCode.trim().toUpperCase();
    if (rawCode.isEmpty) return 'Todos';
    if (rawCode == 'XX') return 'Desconhecido';
    final code = getCountryCode(rawCode);
    final name = getCountryName(rawCode);
    if (name == rawCode) return rawCode;
    return '$name ($code)';
  }
}
