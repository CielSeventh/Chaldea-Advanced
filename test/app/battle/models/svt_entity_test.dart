import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/battle/interactions/_delegate.dart';
import 'package:chaldea/app/battle/models/battle.dart';
import 'package:chaldea/app/battle/utils/battle_logger.dart';
import 'package:chaldea/models/models.dart';

import '../../../test_init.dart';

void main() async {
  await initiateForTest();

  final List<PlayerSvtData> okuniWithDoubleCba = [
    PlayerSvtData.id(504900)
      ..tdLv = 3
      ..lv = 90,
    PlayerSvtData.id(503900)..lv = 90,
    PlayerSvtData.id(503900)..lv = 90,
  ];

  test('Test changeNP', () async {
    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, okuniWithDoubleCba, null);
    final okuni = battle.onFieldAllyServants[0]!;

    expect(okuni.np, 0);

    okuni.changeNP(9899);
    expect(okuni.np, 9899);

    okuni.changeNP(1);
    expect(okuni.np, 10000);

    okuni.changeNP(30000);
    expect(okuni.np, 20000);

    okuni.changeNP(-10005);
    expect(okuni.np, 9995);
  });

  test('Test get buff value', () async {
    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, okuniWithDoubleCba, null);
    final okuni = battle.onFieldAllyServants[0]!;

    expect(await okuni.getBuffValue(battle, BuffAction.commandAtk), 1000);

    expect(await okuni.getBuffValue(battle, BuffAction.commandAtk, card: okuni.getNPCard()), 1000);

    // arts
    expect(await okuni.getBuffValue(battle, BuffAction.commandAtk, card: okuni.getCards()[2]), 1040);
    expect(await okuni.hasBuff(battle, BuffAction.avoidance), isFalse);

    await okuni.activateSkill(battle, 0);
    expect(await okuni.getBuffValue(battle, BuffAction.commandAtk, card: okuni.getNPCard()), 1300);
    expect(await okuni.hasBuff(battle, BuffAction.avoidance), isTrue);
  });

  test('Test commandCode CD', () async {
    final List<PlayerSvtData> svts = [
      PlayerSvtData.id(100100)
        ..tdLv = 3
        ..lv = 90
        ..commandCodes = [
          // QAABB
          null,
          db.gameData.commandCodesById[8400840]!, // 鞍馬の申し子, critical dmg 20%
          null,
          db.gameData.commandCodesById[8400460]!, // Mage of Flowers on buster card
          db.gameData.commandCodesById[8400460]!, // Mage of Flowers on buster card
        ],
    ];

    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, svts, null);

    final altria = battle.onFieldAllyServants[0]!;
    expect(altria.np, 0);

    await battle.playerTurn([CombatAction(altria, altria.getCards()[4])]);
    expect(altria.np, 1000);

    await battle.playerTurn([CombatAction(altria, altria.getCards()[4])]);
    expect(altria.np, 1000);

    await battle.playerTurn([CombatAction(altria, altria.getCards()[4]), CombatAction(altria, altria.getCards()[3])]);
    expect(altria.np, 2000);

    await battle.playerTurn([CombatAction(altria, altria.getCards()[4])]);
    expect(altria.np, 3000);

    await battle.playerTurn([CombatAction(altria, altria.getCards()[1]), CombatAction(altria, altria.getCards()[2])]);
  });

  test('Test commandCode Clear', () async {
    final List<PlayerSvtData> svts = [
      PlayerSvtData.id(100100)
        ..tdLv = 3
        ..lv = 90
        ..commandCodes = [
          // QAABB
          null,
          db.gameData.commandCodesById[8400840]!, // 鞍馬の申し子, critical dmg 20%
          null, null, null,
        ],
    ];

    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, svts, null);

    final altria = battle.onFieldAllyServants[0]!;
    final enemy = battle.onFieldEnemies[0]!;
    expect(enemy.hp, 20094);

    await battle.playerTurn([
      CombatAction(altria, altria.getCards()[1]..critical = true),
      CombatAction(altria, altria.getCards()[2]..critical = true),
    ]);
    expect(enemy.hp, 9166);
  });

  test('Test traits', () async {
    final List<PlayerSvtData> melusineAndFeihu = [
      PlayerSvtData.id(304800)
        ..limitCount = 0
        ..lv = 90,
      PlayerSvtData.id(304800)
        ..limitCount = 3
        ..lv = 90,
      PlayerSvtData.id(404900)..lv = 80,
    ];

    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, melusineAndFeihu, null);

    final melusine = battle.onFieldAllyServants[0]!;
    final melusine2 = battle.onFieldAllyServants[1]!;
    final feihu = battle.onFieldAllyServants[2]!;
    expect(melusine.getTraits().contains(Trait.fae.value), true);
    expect(melusine2.getTraits().contains(Trait.fae.value), true);
    expect(melusine.getTraits().contains(Trait.havingAnimalsCharacteristics.value), true);
    expect(melusine2.getTraits().contains(Trait.havingAnimalsCharacteristics.value), true);
    expect(melusine.getTraits().contains(Trait.knightsOfTheRound.value), true);
    expect(melusine2.getTraits().contains(Trait.knightsOfTheRound.value), false);
    expect(feihu.getTraits().contains(301), true);
    expect(feihu.getTraits().contains(300), false);

    await battle.activateSvtSkill(2, 0);
    expect(feihu.getTraits().contains(301), false);
    expect(feihu.getTraits().contains(300), true);
  });

  test('Test skill scripts', () async {
    final List<PlayerSvtData> playerSettings = [
      PlayerSvtData.id(101000)..lv = 80,
      PlayerSvtData.id(504600)
        ..lv = 90
        ..equip1 = getNP100Equip(),
    ];

    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, playerSettings, null);

    expect(battle.canUseSvtSkillIgnoreCoolDown(0, 2), false);
    expect(battle.isSkillSealed(0, 2), false);
    expect(battle.isSkillCondFailed(0, 2), true);

    final eli = battle.onFieldAllyServants[0]!;
    expect(battle.canUseSvtSkillIgnoreCoolDown(0, 2), false);
    expect(battle.isSkillSealed(0, 2), false);
    expect(battle.isSkillCondFailed(0, 2), true);

    eli.np = 100;
    expect(battle.canUseSvtSkillIgnoreCoolDown(0, 2), false);
    expect(battle.isSkillSealed(0, 2), false);
    expect(battle.isSkillCondFailed(0, 2), true);

    eli.np = 10000;
    expect(battle.canUseSvtSkillIgnoreCoolDown(0, 2), true);
    expect(battle.isSkillSealed(0, 2), false);
    expect(battle.isSkillCondFailed(0, 2), false);

    expect(battle.canUseNp(1), true);
    expect(battle.canSelectNp(1), false);

    battle.criticalStars = 20;
    expect(battle.canUseNp(1), true);
    expect(battle.canSelectNp(1), true);
  });

  test('Test act rarity skill script', () async {
    final List<PlayerSvtData> playerSettings = [
      PlayerSvtData.id(201300)..equip1 = SvtEquipData(ce: db.gameData.craftEssencesById[9407100]),
      PlayerSvtData.id(102600)..equip1 = SvtEquipData(ce: db.gameData.craftEssencesById[9407100]),
    ];

    final quest = db.gameData.questPhases[9300040603]!;
    quest.individuality = [...quest.questIndividuality, 94000144];
    quest.phaseIndividuality = null;
    final battle = BattleData();
    await battle.init(quest, playerSettings, null);

    final arash = battle.onFieldAllyServants[0]!;
    final deon = battle.onFieldAllyServants[1]!;

    expect(arash.battleBuff.getAllBuffs().length, 4);
    expect(deon.battleBuff.getAllBuffs().length, 3);
  });

  test('Chen Gong NP', () async {
    final List<PlayerSvtData> playerSettings = [
      PlayerSvtData.id(504400)
        ..lv = 80
        ..equip1 = getNP100Equip(),
      PlayerSvtData.id(2800100)..lv = 90,
    ];

    final battle = BattleData();
    await battle.init(db.gameData.questPhases[9300040603]!, playerSettings, null);

    expect(battle.canUseNp(0), true);

    battle.playerTargetIndex = 1;
    await battle.activateSvtSkill(1, 2);

    await battle.skipWave();

    expect(battle.canUseNp(0), false);
  });

  group('내 편 아이콘', () {
    setUp(() {
      final previous = db.userData;
      db.userData = UserData();
      addTearDown(() => db.userData = previous);
    });

    Future<BattleData> startBattle(PlayerSvtData playerSvt) async {
      final battle = BattleData()..delegate = BattleDelegate();
      battle.delegate?.skillActSelect = (_) async => 1;
      await battle.init(db.gameData.questPhases[9300040603]!, [playerSvt..lv = 80], null);
      return battle;
    }

    PlayerSvtData playerSvtAt(int svtId, int limitCount) {
      return PlayerSvtData.id(svtId)
        ..limitCount = limitCount
        ..updateRankUps();
    }

    test('전투를 시작해도 서번트 목록의 그림을 쓴다', () async {
      final playerSvt = playerSvtAt(304800, 4);
      final svt = playerSvt.svt!;
      final battle = await startBattle(playerSvt);
      final melusine = battle.onFieldAllyServants[0]!;
      expect(svt.customIcon, isNot(svt.ascendIcon(4)));
      expect(melusine.playerIcon, svt.customIcon);

      db.userData.customSvtIcon[svt.collectionNo] = svt.ascendIcon(3);
      expect(melusine.playerIcon, svt.ascendIcon(3));
    });

    test('퀘스트 지원과 도감 번호가 없는 서번트는 단계 그림을 쓴다', () async {
      final support = playerSvtAt(304800, 4)..supportType = SupportSvtType.npc;
      final supportBattle = await startBattle(support);
      expect(supportBattle.onFieldAllyServants[0]!.playerIcon, support.svt!.ascendIcon(4));

      final hyde = playerSvtAt(600710, 4);
      final hydeBattle = await startBattle(hyde);
      expect(hydeBattle.onFieldAllyServants[0]!.playerIcon, hyde.svt!.ascendIcon(4));
    });

    test('멜뤼진이 스킬로 변신하면 단계 그림을 쓰고 되돌리면 목록의 그림을 쓴다', () async {
      db.userData.svtAscensionIcon = 2;
      final playerSvt = playerSvtAt(304800, 0);
      final svt = playerSvt.svt!;
      final battle = await startBattle(playerSvt);
      final before = battle.onFieldAllyServants[0]!.copy();

      await battle.activateSvtSkill(0, 2);
      final melusine = battle.onFieldAllyServants[0]!;
      expect(melusine.limitCount, 3);
      expect(melusine.playerIcon, svt.ascendIcon(3));
      expect(melusine.copy().playerIcon, svt.ascendIcon(3));
      expect(before.playerIcon, svt.customIcon);
      expect(battle.recorder.records.whereType<BattleSkillRecord>().last.activator!.playerIcon, svt.customIcon);

      battle.popSnapshot();
      expect(battle.onFieldAllyServants[0]!.limitCount, 0);
      expect(battle.onFieldAllyServants[0]!.playerIcon, svt.customIcon);
    });

    test('프톨레마이오스가 원래 모습으로 돌아오면 목록의 그림을 쓴다', () async {
      final playerSvt = playerSvtAt(205000, 4);
      final svt = playerSvt.svt!;
      final battle = await startBattle(playerSvt);
      final ptolemaios = battle.onFieldAllyServants[0]!;

      await battle.activateSvtSkill(0, 2);
      expect(ptolemaios.limitCount, 1);
      expect(ptolemaios.playerIcon, svt.ascendIcon(1));

      ptolemaios.skillInfoList[2].chargeTurn = 0;
      await battle.activateSvtSkill(0, 2);
      expect(ptolemaios.limitCount, 3);
      expect(ptolemaios.playerIcon, svt.customIcon);
    });

    test('지킬이 보구로 변신하면 하이드의 그림을 쓴다', () async {
      final playerSvt = playerSvtAt(600700, 4);
      final battle = await startBattle(playerSvt);
      final henry = battle.onFieldAllyServants[0]!;
      expect(henry.playerIcon, playerSvt.svt!.customIcon);

      henry.np = 10000;
      await battle.playerTurn([CombatAction(henry, henry.getNPCard()!)]);
      expect(henry.niceSvt!.id, kHydeSvtId);
      expect(henry.playerIcon, db.gameData.servantsById[kHydeSvtId]!.ascendIcon(henry.limitCount));
      final initiation = battle.recorder.records.whereType<BattleAttacksInitiationRecord>().last;
      expect(initiation.attacks.single.actor.playerIcon, playerSvt.svt!.customIcon);
      expect(battle.recorder.records.whereType<BattleAttackRecord>().first.attacker.playerIcon, henry.playerIcon);
    });

    test('변신을 켜고 시작한 서번트가 등록한 서번트로 바뀌면 목록의 그림을 쓴다', () async {
      final playerSvt = PlayerSvtData.id(505600)..transformVal = true;
      await playerSvt.loadTransformSvt(raiseIfNotFound: true);
      playerSvt.updateRankUps();
      final battle = await startBattle(playerSvt);
      final prelati = battle.onFieldAllyServants[0]!;
      expect(prelati.playerIcon, playerSvt.transformSvt!.ascendIcon(4));

      final skillIndex = prelati.skillInfoList.indexWhere(
        (info) => info.skill!.functions.any((func) => func.funcType == FuncType.transformServant),
      );
      await battle.activateSvtSkill(0, skillIndex);
      expect(prelati.niceSvt!.id, 505600);
      expect(prelati.playerIcon, playerSvt.svt!.customIcon);
    });

    test('단계 그림을 유지하면 변신 전후에 모두 단계 그림을 쓴다', () async {
      final playerSvt = playerSvtAt(205000, 4)..keepStageIcon = true;
      final svt = playerSvt.svt!;
      final battle = await startBattle(playerSvt);
      final ptolemaios = battle.onFieldAllyServants[0]!;
      expect(ptolemaios.playerIcon, svt.ascendIcon(4));
      for (final limitCount in [1, 3]) {
        ptolemaios.skillInfoList[2].chargeTurn = 0;
        await battle.activateSvtSkill(0, 2);
        expect(ptolemaios.limitCount, limitCount);
        expect(ptolemaios.playerIcon, svt.ascendIcon(limitCount));
      }
    });

    test('지정 그림이 달라도 전투 결과는 같다', () async {
      Future<List<int>> fight() async {
        final battle = await startBattle(playerSvtAt(304800, 4));
        final melusine = battle.onFieldAllyServants[0]!..np = 10000;
        await battle.playerTurn([CombatAction(melusine, melusine.getNPCard()!)]);
        final attack = battle.recorder.records.whereType<BattleAttackRecord>().first;
        return [melusine.limitCount, melusine.atk, melusine.maxHp, melusine.np, attack.damage];
      }

      final before = await fight();
      final svt = db.gameData.servantsById[304800]!;
      db.userData.customSvtIcon[svt.collectionNo] = svt.ascendIcon(0);
      expect(await fight(), before);
      expect(before.last, greaterThan(0));
    });
  });
}
