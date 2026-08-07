import 'dart:math';

/// Plausible-looking sample data for the "create organisation" forms.
///
/// Debug builds only — the autofill button that calls this is compiled out of
/// release, and every value here is obviously fake on inspection. The point is
/// to skip the typing while testing the create flows, so the values must pass
/// the same validation a real entry would: a ten-digit mobile, a non-empty
/// place, a GST number in the 15-character format.
class DebugSampleOrg {
  const DebugSampleOrg({
    required this.name,
    required this.mobile,
    required this.email,
    required this.place,
    required this.gst,
  });

  final String name;
  final String mobile;
  final String email;
  final String place;
  final String gst;
}

final _random = Random();

const _distributorNames = [
  'Krishna Agri Distributors',
  'Godavari Pump Traders',
  'Sahyadri Agro Supply',
  'Shree Balaji Distributors',
  'Deccan Irrigation Co.',
  'Maruti Agri Enterprises',
  'Panchganga Pump House',
  'Ganesh Agro Agencies',
];

const _dealerNames = [
  'Sai Pump Center',
  'Jai Kisan Hardware',
  'Vitthal Agro Store',
  'New Bharat Pump Mart',
  'Shivneri Water Works',
  'Om Sai Traders',
  'Tulja Bhavani Pumps',
  'Anand Borewell Supply',
];

/// (city, district-or-state, GST state code) — the code has to match the place
/// for the sample to look coherent.
const _places = [
  ('Nashik', 'Maharashtra', '27'),
  ('Sinnar', 'Nashik', '27'),
  ('Baramati', 'Pune', '27'),
  ('Kolhapur', 'Maharashtra', '27'),
  ('Belgaum', 'Karnataka', '29'),
  ('Hubli', 'Karnataka', '29'),
  ('Surat', 'Gujarat', '24'),
  ('Rajkot', 'Gujarat', '24'),
];

const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String _randomLetters(int count) =>
    List.generate(count, (_) => _letters[_random.nextInt(26)]).join();

String _randomDigits(int count) =>
    List.generate(count, (_) => _random.nextInt(10).toString()).join();

/// Ten digits, spaced 5+5 the way the placeholders show them. Indian mobile
/// numbers start 6–9, so the first digit is drawn from that range.
String _randomMobile() {
  final first = 6 + _random.nextInt(4);
  return '$first${_randomDigits(4)} ${_randomDigits(5)}';
}

/// 15 characters: state code, 5 letters (PAN prefix), 4 digits, PAN check
/// letter, entity number, a literal Z, then a checksum character. Not a real
/// checksum — it only has to look like a GSTIN.
String _randomGst(String stateCode) =>
    '$stateCode${_randomLetters(5)}${_randomDigits(4)}'
    '${_randomLetters(1)}${_randomDigits(1)}Z${_randomDigits(1)}';

final _nonAlphanumericRe = RegExp('[^a-z0-9]');

/// `Deccan Irrigation Co.` → `owner47@deccanirrigationco.in`.
///
/// The two-digit suffix is not decoration: the names above are drawn from a
/// list of eight, and an address may only ever back one account, so without it
/// a second autofilled create would be rejected as a duplicate.
String _sampleEmail(String name) {
  final slug = name.toLowerCase().replaceAll(_nonAlphanumericRe, '');
  return 'owner${10 + _random.nextInt(90)}@$slug.in';
}

DebugSampleOrg _sample(List<String> names) {
  final (city, region, stateCode) = _places[_random.nextInt(_places.length)];
  final name = names[_random.nextInt(names.length)];
  return DebugSampleOrg(
    name: name,
    mobile: _randomMobile(),
    email: _sampleEmail(name),
    place: '$city, $region',
    gst: _randomGst(stateCode),
  );
}

DebugSampleOrg randomDistributorSample() => _sample(_distributorNames);

DebugSampleOrg randomDealerSample() => _sample(_dealerNames);
