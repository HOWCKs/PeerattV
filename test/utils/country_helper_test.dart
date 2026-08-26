import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/utils/country_helper.dart';

void main() {
  group('CountryHelper', () {
    test('getCountryFlag generates correct emoji for BR', () {
      final flag = CountryHelper.getCountryFlag('BR');
      expect(flag, '🇧🇷');
    });

    test('getCountryFlag generates correct emoji for US', () {
      final flag = CountryHelper.getCountryFlag('US');
      expect(flag, '🇺🇸');
    });

    test('getCountryFlag handles empty or invalid code gracefully', () {
      expect(CountryHelper.getCountryFlag(''), '🌐');
      expect(CountryHelper.getCountryFlag('INT'), '🌐');
      expect(CountryHelper.getCountryFlag('XX'), '🌐');
    });

    test('getCountryName returns Portuguese name', () {
      expect(CountryHelper.getCountryName('BR'), 'Brasil');
      expect(CountryHelper.getCountryName('US'), 'Estados Unidos');
      expect(CountryHelper.getCountryName('PT'), 'Portugal');
      expect(CountryHelper.getCountryName('ES'), 'Espanha');
      expect(CountryHelper.getCountryName('UNKNOWN_CODE'), 'UNKNOWN_CODE');
    });

    test('getCountryDisplayLabel returns formatted string with flag and name', () {
      final label = CountryHelper.getCountryDisplayLabel('BR');
      expect(label.contains('🇧🇷'), isTrue);
      expect(label.contains('Brasil'), isTrue);
      expect(label.contains('BR'), isTrue);
    });
  });
}
