import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/battle/models/user.dart';
import 'package:chaldea/app/modules/bond/formation_bond.dart';
import 'package:chaldea/app/tools/gamedata_loader.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';

void main() {
  setUpAll(() async {
    await S.load(const Locale('en'));
    await db.initiateForTest(testAppPath: const String.fromEnvironment('APP_PATH'));
    db.gameData = (await GameDataLoader.instance.reload(offline: true, silent: true))!;
  });

  testWidgets('Korean owned card labels are shared by the bond filter', (tester) async {
    await S.load(const Locale('ko'), override: true);
    addTearDown(() => S.load(const Locale('en'), override: true));
    expect(CraftStatus.shownText(2), '보유');
    expect(CmdCodeStatus.shownText(2), '보유');
    await tester.binding.setSurfaceSize(const Size(900, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final option = FormationBondOption(quest: BattleQuestInfo(id: -1, phase: 1, enemyHash: null));
    await tester.pumpWidget(MaterialApp(home: FormationBondPage(option: option)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('개념예장 (보유)'), findsOneWidget);
  });

  test('solver settings belong to the formation option', () {
    final first = User();
    final second = User();
    expect(first.formationBondOption.maxCost, isNull);
    expect(second.formationBondOption.maxCost, isNull);
    expect(first.formationBondOption, isNot(same(second.formationBondOption)));

    first.formationBondOption
      ..maxCost = 120
      ..favoriteSvtOnly = false
      ..favoriteSvtEquipOnly = true
      ..maxCandidateTeams = 60
      ..excludedSvts.add(100100);
    final restored = User.fromJson(first.toJson());
    expect(restored.formationBondOption.maxCost, 120);
    expect(restored.formationBondOption.maxCandidateTeams, 60);
    expect(restored.formationBondOption.favoriteSvtOnly, isFalse);
    expect(restored.formationBondOption.favoriteSvtEquipOnly, isTrue);
    expect(restored.formationBondOption.excludedSvts, {100100});
    expect(second.formationBondOption.maxCost, isNull);
  });

  test('empty support slot survives formation serialization', () {
    final team = BattleTeamSetup();
    team.svts[2].supportType = SupportSvtType.friend;
    final saved = team.toFormationData();
    expect(saved.svts[2]?.supportType, SupportSvtType.friend);
    final restored = BattleTeamFormation.fromJson(saved.toJson());
    expect(restored.svts[2]?.supportType, SupportSvtType.friend);
    expect(restored.svts[2]?.svtId, isNull);
  });

  test('a support outside slot 3 does not make conversions add another one', () {
    final team = BattleTeamSetup();
    team.svts[0].supportType = SupportSvtType.friend;
    expect(team.svts[2].supportType, SupportSvtType.none);

    final saved = team.toFormationData();
    expect(saved.svts[2], isNull);
    final restored = BattleTeamFormation.fromJson(saved.toJson());
    expect(restored.svts[2], isNull);
    final supportPositions = [
      for (int index = 0; index < restored.svts.length; index++)
        if (restored.svts[index]?.supportType.isSupport ?? false) index,
    ];
    expect(supportPositions, [0]);
  });

  test('a team without any support stays support-free', () {
    final saved = BattleTeamSetup().toFormationData();
    expect(saved.svts.every((svt) => svt == null), isTrue);
    final restored = BattleTeamFormation.fromJson(saved.toJson());
    expect(restored.svts.any((svt) => svt?.supportType.isSupport ?? false), isFalse);
  });

  test('battle options still reserve slot 3 for support at creation', () {
    final options = BattleOptions();
    expect(options.formation.svts[2].supportType, SupportSvtType.friend);
    expect(options.copy().formation.svts[2].supportType, SupportSvtType.friend);
  });

  test('formation draft copies a fixed CE independently', () {
    final source = FormationBondOption(
      maxCost: 120,
      excludedSvts: {100100},
      teamFormation: BattleTeamFormation(
        svts: [
          SvtSaveData(equip1: SvtEquipSaveData(id: 9401060)),
          null,
          null,
          null,
          null,
          null,
        ],
      ),
    );
    final draft = FormationBondOption.fromJson(source.toJson());
    expect(draft.teamFormation.svts[0]?.equip1.id, 9401060);
    draft.teamFormation.svts[0]?.equip1.id = 9401061;
    draft.excludedSvts.add(100200);
    expect(source.teamFormation.svts[0]?.equip1.id, 9401060);
    expect(source.excludedSvts, {100100});
  });
}
