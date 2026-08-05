import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/models/pump.dart';
import 'package:pump_warranty_app/repositories/in_memory_pump_repository.dart';
import 'package:pump_warranty_app/repositories/pump_repository.dart';
import 'package:pump_warranty_app/util/dates.dart';

/// Exercises the rules the database enforces — ownership scoping and
/// sell-once — against the in-memory implementation. The same behaviour is
/// enforced server-side by the `sell_pump` function and the UNIQUE constraint
/// on `sales.serial`.
void main() {
  late InMemoryPumpRepository repo;

  setUp(() => repo = InMemoryPumpRepository());

  group('stock', () {
    test('dealer holds the 46 serials the design shows', () async {
      final stock = await repo.stockFor(DemoOrgs.dealer);

      expect(stock.total, 46);
      expect(stock.ranges, hasLength(1));
      expect(stock.ranges.single.start, '06260101');
      expect(stock.ranges.single.end, '06260146');
      expect(stock.ranges.single.transferId, 'TRF-D-0881');
    });

    test('sample is capped and the remainder is reported', () async {
      final stock = await repo.stockFor(DemoOrgs.dealer, serialSample: 8);

      expect(stock.serials, hasLength(8));
      expect(stock.serials.first, '06260101');
      expect(stock.remaining, 38);
    });

    test('other dealers hold their own counts, and one holds nothing', () async {
      expect((await repo.stockFor(DemoOrgs.dealerJaiKisan)).total, 28);
      expect((await repo.stockFor(DemoOrgs.dealerAnnapurna)).total, 12);

      final empty = await repo.stockFor(DemoOrgs.dealerEmpty);
      expect(empty.total, 0);
      expect(empty.isEmpty, isTrue);
    });

    test('sold serials never count as stock', () async {
      // 06260014 belongs to the dealer but was sold.
      final check = await repo.checkSerial('06260014', orgId: DemoOrgs.dealer);
      expect(check.verdict, SerialVerdict.alreadySold);

      final stock = await repo.stockFor(DemoOrgs.dealer);
      expect(stock.serials, isNot(contains('06260014')));
    });
  });

  group('checkSerial', () {
    test('serial in the dealer stock is sellable', () async {
      final check = await repo.checkSerial('06260105', orgId: DemoOrgs.dealer);

      expect(check.verdict, SerialVerdict.sellable);
      expect(check.sellable, isTrue);
      expect(check.pump?.modelLabel, isNotNull);
      expect(check.problemMessage, isEmpty);
    });

    test('already-sold serial names the buyer and the date', () async {
      final check = await repo.checkSerial('06260014', orgId: DemoOrgs.dealer);

      expect(check.verdict, SerialVerdict.alreadySold);
      expect(check.sale?.farmerName, 'Ramesh Patil');
      expect(check.problemMessage, contains('Ramesh Patil'));
      expect(check.problemMessage, contains('Jul 12, 2026'));
    });

    test('another dealer stock is not sellable by this dealer', () async {
      // 06260150 belongs to Jai Kisan Traders.
      final check = await repo.checkSerial('06260150', orgId: DemoOrgs.dealer);

      expect(check.verdict, SerialVerdict.notYours);
      expect(check.sellable, isFalse);
      expect(check.problemMessage, contains('not in your stock'));
    });

    test('unknown serial is reported as unknown', () async {
      final check = await repo.checkSerial('99999999', orgId: DemoOrgs.dealer);

      expect(check.verdict, SerialVerdict.unknown);
      expect(check.sellable, isFalse);
    });
  });

  group('recordSale', () {
    Future<void> sell(String serial) => repo.recordSale(
      serial: serial,
      orgId: DemoOrgs.dealer,
      farmerName: 'Test Farmer',
      farmerMobile: '90000 00000',
      warrantyMonths: 12,
      invoicePath: 'invoice.jpg',
    );

    test('writes the sale and takes the serial out of stock', () async {
      final before = await repo.stockFor(DemoOrgs.dealer);

      final sale = await repo.recordSale(
        serial: '06260110',
        orgId: DemoOrgs.dealer,
        farmerName: '  Ramesh Kadam  ',
        farmerMobile: '98765 43210',
        warrantyMonths: 6,
        invoicePath: 'invoice-06260110.jpg',
        invoiceMeta: 'Photo · 1.8 MB',
      );

      expect(sale.serial, '06260110');
      expect(sale.farmerName, 'Ramesh Kadam', reason: 'name should be trimmed');
      expect(sale.warrantyMonths, 6);
      expect(sale.warrantyEnd, addMonths(sale.soldOn, 6));

      final after = await repo.stockFor(DemoOrgs.dealer);
      expect(after.total, before.total - 1);
      expect(after.serials, isNot(contains('06260110')));
    });

    test('the same pump cannot be sold twice', () async {
      await sell('06260111');

      expect(
        () => sell('06260111'),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.kind,
            'kind',
            RepoFailureKind.alreadySold,
          ),
        ),
      );
    });

    test('a dealer cannot sell stock it does not hold', () async {
      expect(
        // Held by Jai Kisan Traders.
        () => sell('06260150'),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.kind,
            'kind',
            RepoFailureKind.notInStock,
          ),
        ),
      );
    });

    test('an unknown serial cannot be sold', () async {
      expect(
        () => sell('99999999'),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.kind,
            'kind',
            RepoFailureKind.notInStock,
          ),
        ),
      );
    });

    test('a recorded sale is visible in the dealer sales list', () async {
      await sell('06260112');

      final sales = await repo.salesFor(DemoOrgs.dealer);
      expect(sales.map((s) => s.serial), contains('06260112'));
      // Newest first: today's sale outranks the seeded July ones.
      expect(sales.first.serial, '06260112');
    });

    test('a recorded sale resolves for warranty lookup', () async {
      await sell('06260113');

      final found = await repo.saleForSerial('06260113');
      expect(found, isNotNull);
      expect(found!.farmerName, 'Test Farmer');
      expect(await repo.saleForSerial('06260114'), isNull);
    });
  });

  group('warranty maths', () {
    test('adds whole months', () {
      expect(addMonths(DateTime(2026, 7, 12), 12), DateTime(2027, 7, 12));
      expect(addMonths(DateTime(2026, 7, 10), 6), DateTime(2027, 1, 10));
      expect(addMonths(DateTime(2026, 7, 3), 3), DateTime(2026, 10, 3));
    });

    test('clamps to the last day when the target month is shorter', () {
      // Aug 31 + 6 months lands in February.
      expect(addMonths(DateTime(2026, 8, 31), 6), DateTime(2027, 2, 28));
      expect(addMonths(DateTime(2027, 8, 31), 6), DateTime(2028, 2, 29));
    });
  });
}
