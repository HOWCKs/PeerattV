import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/utils/country_helper.dart';

void main() {
  group('CountryHelper', () {
    test('getCountryCode normalizes codes without emoji flags', () {
      expect(CountryHelper.getCountryCode('BR'), 'BR');
      expect(CountryHelper.getCountryCode('us'), 'US');
      expect(CountryHelper.getCountryCode('INT'), 'INT');
    });

    test('getCountryCode handles empty or invalid codes gracefully', () {
      expect(CountryHelper.getCountryCode(''), 'XX');
      expect(CountryHelper.getCountryCode('UNKNOWN_CODE'), 'XX');
      expect(CountryHelper.getCountryCode('XX'), 'XX');
    });

    test('getCountryName returns Portuguese name', () {
      expect(CountryHelper.getCountryName('BR'), 'Brasil');
      expect(CountryHelper.getCountryName('US'), 'Estados Unidos');
      expect(CountryHelper.getCountryName('PT'), 'Portugal');
      expect(CountryHelper.getCountryName('ES'), 'Espanha');
      expect(CountryHelper.getCountryName('UNKNOWN_CODE'), 'UNKNOWN_CODE');
    });

    test('getCountryDisplayLabel returns text and code without flag emoji', () {
      expect(CountryHelper.getCountryDisplayLabel('BR'), 'Brasil (BR)');
      expect(CountryHelper.getCountryDisplayLabel('US'), 'Estados Unidos (US)');
      expect(CountryHelper.getCountryDisplayLabel(''), 'Todos');
      expect(CountryHelper.getCountryDisplayLabel('XX'), 'Desconhecido');
    });
  });
}
