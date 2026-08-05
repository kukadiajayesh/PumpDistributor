import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Static demo data ported 1:1 from the prototype's `const TRANSFERS = [...]`
/// style tables. Nothing here is fetched from a backend — this app has none.

class StatusStyle {
  const StatusStyle(this.tint, this.color);
  final Color tint;
  final Color color;
}

const Map<String, StatusStyle> kStatusStyle = {
  'created': StatusStyle(Color(0x29DC693C), Color(0xFFB4522C)),
  'shipped': StatusStyle(Color(0x240071D3), AppColors.cerulean),
  'delivered': StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E)),
  'pending': StatusStyle(Color(0x24ED3835), Color(0xFFC22E2B)),
  'accepted': StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E)),
};

class Transfer {
  const Transfer({
    required this.id,
    required this.to,
    required this.range,
    required this.qty,
    required this.status,
    required this.date,
  });
  final String id;
  final String to;
  final String range;
  final int qty;
  final String status;
  final String date;
}

const kTransfers = [
  Transfer(
    id: 'TRF-2261',
    to: 'Krishna Agri Distributors',
    range: '06260001 – 06260100',
    qty: 100,
    status: 'delivered',
    date: 'Jul 24',
  ),
  Transfer(
    id: 'TRF-2260',
    to: 'Godavari Pumps & Motors',
    range: '06259801 – 06259900',
    qty: 100,
    status: 'shipped',
    date: 'Jul 22',
  ),
  Transfer(
    id: 'TRF-2259',
    to: 'Sahyadri Irrigation Co.',
    range: '06259651 – 06259800',
    qty: 150,
    status: 'created',
    date: 'Jul 21',
  ),
  Transfer(
    id: 'TRF-2258',
    to: 'Krishna Agri Distributors',
    range: '06259451 – 06259650',
    qty: 200,
    status: 'delivered',
    date: 'Jul 15',
  ),
];

class Distributor {
  const Distributor({
    required this.id,
    required this.name,
    required this.place,
    required this.dealers,
    required this.stock,
    required this.initials,
  });
  final String id;
  final String name;
  final String place;
  final int dealers;
  final int stock;
  final String initials;
}

const kDistributors = [
  Distributor(
    id: 'DST-014',
    name: 'Krishna Agri Distributors',
    place: 'Nashik, MH',
    dealers: 12,
    stock: 340,
    initials: 'KA',
  ),
  Distributor(
    id: 'DST-011',
    name: 'Godavari Pumps & Motors',
    place: 'Aurangabad, MH',
    dealers: 8,
    stock: 186,
    initials: 'GP',
  ),
  Distributor(
    id: 'DST-009',
    name: 'Sahyadri Irrigation Co.',
    place: 'Satara, MH',
    dealers: 15,
    stock: 512,
    initials: 'SI',
  ),
  Distributor(
    id: 'DST-006',
    name: 'Bhima Borewell Supply',
    place: 'Solapur, MH',
    dealers: 5,
    stock: 94,
    initials: 'BB',
  ),
];

class ReturnItem {
  const ReturnItem({
    required this.id,
    required this.serial,
    required this.reason,
    required this.dealer,
    required this.age,
    required this.status,
  });
  final String id;
  final String serial;
  final String reason;
  final String dealer;
  final String age;
  final String status;
}

const kReturns = [
  ReturnItem(
    id: 'RTN-0042',
    serial: '06251884',
    reason: 'Motor winding burnt',
    dealer: 'Sai Pump Center',
    age: '6 days ago',
    status: 'pending',
  ),
  ReturnItem(
    id: 'RTN-0041',
    serial: '06251722',
    reason: 'Impeller cracked on install',
    dealer: 'Jai Kisan Traders',
    age: '4 days ago',
    status: 'pending',
  ),
  ReturnItem(
    id: 'RTN-0040',
    serial: '06250991',
    reason: 'Cable joint leaking',
    dealer: 'Sai Pump Center',
    age: '3 days ago',
    status: 'pending',
  ),
  ReturnItem(
    id: 'RTN-0039',
    serial: '06250455',
    reason: 'No suction after 2 weeks',
    dealer: 'Annapurna Agro',
    age: '2 days ago',
    status: 'accepted',
  ),
];

class Sale {
  const Sale({
    required this.serial,
    required this.farmer,
    required this.dealer,
    required this.date,
    required this.months,
    required this.end,
  });
  final String serial;
  final String farmer;
  final String dealer;
  final String date;
  final int months;
  final String end;

  StatusStyle get tint => months == 12
      ? const StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E))
      : months == 6
      ? const StatusStyle(Color(0x240071D3), AppColors.cerulean)
      : const StatusStyle(Color(0x29DC693C), Color(0xFFB4522C));
}

const kSales = [
  Sale(
    serial: '06260014',
    farmer: 'Ramesh Patil',
    dealer: 'Sai Pump Center',
    date: 'Jul 12, 2026',
    months: 12,
    end: 'Jul 12, 2027',
  ),
  Sale(
    serial: '06260011',
    farmer: 'Sunita Jadhav',
    dealer: 'Sai Pump Center',
    date: 'Jul 10, 2026',
    months: 6,
    end: 'Jan 10, 2027',
  ),
  Sale(
    serial: '06260008',
    farmer: 'Vikas Shinde',
    dealer: 'Jai Kisan Traders',
    date: 'Jul 8, 2026',
    months: 12,
    end: 'Jul 8, 2027',
  ),
  Sale(
    serial: '06259912',
    farmer: 'Anil Deshmukh',
    dealer: 'Annapurna Agro',
    date: 'Jul 3, 2026',
    months: 3,
    end: 'Oct 3, 2026',
  ),
  Sale(
    serial: '06259904',
    farmer: 'Mangal Kale',
    dealer: 'Sai Pump Center',
    date: 'Jun 28, 2026',
    months: 12,
    end: 'Jun 28, 2027',
  ),
  Sale(
    serial: '06259877',
    farmer: 'Dattatray More',
    dealer: 'Jai Kisan Traders',
    date: 'Jun 24, 2026',
    months: 6,
    end: 'Dec 24, 2026',
  ),
];

class Dealer {
  const Dealer({
    required this.id,
    required this.name,
    required this.place,
    required this.mobile,
    required this.stock,
    required this.sales,
    required this.initials,
  });
  final String id;
  final String name;
  final String place;
  final String mobile;
  final int stock;
  final int sales;
  final String initials;
}

const kDealers = [
  Dealer(
    id: 'DLR-108',
    name: 'Sai Pump Center',
    place: 'Sinnar',
    mobile: '99700 12238',
    stock: 46,
    sales: 118,
    initials: 'SP',
  ),
  Dealer(
    id: 'DLR-102',
    name: 'Jai Kisan Traders',
    place: 'Niphad',
    mobile: '98815 40092',
    stock: 28,
    sales: 74,
    initials: 'JK',
  ),
  Dealer(
    id: 'DLR-096',
    name: 'Annapurna Agro',
    place: 'Dindori',
    mobile: '97640 71155',
    stock: 12,
    sales: 61,
    initials: 'AA',
  ),
  Dealer(
    id: 'DLR-091',
    name: 'Balaji Borewell',
    place: 'Yeola',
    mobile: '90280 33471',
    stock: 0,
    sales: 43,
    initials: 'BB',
  ),
];

class IncomingTransfer {
  const IncomingTransfer({
    required this.id,
    required this.range,
    required this.qty,
    required this.status,
    required this.date,
  });
  final String id;
  final String range;
  final int qty;
  final String status;
  final String date;
}

const kIncoming = [
  IncomingTransfer(
    id: 'TRF-2261',
    range: '06260001 – 06260100',
    qty: 100,
    status: 'shipped',
    date: 'Jul 24',
  ),
  IncomingTransfer(
    id: 'TRF-2264',
    range: '06260341 – 06260490',
    qty: 150,
    status: 'shipped',
    date: 'Jul 29',
  ),
  IncomingTransfer(
    id: 'TRF-2266',
    range: '06260491 – 06260540',
    qty: 50,
    status: 'created',
    date: '—',
  ),
];

const kDealerStock = [
  '06260101',
  '06260102',
  '06260103',
  '06260104',
  '06260105',
  '06260106',
  '06260107',
  '06260108',
];

const kWarrantyEnd = {
  3: 'Oct 31, 2026',
  6: 'Jan 31, 2027',
  9: 'Apr 30, 2027',
  12: 'Jul 31, 2027',
};

class DistRange {
  const DistRange({required this.range, required this.note});
  final String range;
  final String note;
}

const kDistRanges = [
  DistRange(range: '06260001 – 06260100', note: '100 units · Jul 24'),
  DistRange(range: '06259451 – 06259650', note: '62 left of 200'),
  DistRange(range: '06258800 – 06258999', note: 'fully sold'),
];

class ChainStep {
  const ChainStep({required this.stage, required this.who, required this.when});
  final String stage;
  final String who;
  final String when;
}

const kChain = [
  ChainStep(
    stage: 'Manufactured',
    who: 'Batch 0626 · Week 26 line',
    when: 'Jun 25, 2026',
  ),
  ChainStep(
    stage: 'Admin → Distributor',
    who: 'Krishna Agri Distributors · TRF-2261',
    when: 'Jul 26, 2026',
  ),
  ChainStep(
    stage: 'Distributor → Dealer',
    who: 'Sai Pump Center · TRF-D-0881',
    when: 'Jul 28, 2026',
  ),
  ChainStep(
    stage: 'Sold to farmer',
    who: 'Ramesh Patil · 98604 22317',
    when: 'Jul 12, 2026',
  ),
];

class BarPoint {
  const BarPoint(this.month, this.value, this.heightPct, this.highlighted);
  final String month;
  final int value;
  final int heightPct;
  final bool highlighted;
}

const kBars = [
  BarPoint('Feb', 612, 46, false),
  BarPoint('Mar', 848, 64, false),
  BarPoint('Apr', 1104, 84, false),
  BarPoint('May', 966, 73, false),
  BarPoint('Jun', 1114, 85, false),
  BarPoint('Jul', 1248, 100, true),
];

class ExportRow {
  const ExportRow(this.name, this.rows);
  final String name;
  final String rows;
}

const kExportRows = [
  ExportRow('Sales register', '1,248 rows · Jul 2026'),
  ExportRow('Stock movement', '86 transfers · Jul 2026'),
  ExportRow('Warranty claims', '42 rows · FY 2026-27'),
  ExportRow('Distributor & dealer master', '18 + 96 rows'),
];

class NotifItem {
  const NotifItem(this.title, this.body, this.when, this.dot);
  final String title;
  final String body;
  final String when;
  final Color dot;
}

const kAdminNotifs = [
  NotifItem(
    'Damaged unit escalated',
    'Sai Pump Center escalated 06251884 — motor winding burnt.',
    '2 hours ago',
    AppColors.red,
  ),
  NotifItem(
    'Delivery confirmed',
    'Krishna Agri confirmed TRF-2261 · 100 units received.',
    'Yesterday',
    AppColors.green,
  ),
  NotifItem(
    'Transfer awaiting shipment',
    'TRF-2259 to Sahyadri Irrigation has been created for 2 days.',
    '2 days ago',
    AppColors.orange,
  ),
  NotifItem(
    '18 warranties expiring',
    'Units sold in Aug 2025 with 12-month cover expire this month.',
    '3 days ago',
    AppColors.cerulean,
  ),
  NotifItem(
    'New dealer added',
    'Godavari Pumps added Balaji Agro Agency · DLR-097.',
    'Jul 26',
    AppColors.iconMuted,
  ),
];

const kDealerNotifs = [
  NotifItem(
    'Stock received',
    '46 units · 06260101 – 06260146 from Krishna Agri.',
    'Jul 28',
    AppColors.green,
  ),
  NotifItem(
    'Escalation accepted',
    'Admin accepted RTN-0039 · credit note issued.',
    '2 days ago',
    AppColors.green,
  ),
  NotifItem(
    '4 warranties expire this month',
    'Units sold Aug 2025 with 12-month cover.',
    '3 days ago',
    AppColors.orange,
  ),
  NotifItem(
    'Escalation rejected',
    'RTN-0036 rejected — damage outside warranty terms.',
    'Jul 22',
    AppColors.red,
  ),
];

class SettingsRow {
  const SettingsRow(this.name, this.value);
  final String name;
  final String value;
}

/// Account shown on the profile screen. The prototype swaps the whole record
/// on `PROFILES[role]`, so the same shell renders all three roles.
class Profile {
  const Profile({
    required this.initials,
    required this.name,
    required this.tag,
    required this.meta1,
    required this.meta2,
    required this.rows,
  });

  final String initials;
  final String name;
  final String tag;
  final String meta1;
  final String meta2;
  final List<SettingsRow> rows;
}

const kProfiles = <String, Profile>{
  'admin': Profile(
    initials: 'AK',
    name: 'Anil Kulkarni',
    tag: 'Admin · Head office',
    meta1: 'ADM-001 · admin@saipumps.in',
    meta2: 'Sai Pumps Manufacturing, Kolhapur',
    rows: [
      SettingsRow('Company details', 'Sai Pumps'),
      SettingsRow('Users & roles', '12 active'),
      SettingsRow('Product catalogue', '48 models'),
      SettingsRow('Warranty policy', '3 / 6 / 9 / 12 months'),
      SettingsRow('Change password', ''),
      SettingsRow('Language', 'English'),
      SettingsRow('Help & support', ''),
    ],
  ),
  'dist': Profile(
    initials: 'KA',
    name: 'Krishna Agri Distributors',
    tag: 'Distributor',
    meta1: 'DST-014 · dist@krishnaagri.in',
    meta2: 'Sangli & Satara territory',
    rows: [
      SettingsRow('Business details', 'DST-014'),
      SettingsRow('My dealers', '18'),
      SettingsRow('Warranty policy', 'View only'),
      SettingsRow('Change password', ''),
      SettingsRow('Language', 'English'),
      SettingsRow('Help & support', ''),
    ],
  ),
  'dealer': Profile(
    initials: 'SP',
    name: 'Sai Pump Center',
    tag: 'Dealer',
    meta1: 'DLR-108 · dealer@saipump.in',
    meta2: 'Under Krishna Agri Distributors',
    rows: [
      SettingsRow('Business details', 'DLR-108'),
      SettingsRow('My distributor', 'Krishna Agri'),
      SettingsRow('Warranty policy', 'View only'),
      SettingsRow('Change password', ''),
      SettingsRow('Language', 'English'),
      SettingsRow('Help & support', ''),
    ],
  ),
};

class StockOption {
  const StockOption(this.serial, this.note);
  final String serial;
  final String note;
}

const kRepStock = [
  StockOption('06260101', 'V4 · 1.5 HP · 12 stage · same model'),
  StockOption('06260102', 'V4 · 1.5 HP · 12 stage · same model'),
  StockOption('06260103', 'V4 · 1.5 HP · 12 stage · same model'),
  StockOption('06260119', 'V4 · 2 HP · 14 stage · upgrade'),
];

const kDamagedHeld = [
  StockOption('06251884', 'Swapped Jul 31 · warranty to Mar 14, 2027'),
  StockOption('06251722', 'Swapped Jul 29 · warranty to Feb 2, 2027'),
  StockOption('06250991', 'Swapped Jul 27 · warranty to Nov 18, 2026'),
];
