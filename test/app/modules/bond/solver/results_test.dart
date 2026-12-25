import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/battle/models/user.dart';
import 'package:chaldea/app/modules/battle/formation/formation_card.dart';
import 'package:chaldea/app/modules/bond/solver/results.dart';
import 'package:chaldea/app/modules/bond/solver/solver.dart';
import 'package:chaldea/app/tools/gamedata_loader.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/widgets/widgets.dart';

void main() {
  setUpAll(() async {
    await S.load(const Locale('en'));
    await db.initiateForTest(testAppPath: const String.fromEnvironment('APP_PATH'));
    db.gameData = (await GameDataLoader.instance.reload(offline: true, silent: true))!;
  });

  setUp(() {
    final data = db.userData;
    final previous = data.users[data.curUserKey];
    final icon = data.svtAscensionIcon;
    data.users[data.curUserKey] = User();
    data.svtAscensionIcon = -1;
    addTearDown(() {
      data.users[data.curUserKey] = previous;
      data.svtAscensionIcon = icon;
    });
  });

  testWidgets('미등록 서번트의 목록과 상세를 봐도 기록이 생기지 않는다', (tester) async {
    await checkResults(tester, 100100, '-', '-');
  });

  testWidgets('미보유 기록의 인연은 숨기고 육성값을 보정하지 않는다', (tester) async {
    final status = SvtStatus(bond: 5);
    status.cur.skills[0] = 99;
    db.curUser.servants[2] = status;
    await checkResults(tester, 100100, '-', '-');
  });

  testWidgets('보유 인연과 남은 포인트를 표시하고 같은 서번트의 지원 칸은 비운다', (tester) async {
    final svt = db.gameData.servantsById[100100]!;
    final status = SvtStatus(bond: 10, bondValue: svt.bondValueAtLevel(11)! - 12345)..favorite = true;
    status.cur.bondLimit = 11;
    status.cur.skills[0] = 99;
    db.curUser.servants[svt.collectionNo] = status;
    await checkResults(tester, svt.id, '10/11', '12,345');
  });

  testWidgets('프란체스카는 도감 467의 최고 인연을 표시한다', (tester) async {
    final status = SvtStatus(bond: 16)..favorite = true;
    status.cur.bondLimit = 16;
    db.curUser.servants[467] = status;
    await checkResults(tester, kFrancescaSvtId, '16/16', '-');
  });

  testWidgets('성장표가 없으면 남은 포인트를 표시하지 않는다', (tester) async {
    final svt = db.gameData.servantsById[100100]!;
    final growth = svt.bondGrowth;
    svt.bondGrowth = [];
    addTearDown(() => svt.bondGrowth = growth);
    db.curUser.servants[svt.collectionNo] = SvtStatus(bond: 5)..favorite = true;
    await checkResults(tester, svt.id, '5/10', '-');
  });

  testWidgets('다음 단계까지 남은 포인트가 0이면 표시하지 않는다', (tester) async {
    final svt = db.gameData.servantsById[100100]!;
    db.curUser.servants[svt.collectionNo] = SvtStatus(bond: 5, bondValue: svt.bondValueAtLevel(6)!)..favorite = true;
    await checkResults(tester, svt.id, '5/10', '-');
  });

  testWidgets('게임 자료에 없는 서번트는 인연을 표시하지 않는다', (tester) async {
    db.curUser.servants[2] = SvtStatus(bond: 5)..favorite = true;
    await checkResults(tester, 2, '-', '-', extraServant: 100100);
  });
}

void checkResultCard(Servant svt) {
  final iconUrl = svt.collectionNo > 0 ? svt.customIcon : svt.ascendIcon(4);
  final cardIcon = find.descendant(
    of: find.byType(FormationCard),
    matching: find.byWidgetPredicate((widget) => widget is CachedImage && widget.imageUrl == iconUrl),
  );
  expect(cardIcon, findsOneWidget);
  expect(find.text(S.current.ascension_stage_value(4)), findsWidgets);
}

Future<void> checkResults(WidgetTester tester, int id, String level, String next, {int? extraServant}) async {
  final keys = db.curUser.servants.keys.toSet();
  final before = jsonEncode(db.curUser);
  void checkProfile() {
    expect(db.curUser.servants.keys.toSet(), keys);
    expect(jsonEncode(db.curUser), before);
  }

  final ids = [id, id, ?extraServant];
  final team = BondSolvedTeam(extraServant == null ? 1000 : 2000, extraServant == null ? 16 : 32, [
    for (final (p, servantId) in ids.indexed)
      BondSolvedSlot(
        position: p,
        servantId: servantId,
        limitCount: 4,
        equip1: null,
        equip3: null,
        isSupport: p == 1,
        fixedServant: p == 1,
        bond: p != 1 ? 1000 : 0,
        cost: p != 1 ? 16 : 0,
        servantCandidates: const [],
        equip1Candidates: const [],
        equip3Candidates: const [],
      ),
  ]);
  final result = BondSolverResult(
    best: team,
    ties: const [],
    tieGroupCounts: const [],
    provenOptimal: true,
    allTiesCollected: true,
    visitedNodes: 1,
    elapsedMilliseconds: 0,
    maxCost: 100,
    fixedCost: 0,
    servantClassCount: 1,
    ownedCeClassCount: 0,
    placementInvariantCeClassCount: 0,
    receiverProfileCount: 1,
    itemCount: 1,
  );
  final formation = BattleTeamSetup();
  formation.svts[1].supportType = SupportSvtType.friend;
  for (final times in [1, 2]) {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BondSolverResultsTab(
            solved: result,
            formation: formation,
            option: FormationBondOption(),
            teapotTimes: times,
            quest: QuestPhase(bond: 1000),
            runState: BondSolverRunState.completed,
            error: null,
            onCancel: null,
          ),
        ),
      ),
    );
    await tester.pump();
    checkProfile();
    expect(find.text('Lv.$level'), findsOneWidget);
    if (extraServant != null) expect(find.text('Lv.5/10'), findsOneWidget);
    final svt = db.gameData.servantsById[id];
    if (svt != null) checkResultCard(svt);
    expect(find.text('–'), findsNWidgets(extraServant == null ? 5 : 4));
  }
  await tester.tap(find.text('Lv.$level'));
  await tester.pumpAndSettle();
  checkProfile();
  for (final (title, value) in [('${S.current.bond} Lv.', level), ('NEXT', next)]) {
    final row = find.widgetWithText(ListTile, title);
    expect(find.descendant(of: row, matching: find.text(value)), findsOneWidget);
  }
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
  expect(find.text('NEXT'), findsNothing);
  checkProfile();
}
