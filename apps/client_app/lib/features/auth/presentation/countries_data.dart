/// Country definitions matching `src/components/app-portal/auth/countries.ts`.
class AuthCountry {
  final String code; // ISO2
  final String name;
  final String dial; // without '+'
  final String flag;

  const AuthCountry({
    required this.code,
    required this.name,
    required this.dial,
    required this.flag,
  });
}

String _emojiFlag(String iso) {
  return iso.toUpperCase().runes.map((r) => String.fromCharCode(127397 + r)).join('');
}

final List<AuthCountry> kAuthCountries = [
  AuthCountry(code: 'CM', name: 'Cameroon', dial: '237', flag: _emojiFlag('CM')),
  AuthCountry(code: 'US', name: 'United States', dial: '1', flag: _emojiFlag('US')),
  AuthCountry(code: 'GB', name: 'United Kingdom', dial: '44', flag: _emojiFlag('GB')),
  AuthCountry(code: 'FR', name: 'France', dial: '33', flag: _emojiFlag('FR')),
  AuthCountry(code: 'NG', name: 'Nigeria', dial: '234', flag: _emojiFlag('NG')),
  AuthCountry(code: 'GA', name: 'Gabon', dial: '241', flag: _emojiFlag('GA')),
  AuthCountry(code: 'CG', name: 'Congo', dial: '242', flag: _emojiFlag('CG')),
  AuthCountry(code: 'TD', name: 'Chad', dial: '235', flag: _emojiFlag('TD')),
  AuthCountry(code: 'CF', name: 'Central African Republic', dial: '236', flag: _emojiFlag('CF')),
  AuthCountry(code: 'GQ', name: 'Equatorial Guinea', dial: '240', flag: _emojiFlag('GQ')),
  AuthCountry(code: 'CI', name: "Côte d'Ivoire", dial: '225', flag: _emojiFlag('CI')),
  AuthCountry(code: 'SN', name: 'Senegal', dial: '221', flag: _emojiFlag('SN')),
  AuthCountry(code: 'GH', name: 'Ghana', dial: '233', flag: _emojiFlag('GH')),
  AuthCountry(code: 'KE', name: 'Kenya', dial: '254', flag: _emojiFlag('KE')),
  AuthCountry(code: 'ZA', name: 'South Africa', dial: '27', flag: _emojiFlag('ZA')),
  AuthCountry(code: 'CA', name: 'Canada', dial: '1', flag: _emojiFlag('CA')),
  AuthCountry(code: 'BE', name: 'Belgium', dial: '32', flag: _emojiFlag('BE')),
  AuthCountry(code: 'CH', name: 'Switzerland', dial: '41', flag: _emojiFlag('CH')),
  AuthCountry(code: 'DE', name: 'Germany', dial: '49', flag: _emojiFlag('DE')),
  AuthCountry(code: 'ES', name: 'Spain', dial: '34', flag: _emojiFlag('ES')),
  AuthCountry(code: 'IT', name: 'Italy', dial: '39', flag: _emojiFlag('IT')),
  AuthCountry(code: 'NL', name: 'Netherlands', dial: '31', flag: _emojiFlag('NL')),
  AuthCountry(code: 'AE', name: 'United Arab Emirates', dial: '971', flag: _emojiFlag('AE')),
  AuthCountry(code: 'SA', name: 'Saudi Arabia', dial: '966', flag: _emojiFlag('SA')),
  AuthCountry(code: 'IN', name: 'India', dial: '91', flag: _emojiFlag('IN')),
  AuthCountry(code: 'CN', name: 'China', dial: '86', flag: _emojiFlag('CN')),
  AuthCountry(code: 'AU', name: 'Australia', dial: '61', flag: _emojiFlag('AU')),
];

final AuthCountry kDefaultCountry = kAuthCountries[0]; // Cameroon (CEMAC flagship)

