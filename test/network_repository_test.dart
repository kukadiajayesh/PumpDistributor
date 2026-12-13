import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/models/organization.dart';
import 'package:vedarya/models/product_type.dart';
import 'package:vedarya/models/pump.dart';
import 'package:vedarya/models/return_record.dart';
import 'package:vedarya/repositories/in_memory_pump_repository.dart';
import 'package:vedarya/repositories/pump_repository.dart';

/// Covers the rules the whole network depends on: who can see what, who can
/// move stock, and what happens to a warranty when a unit is swapped. The
/// Postgres functions in supabase/schema.sql enforce the same things.
void main() {
  late InMemoryPumpRepository repo;

  setUp(() => repo = InMemoryPumpRepository());

  Matcher failsWith(RepoFailureKind kind) =>
      throwsA(isA<RepositoryException>().having((e) => e.kind, 'kind', kind));

  group('directory', () {
    test('distributors carry dealer and stock counts', () async {
      final list = await repo.directory(OrgRole.distributor);
      final krishna = list.firstWhere((o) => o.id == DemoOrgs.distributor);

      expect(krishna.name, 'Krishna Agri Distributors');
      expect(krishna.dealerCount, 4);
      expect(krishna.stockCount, greaterThan(0));
      // A distributor's sold count aggregates its dealers' sales.
      expect(krishna.soldCount, greaterThan(0));
    });

    test('dealers carry their own stock and sales', () async {
      final list = await repo.directory(OrgRole.dealer);
      final sai = list.firstWhere((o) => o.id == DemoOrgs.dealer);
      final balaji = list.firstWhere((o) => o.id == DemoOrgs.dealerEmpty);

      expect(sai.stockCount, 46);
      expect(sai.soldCount, 6);
      expect(balaji.stockCount, 0, reason: 'backs the empty-stock screen');
    });
  });

  group('metrics', () {
    test('a dealer only counts its own activity', () async {
      final m = await repo.metrics(
        orgId: DemoOrgs.dealer,
        role: OrgRole.dealer,
      );

      expect(m.stockOnHand, 46);
      expect(m.salesThisMonth, 3, reason: 'three sales seeded in this month');
      expect(m.pendingReturns, 2, reason: 'RTN-0042 and RTN-0040');
    });

    test('admin sees the whole network', () async {
      final m = await repo.metrics(orgId: DemoOrgs.admin, role: OrgRole.admin);

      expect(m.distributorCount, 4);
      expect(m.dealerCount, 4);
      expect(m.pendingReturns, 3, reason: 'every dealer escalation');
      expect(m.networkStock, greaterThan(m.stockOnHand));
    });

    test('a distributor sees its dealers but not the whole network', () async {
      final dist = await repo.metrics(
        orgId: DemoOrgs.distributor,
        role: OrgRole.distributor,
      );
      final admin = await repo.metrics(
        orgId: DemoOrgs.admin,
        role: OrgRole.admin,
      );

      expect(dist.networkStock, lessThan(admin.networkStock));
    });

    test(
      'the sales chart returns one column per month, oldest first',
      () async {
        final chart = await repo.salesByMonth(
          orgId: DemoOrgs.admin,
          role: OrgRole.admin,
        );

        expect(chart, hasLength(6));
        expect(chart.last.isCurrent, isTrue);
        expect(chart.where((c) => c.isCurrent), hasLength(1));
        expect(chart.last.value, 6, reason: 'six sales seeded this month');
      },
    );
  });

  group('transfers', () {
    test('a range the sender does not fully hold is rejected', () async {
      expect(
        () => repo.createTransfer(
          fromOrgId: DemoOrgs.dealer,
          toOrgId: DemoOrgs.dealerJaiKisan,
          // 06260101–06260146 is the dealer's; 06260147+ is not.
          serialStart: '06260140',
          serialEnd: '06260150',
        ),
        failsWith(RepoFailureKind.rangeNotOwned),
      );
    });

    test('a range containing a sold serial is rejected', () async {
      expect(
        () => repo.createTransfer(
          fromOrgId: DemoOrgs.distributor,
          toOrgId: DemoOrgs.dealer,
          // 06260014 is sold.
          serialStart: '06260010',
          serialEnd: '06260020',
        ),
        failsWith(RepoFailureKind.rangeNotOwned),
      );
    });

    test(
      'a valid range moves ownership immediately — no confirmation step',
      () async {
        final distBefore = (await repo.stockFor(DemoOrgs.distributor)).total;

        final transfer = await repo.createTransfer(
          fromOrgId: DemoOrgs.distributor,
          toOrgId: DemoOrgs.dealerEmpty,
          serialStart: '06260200',
          serialEnd: '06260209',
        );

        expect(transfer.qty, 10);
        expect(transfer.toOrgId, DemoOrgs.dealerEmpty);
        expect((await repo.stockFor(DemoOrgs.dealerEmpty)).total, 10);
        expect(
          (await repo.stockFor(DemoOrgs.distributor)).total,
          distBefore - 10,
        );

        // And the receiving dealer can sell one of them right away.
        final check = await repo.checkSerial(
          '06260205',
          orgId: DemoOrgs.dealerEmpty,
        );
        expect(check.verdict, SerialVerdict.sellable);
      },
    );
  });

  group('replace under warranty', () {
    test('the warranty follows the farmer onto the new serial', () async {
      final original = (await repo.saleForSerial('06260014'))!;

      final moved = await repo.replaceUnit(
        orgId: DemoOrgs.dealer,
        damagedSerial: '06260014',
        replacementSerial: '06260120',
      );

      expect(moved.serial, '06260120');
      expect(moved.farmerName, original.farmerName);
      expect(
        moved.warrantyEnd,
        original.warrantyEnd,
        reason: 'no new warranty period starts',
      );
      expect(moved.soldOn, original.soldOn);

      // The old serial no longer carries the sale, and the new one does.
      expect(await repo.saleForSerial('06260014'), isNull);
      expect(
        (await repo.saleForSerial('06260120'))!.farmerName,
        original.farmerName,
      );
    });

    test('the swapped-out unit goes straight to the distributor', () async {
      await repo.replaceUnit(
        orgId: DemoOrgs.dealer,
        damagedSerial: '06260014',
        replacementSerial: '06260120',
      );

      final dealerHeld = await repo.damagedHeldBy(DemoOrgs.dealer);
      expect(dealerHeld.map((u) => u.serial), isNot(contains('06260014')));

      final held = await repo.damagedHeldBy(DemoOrgs.distributor);
      expect(held.map((u) => u.serial), contains('06260014'));
      // Its note names the date the replacement carries cover until.
      expect(
        held.firstWhere((u) => u.serial == '06260014').note,
        contains('warranty to'),
      );

      final returns = await repo.returnsFor(
        orgId: DemoOrgs.distributor,
        role: OrgRole.distributor,
      );
      final ret = returns.firstWhere((r) => r.serial == '06260014');
      expect(ret.fromOrgId, DemoOrgs.dealer);
      expect(ret.toOrgId, DemoOrgs.distributor);
    });

    test('the replacement leaves sellable stock', () async {
      final before = (await repo.stockFor(DemoOrgs.dealer)).total;

      await repo.replaceUnit(
        orgId: DemoOrgs.dealer,
        damagedSerial: '06260014',
        replacementSerial: '06260120',
      );

      expect((await repo.stockFor(DemoOrgs.dealer)).total, before - 1);
      final check = await repo.checkSerial('06260120', orgId: DemoOrgs.dealer);
      expect(check.verdict, SerialVerdict.alreadySold);
    });

    test('a dealer cannot replace a unit it did not sell', () async {
      expect(
        // 06260008 was sold by Jai Kisan.
        () => repo.replaceUnit(
          orgId: DemoOrgs.dealer,
          damagedSerial: '06260008',
          replacementSerial: '06260120',
        ),
        failsWith(RepoFailureKind.notInStock),
      );
    });

    test('the replacement must be in the dealer own stock', () async {
      expect(
        () => repo.replaceUnit(
          orgId: DemoOrgs.dealer,
          damagedSerial: '06260014',
          // Held by Jai Kisan.
          replacementSerial: '06260150',
        ),
        failsWith(RepoFailureKind.notInStock),
      );
    });
  });

  group('escalations', () {
    test('a distributor returns a faulty unit to Admin', () async {
      // 06259903 was swapped by Sai Pump Center, so Krishna Agri holds it.
      final created = await repo.returnFaulty(
        orgId: DemoOrgs.distributor,
        serials: ['06259903'],
      );

      expect(created.single.status, ReturnStatus.accepted);
      expect(created.single.toOrgId, DemoOrgs.admin);
      expect(
        (await repo.damagedHeldBy(DemoOrgs.distributor)).map((u) => u.serial),
        isNot(contains('06259903')),
      );
    });

    test('the same unit cannot be returned twice', () async {
      await repo.returnFaulty(
        orgId: DemoOrgs.distributor,
        serials: ['06259903'],
      );
      expect(
        () => repo.returnFaulty(
          orgId: DemoOrgs.distributor,
          serials: ['06259903'],
        ),
        failsWith(RepoFailureKind.notInStock),
      );
    });

    test('a dealer cannot escalate another shop unit', () async {
      expect(
        () => repo.raiseReturn(
          orgId: DemoOrgs.dealer,
          serial: '06259871', // Jai Kisan's
          reason: 'not mine',
        ),
        failsWith(RepoFailureKind.notInStock),
      );
    });

    test('admin accepting resolves it and clears the pending count', () async {
      final before = await repo.metrics(
        orgId: DemoOrgs.admin,
        role: OrgRole.admin,
      );

      final resolved = await repo.resolveReturn('RTN-0042', accept: true);

      expect(resolved.status, ReturnStatus.accepted);
      expect(resolved.isAccepted, isTrue);
      expect(resolved.resolvedAt, isNotNull);

      final after = await repo.metrics(
        orgId: DemoOrgs.admin,
        role: OrgRole.admin,
      );
      expect(after.pendingReturns, before.pendingReturns - 1);
    });

    test('rejecting records the decision without accepting', () async {
      final resolved = await repo.resolveReturn('RTN-0042', accept: false);

      expect(resolved.status, ReturnStatus.rejected);
      expect(resolved.isAccepted, isFalse);
      expect(resolved.isPending, isFalse);
    });
  });

  group('replacements down the chain', () {
    const type = 'V4-1.5-12';

    TransferRangeInput replacementOf(String serial) => TransferRangeInput(
      start: serial,
      end: serial,
      modelCode: type,
      replacement: true,
      replacesModel: type,
    );

    test('a distributor waits for Admin before replacing a dealer unit', () async {
      // Sai Pump Center swaps a unit, so Krishna Agri owes it a replacement,
      // but Admin has sent Krishna Agri none yet.
      await repo.replaceUnit(
        orgId: DemoOrgs.dealer,
        damagedSerial: '06260014',
        replacementSerial: '06260120',
      );
      final owed = await repo.faultyOwed(DemoOrgs.distributor);
      expect(
        owed.where((o) => o.orgId == DemoOrgs.dealer && o.owed > 0),
        isNotEmpty,
      );
      expect(
        (await repo.replacementsReady(DemoOrgs.distributor))
            .where((r) => r.available > 0),
        isEmpty,
      );
      await expectLater(
        repo.createTransferBatch(
          fromOrgId: DemoOrgs.distributor,
          toOrgId: DemoOrgs.dealer,
          ranges: [replacementOf('06260188')],
        ),
        failsWith(RepoFailureKind.rangeNotOwned),
      );

      // The distributor returns a faulty unit, and Admin replaces it.
      await repo.returnFaulty(
        orgId: DemoOrgs.distributor,
        serials: ['06260014'],
      );
      final adminSerial = (await repo.stockFor(DemoOrgs.admin)).serials
          .firstWhere((s) => int.parse(s) % 9 != 0);
      await repo.createTransferBatch(
        fromOrgId: DemoOrgs.admin,
        toOrgId: DemoOrgs.distributor,
        ranges: [replacementOf(adminSerial)],
      );
      final ready = await repo.replacementsReady(DemoOrgs.distributor);
      expect(ready.single.modelCode, type);
      expect(ready.single.available, 1);

      // Now the distributor can pass one on to its dealer, and only one.
      await repo.createTransferBatch(
        fromOrgId: DemoOrgs.distributor,
        toOrgId: DemoOrgs.dealer,
        ranges: [replacementOf('06260188')],
      );
      expect(
        (await repo.replacementsReady(DemoOrgs.distributor)).single.available,
        0,
      );
    });
  });

  group('visibility scoping', () {
    test('a dealer only sees its own escalations', () async {
      final mine = await repo.returnsFor(
        orgId: DemoOrgs.dealer,
        role: OrgRole.dealer,
      );

      expect(mine, isNotEmpty);
      expect(
        mine.every((r) => r.dealerOrgId == DemoOrgs.dealer),
        isTrue,
        reason: 'another shop escalation must not leak through',
      );
    });

    test('a dealer only sees its own sales', () async {
      final mine = await repo.networkSales(
        orgId: DemoOrgs.dealer,
        role: OrgRole.dealer,
      );
      expect(mine.every((s) => s.dealerOrgId == DemoOrgs.dealer), isTrue);
    });

    test(
      'a distributor sees its dealers sales, admin sees everything',
      () async {
        final dist = await repo.networkSales(
          orgId: DemoOrgs.distributor,
          role: OrgRole.distributor,
        );
        final admin = await repo.networkSales(
          orgId: DemoOrgs.admin,
          role: OrgRole.admin,
        );

        expect(dist, isNotEmpty);
        expect(
          dist.length,
          admin.length,
          reason: 'every seeded dealer sits under this one distributor',
        );
        expect(
          dist.map((s) => s.dealerOrgId).toSet().length,
          greaterThan(1),
          reason: 'spans more than one dealer',
        );
      },
    );

    test('notifications are addressed by org or by role', () async {
      final adminFeed = await repo.notificationsFor(
        orgId: DemoOrgs.admin,
        role: OrgRole.admin,
      );
      final dealerFeed = await repo.notificationsFor(
        orgId: DemoOrgs.dealer,
        role: OrgRole.dealer,
      );

      expect(adminFeed, isNotEmpty);
      expect(dealerFeed, isNotEmpty);
      expect(
        adminFeed.map((n) => n.title),
        isNot(contains('Stock received')),
        reason: 'a dealer-addressed notice must not reach admin',
      );
      // Newest first.
      expect(
        adminFeed.first.createdAt.isAfter(adminFeed.last.createdAt),
        isTrue,
      );
    });
  });

  group('serial trace', () {
    test('an unknown serial reports not found', () async {
      final trace = await repo.traceSerial('99999999');
      expect(trace.exists, isFalse);
      expect(trace.steps, isEmpty);
    });

    test('a sold serial traces factory to farmer', () async {
      final trace = await repo.traceSerial('06260014');

      expect(trace.exists, isTrue);
      expect(trace.isSold, isTrue);
      expect(trace.warrantyActive, isTrue);
      expect(trace.soldBy(DemoOrgs.dealer), isTrue);
      expect(trace.soldBy(DemoOrgs.dealerJaiKisan), isFalse);

      final stages = trace.steps.map((s) => s.stage).toList();
      expect(stages.first, 'Manufactured');
      expect(stages, contains('Admin → Distributor'));
      expect(stages.last, 'Sold to farmer');
      expect(trace.coverLabel, contains('12 months'));
    });

    test('an unsold serial traces as far as it has got', () async {
      final trace = await repo.traceSerial('06260130');

      expect(trace.exists, isTrue);
      expect(trace.isSold, isFalse);
      expect(trace.warrantyActive, isFalse);
      expect(
        trace.steps.map((s) => s.stage),
        isNot(contains('Sold to farmer')),
      );
    });

    test('a replaced serial records the swap', () async {
      await repo.replaceUnit(
        orgId: DemoOrgs.dealer,
        damagedSerial: '06260014',
        replacementSerial: '06260120',
      );

      final trace = await repo.traceSerial('06260014');
      expect(
        trace.steps.map((s) => s.stage),
        contains('Replaced under warranty'),
      );
    });
  });

  group('onboarding', () {
    test('admin creates a distributor with a generated id', () async {
      final created = await repo.createOrganization(
        type: OrgRole.distributor,
        name: 'Deccan Pumps',
        place: 'Pune, MH',
        mobile: '90000 12345',
        email: 'owner@deccanpumps.in',
        gst: '27AABCD9999Z1Z9',
      );

      expect(created.org.id, startsWith('DST-'));
      expect(created.org.role, OrgRole.distributor);
      expect(created.org.badgeInitials, 'DP');

      final list = await repo.directory(OrgRole.distributor);
      expect(list.map((o) => o.id), contains(created.org.id));
    });

    test('a distributor creates a dealer underneath itself', () async {
      final created = await repo.createOrganization(
        type: OrgRole.dealer,
        name: 'Shivneri Agro',
        place: 'Junnar',
        mobile: '90000 54321',
        email: 'owner@shivneriagro.in',
      );

      expect(created.org.id, startsWith('DLR-'));
      expect(created.org.parentId, DemoOrgs.distributor);
      expect(
        (await repo.directory(OrgRole.dealer)).map((o) => o.id),
        contains(created.org.id),
      );
    });

    test(
      'the email is stored, normalised, and visible in the directory',
      () async {
        final created = await repo.createOrganization(
          type: OrgRole.dealer,
          name: 'Ganesh Pump Works',
          place: 'Wai',
          mobile: '90000 11223',
          email: '  Owner@GaneshPumpWorks.IN ',
        );

        expect(created.email, 'owner@ganeshpumpworks.in');
        expect(created.org.email, 'owner@ganeshpumpworks.in');

        final row = (await repo.directory(
          OrgRole.dealer,
        )).firstWhere((o) => o.id == created.org.id);
        expect(row.email, 'owner@ganeshpumpworks.in');
      },
    );

    test(
      'an address already in use is refused, and nothing is created',
      () async {
        final before = (await repo.directory(OrgRole.dealer)).length;

        await expectLater(
          repo.createOrganization(
            type: OrgRole.dealer,
            name: 'Copycat Pumps',
            place: 'Sinnar',
            mobile: '90000 99887',
            // Already on DLR-108 in the seed.
            email: 'dealer@saipump.in',
          ),
          throwsA(
            isA<RepositoryException>().having(
              (e) => e.kind,
              'kind',
              RepoFailureKind.emailTaken,
            ),
          ),
        );

        expect((await repo.directory(OrgRole.dealer)).length, before);
      },
    );

    test('the demo backend reports its invite as simulated', () async {
      final created = await repo.createOrganization(
        type: OrgRole.dealer,
        name: 'Tulja Traders',
        place: 'Yeola',
        mobile: '90000 33445',
        email: 'owner@tuljatraders.in',
      );

      // Nothing was actually mailed. The confirmation screen keys off this to
      // avoid claiming a delivery that never happened.
      expect(created.simulated, isTrue);
    });
  });
}
