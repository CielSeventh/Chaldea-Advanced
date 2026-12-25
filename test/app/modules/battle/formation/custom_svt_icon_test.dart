import 'dart:convert';

import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/app.dart';
import 'package:chaldea/app/battle/models/battle.dart';
import 'package:chaldea/app/modules/battle/formation/formation_card.dart';
import 'package:chaldea/app/modules/battle/formation/svt_option_editor.dart';
import 'package:chaldea/app/modules/battle/formation/svt_selector.dart';
import 'package:chaldea/app/modules/battle/simulation/recorder.dart';
import 'package:chaldea/app/modules/battle/simulation/svt_detail.dart';
import 'package:chaldea/app/modules/battle/simulation_preview.dart';
import 'package:chaldea/app/modules/battle/td_damage/model.dart';
import 'package:chaldea/app/modules/bond/formation_bond.dart';
import 'package:chaldea/app/modules/servant/servant_list.dart';
import 'package:chaldea/app/tools/gamedata_loader.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/widgets.dart';

void main() {
  late Servant svt;

  setUpAll(() async {
    await S.load(const Locale('en'));
    await db.initiateForTest(testAppPath: const String.fromEnvironment('APP_PATH'));
    db.gameData = (await GameDataLoader.instance.reload(offline: true, silent: true))!;
    isEasyLoadingAttached = true;
  });

  setUp(() {
    db.userData = UserData();
    db.settings.battleSim = BattleSimSetting();
    svt = db.gameData.servantsById[800100]!;
    svt.status.cur
      ..favorite = true
      ..ascension = 4;
    db.curUser.svtPlanOf(svt.collectionNo).ascension = 3;
    db.userData.customSvtIcon[svt.collectionNo] = svt.bordered(svt.extraAssets.faces.ascension![1]);
  });

  tearDownAll(() {
    isEasyLoadingAttached = false;
    db.userData = UserData();
    db.settings.battleSim = BattleSimSetting();
  });

  Future<void> pumpPage(WidgetTester tester, Widget page, {double height = 3000}) async {
    await tester.binding.setSurfaceSize(Size(900, height));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(router.clearHistory);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.macOS),
        builder: EasyLoading.init(),
        home: page,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Icons that cannot be downloaded keep requesting frames, so pumpAndSettle would never finish.
  Future<void> pumpFrames(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Lets the toast disappear and icon requests, which wait for real file access, finish so that no timer remains.
  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await pumpFrames(tester);
    await tester.pumpWidget(const SizedBox());
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Widget? pushedPage() {
    return (router.pages.last.arguments as RouteConfiguration).child;
  }

  Future<void> pumpSelector(WidgetTester tester, PlayerSvtData playerSvt, {double width = 120}) async {
    final hovered = ValueNotifier<String?>('${playerSvt.hashCode}-svt');
    addTearDown(hovered.dispose);
    await pumpPage(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: StatefulBuilder(
              builder: (context, setState) => ServantSelector(
                playerSvtData: playerSvt,
                questPhase: null,
                onChanged: () => setState(() {}),
                hovered: hovered,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder icon(String? url) {
    return find.byWidgetPredicate((widget) => widget is CachedImage && widget.imageUrl == url);
  }

  String stageText(int limitCount) {
    return S.current.ascension_stage_value(limitCount);
  }

  Finder textOnIcon(String text) {
    return find.byWidgetPredicate((widget) => widget is Text && widget.data == text && widget.style?.shadows != null);
  }

  Finder stageTextOnIcon(int limitCount) => textOnIcon(stageText(limitCount));

  Future<void> pumpEditor(WidgetTester tester, PlayerSvtData playerSvt) async {
    await pumpPage(
      tester,
      ServantOptionEditPage(
        key: UniqueKey(),
        playerSvtData: playerSvt,
        questPhase: null,
        onChange: () {},
        svtFilterData: null,
      ),
      height: 800,
    );
  }

  Finder editorHeader() => find.byType(CustomTile).first;

  Finder headerIcon(String? url) => find.descendant(of: editorHeader(), matching: icon(url));

  Future<void> pumpCard(
    WidgetTester tester,
    List<PlayerSvtData> svts, {
    required bool useCustomSvtIcon,
    double width = 600,
  }) async {
    await pumpPage(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: FormationCard(
              formation: BattleTeamSetup(svts: svts).toFormationData(),
              useCustomSvtIcon: useCustomSvtIcon,
            ),
          ),
        ),
      ),
    );
  }

  Future<ServantOptionEditPage> openEditorFromCard(WidgetTester tester, String? iconUrl) async {
    await tester.tap(icon(iconUrl), warnIfMissed: false);
    await pumpFrames(tester);
    return pushedPage() as ServantOptionEditPage;
  }

  Future<PlayerSvtData> transformedSvt() async {
    final playerSvt = PlayerSvtData.id(505600)..transformVal = true;
    await playerSvt.loadTransformSvt(raiseIfNotFound: true);
    playerSvt.updateRankUps();
    db.userData.customSvtIcon[playerSvt.svt!.collectionNo] = playerSvt.svt!.ascendIcon(0);
    return playerSvt;
  }

  testWidgets('지정한 아이콘은 그대로 두고 전투 단계만 바뀐다', (tester) async {
    final customIcon = db.userData.customSvtIcon[svt.collectionNo];
    expect(customIcon, isNot(svt.ascendIcon(4)));
    for (final limitCount in [4, 3, 0]) {
      final playerSvt = PlayerSvtData.svt(svt)..limitCount = limitCount;
      await pumpSelector(tester, playerSvt);
      expect(icon(customIcon), findsOneWidget);
      expect(stageTextOnIcon(limitCount), findsOneWidget);
    }
    final playerSvt = PlayerSvtData.svt(svt)..limitCount = 800140;
    await pumpSelector(tester, playerSvt);
    expect(icon(customIcon), findsOneWidget);
    expect(textOnIcon(svt.getCostume(800140)!.lName.l.setMaxLines(1)), findsOneWidget);
    await finish(tester);
  });

  testWidgets('새로 고르면 현재 재림 단계로 시작하고 아이콘은 지정한 그림이다', (tester) async {
    final playerSvt = PlayerSvtData.base();
    await pumpSelector(tester, playerSvt);
    tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.people)).onPressed!();
    (pushedPage() as ServantListPage).onSelected!(svt);
    await tester.pump();
    expect(playerSvt.limitCount, 4);
    await pumpSelector(tester, playerSvt);
    expect(icon(db.userData.customSvtIcon[svt.collectionNo]), findsOneWidget);
    expect(stageTextOnIcon(4), findsOneWidget);
    await finish(tester);
  });

  testWidgets('추가 설정 배지는 지원 표시와 줄이 맞고 글자에 겹치지 않는다', (tester) async {
    await S.load(const Locale('ko'), override: true);
    addTearDown(() => S.load(const Locale('en'), override: true));
    final badgeCenters = <double, double>{};
    for (final supportType in [SupportSvtType.none, SupportSvtType.friend]) {
      final playerSvt = PlayerSvtData.svt(svt)
        ..limitCount = 4
        ..supportType = supportType
        ..classBoardData.classBoardSquares = [1];

      void checkBadge(double size) {
        final badge = tester.getRect(icon(AssetURL.i.buffIcon(302)));
        expect(badge.size, Size(size, size));
        expect(badge.center.dx, badgeCenters.putIfAbsent(size, () => badge.center.dx));
        expect(badge.overlaps(tester.getRect(stageTextOnIcon(4))), isFalse);
        expect(badge.overlaps(tester.getRect(find.textContaining('Lv.').first)), isFalse);
        if (supportType.isSupport) {
          // The support image is transparent at the bottom, so only its lower edge may touch the badge.
          final support = tester.getRect(icon(AssetURL.i.items(12)));
          expect(badge.center.dx, support.center.dx);
          expect(badge.center.dy, greaterThan(support.bottom));
        }
      }

      await pumpSelector(tester, playerSvt);
      checkBadge(20);
      await pumpCard(tester, [playerSvt], useCustomSvtIcon: true);
      checkBadge(18);
    }
    await finish(tester);
  });

  testWidgets('좁은 칸에서는 단계 글자와 표시가 아이콘과 함께 줄고 겹치지 않는다', (tester) async {
    await S.load(const Locale('ko'), override: true);
    addTearDown(() => S.load(const Locale('en'), override: true));

    List<double> checkOverlays(SupportSvtType supportType) {
      final svtIcon = tester.getRect(icon(svt.customIcon));
      final stage = tester.getRect(stageTextOnIcon(4));
      final badge = tester.getRect(icon(AssetURL.i.buffIcon(302)));
      final level = tester.getRect(find.textContaining('Lv.').first);
      // Letters of the test font are wider than real ones.
      expect(badge.deflate(1).overlaps(stage), isFalse);
      expect(badge.overlaps(level), isFalse);
      expect(stage.overlaps(level), isFalse);
      final overlays = [stage, badge];
      if (supportType.isSupport) overlays.add(tester.getRect(icon(AssetURL.i.items(12))));
      return [
        for (final rect in overlays) ...[
          rect.width / svtIcon.width,
          (rect.left - svtIcon.left) / svtIcon.width,
          (rect.top - svtIcon.top) / svtIcon.height,
        ],
      ];
    }

    void expectSameRatios(List<double> actual, List<double> expected) {
      expect(actual, hasLength(expected.length));
      for (int index = 0; index < expected.length; index++) {
        expect(actual[index], closeTo(expected[index], 0.001));
      }
    }

    for (final supportType in [SupportSvtType.none, SupportSvtType.friend]) {
      final playerSvt = PlayerSvtData.svt(svt)
        ..limitCount = 4
        ..supportType = supportType
        ..classBoardData.classBoardSquares = [1];

      await pumpSelector(tester, playerSvt);
      final slotRatios = checkOverlays(supportType);
      for (final width in [50.0, 60.0]) {
        await pumpSelector(tester, playerSvt, width: width);
        expect(tester.getRect(icon(svt.customIcon)).width, lessThan(width));
        expectSameRatios(checkOverlays(supportType), slotRatios);
      }

      // Team cards show larger level text, so their overlays shrink later than the icon.
      double stageHeight() => tester.getRect(stageTextOnIcon(4)).height;
      await pumpCard(tester, [playerSvt], useCustomSvtIcon: true);
      checkOverlays(supportType);
      final fullHeight = stageHeight();
      await pumpCard(tester, [playerSvt], useCustomSvtIcon: true, width: 480);
      checkOverlays(supportType);
      expect(tester.getRect(icon(svt.customIcon)).width, inExclusiveRange(64, 78));
      expect(stageHeight(), fullHeight);
      await pumpCard(tester, [playerSvt], useCustomSvtIcon: true, width: 360);
      final cardRatios = checkOverlays(supportType);
      final iconWidth = tester.getRect(icon(svt.customIcon)).width;
      expect(iconWidth, lessThan(64));
      expect(stageHeight(), closeTo(fullHeight * iconWidth / 64, 0.001));
      await pumpCard(tester, [playerSvt], useCustomSvtIcon: true, width: 320);
      expectSameRatios(checkOverlays(supportType), cardRatios);
    }
    await finish(tester);
  });

  testWidgets('지정한 아이콘이 없으면 공통 설정의 그림을 쓴다', (tester) async {
    db.userData.customSvtIcon.clear();
    svt.status.cur.ascension = 2;
    final playerSvt = PlayerSvtData.svt(svt)..limitCount = 4;
    final icons = <String?>{};
    for (final (ascensionIcon, preferAprilFoolIcon) in [(1, false), (3, false), (-1, false), (1, true)]) {
      db.userData.svtAscensionIcon = ascensionIcon;
      db.userData.preferAprilFoolIcon = preferAprilFoolIcon;
      icons.add(svt.customIcon);
      expect(svt.customIcon, isNot(svt.ascendIcon(4)));
      await pumpSelector(tester, playerSvt);
      expect(icon(svt.customIcon), findsOneWidget);
      expect(stageTextOnIcon(4), findsOneWidget);
    }
    expect(icons, hasLength(4));
    await finish(tester);
  });

  testWidgets('공통 설정이 계획이어도 육성 기록이 생기지 않는다', (tester) async {
    db.userData.customSvtIcon.clear();
    db.userData.svtAscensionIcon = -1;
    db.curUser.servants.clear();
    final playerSvt = PlayerSvtData.svt(svt)..limitCount = 4;
    await pumpSelector(tester, playerSvt);
    expect(icon(svt.bordered(svt.icon)), findsOneWidget);
    await pumpEditor(tester, playerSvt);
    await pumpCard(tester, [playerSvt], useCustomSvtIcon: true);
    expect(icon(svt.bordered(svt.icon)), findsOneWidget);
    expect(db.curUser.servants, isEmpty);
    await finish(tester);
  });

  testWidgets('설정 창에서 단계를 바꾸면 머리글 아이콘은 그대로이고 단계만 바뀐다', (tester) async {
    final playerSvt = PlayerSvtData.svt(svt)..limitCount = 4;
    await pumpEditor(tester, playerSvt);
    expect(headerIcon(svt.customIcon), findsOneWidget);

    await tester.tap(find.descendant(of: editorHeader(), matching: find.text(stageText(4))));
    await pumpFrames(tester);
    final dialog = find.byType(SimpleDialog);
    for (final limitCount in [0, 2, 3, 4]) {
      final tile = find.descendant(
        of: dialog,
        matching: find.widgetWithText(ListTile, '${S.current.ascension_stage} $limitCount'),
      );
      expect(find.descendant(of: tile, matching: icon(svt.ascendIcon(limitCount))), findsOneWidget);
    }
    await tester.tap(find.text('${S.current.ascension_stage} 2'));
    await pumpFrames(tester);
    expect(playerSvt.limitCount, 2);
    expect(headerIcon(svt.customIcon), findsOneWidget);
    expect(find.descendant(of: editorHeader(), matching: find.text(stageText(2))), findsOneWidget);
    await finish(tester);
  });

  testWidgets('퀘스트 지원 서번트는 퀘스트가 정한 그림을 쓴다', (tester) async {
    final playerSvt = PlayerSvtData.svt(svt)
      ..limitCount = 4
      ..supportType = SupportSvtType.npc;
    await pumpSelector(tester, playerSvt);
    expect(icon(svt.ascendIcon(4)), findsOneWidget);
    await pumpEditor(tester, playerSvt);
    expect(headerIcon(svt.ascendIcon(4)), findsOneWidget);
    await finish(tester);
  });

  testWidgets('변신한 서번트는 변신 후 그림을 쓴다', (tester) async {
    final playerSvt = await transformedSvt();
    final transformIcon = playerSvt.transformSvt!.ascendIcon(4);
    await pumpSelector(tester, playerSvt);
    expect(icon(transformIcon), findsOneWidget);
    expect(icon(playerSvt.svt!.customIcon), findsNothing);
    await pumpEditor(tester, playerSvt);
    expect(headerIcon(transformIcon), findsOneWidget);
    await finish(tester);
  });

  test('한국어에서는 단계를 재림 횟수로 적고 영의는 이름으로 적는다', () async {
    await S.load(const Locale('ko'), override: true);
    addTearDown(() => S.load(const Locale('en'), override: true));
    expect(svt.getStageText(4), '4재림');
    expect(svt.getStageText(0), '0재림');
    expect(svt.getStageText(800140), svt.getCostume(800140)!.lName.l);
  });

  testWidgets('인자를 켠 팀 카드는 목록의 그림과 단계 글자를 보여 준다', (tester) async {
    final friend = PlayerSvtData.svt(svt)
      ..limitCount = 3
      ..supportType = SupportSvtType.friend;
    await pumpCard(tester, [PlayerSvtData.svt(svt)..limitCount = 4, friend], useCustomSvtIcon: true);
    expect(icon(svt.customIcon), findsNWidgets(2));
    expect(find.textContaining(S.current.ascension_stage_short), findsNWidgets(4));
    expect(stageTextOnIcon(4), findsOneWidget);
    expect(stageTextOnIcon(3), findsOneWidget);
    expect(tester.getTopLeft(stageTextOnIcon(4)).dy, lessThan(tester.getCenter(icon(svt.customIcon).first).dy));

    await pumpCard(tester, [PlayerSvtData.svt(svt)..limitCount = 4], useCustomSvtIcon: true);
    final page = await openEditorFromCard(tester, svt.customIcon);
    expect(page.playerSvtData.limitCount, 4);
    await pumpEditor(tester, page.playerSvtData);
    expect(headerIcon(svt.customIcon), findsOneWidget);
    await finish(tester);
  });

  testWidgets('인자를 켠 팀 카드도 변신한 서번트는 단계 그림을 쓴다', (tester) async {
    final playerSvt = await transformedSvt();
    await pumpCard(tester, [playerSvt], useCustomSvtIcon: true);
    final transformIcon = playerSvt.transformSvt!.ascendIcon(4);
    expect(icon(transformIcon), findsOneWidget);
    final page = await openEditorFromCard(tester, transformIcon);
    await pumpEditor(tester, page.playerSvtData);
    expect(headerIcon(transformIcon), findsOneWidget);
    await finish(tester);
  });

  testWidgets('인자를 끈 팀 카드는 단계 그림만 보여 준다', (tester) async {
    await pumpCard(tester, [PlayerSvtData.svt(svt)..limitCount = 4], useCustomSvtIcon: false);
    expect(icon(svt.ascendIcon(4)), findsOneWidget);
    expect(find.text(stageText(4)), findsNothing);
    final page = await openEditorFromCard(tester, svt.ascendIcon(4));
    await pumpEditor(tester, page.playerSvtData);
    expect(headerIcon(svt.ascendIcon(4)), findsOneWidget);
    await finish(tester);
  });

  testWidgets('긴 영의 이름은 좁은 카드에서 한 줄로 줄고 레벨 글자의 크기는 그대로다', (tester) async {
    final costume = svt.getCostume(800140)!;
    final playerSvt = PlayerSvtData.svt(svt)
      ..limitCount = 800140
      ..supportType = SupportSvtType.friend
      ..grandSvt = true;
    final svts = List.generate(6, (_) => playerSvt.copy());

    Rect levelRect() => tester.getRect(find.textContaining('Lv.').first);
    await pumpCard(tester, svts, useCustomSvtIcon: false, width: 320);
    final before = levelRect();
    await pumpCard(tester, svts, useCustomSvtIcon: true, width: 320);
    expect(levelRect(), before);
    expect(tester.takeException(), isNull);

    final stage = textOnIcon(costume.lName.l.setMaxLines(1)).first;
    final cardIcon = tester.getRect(icon(svt.customIcon).first);
    expect(tester.widget<Text>(stage).maxLines, 1);
    expect(tester.getRect(stage).width, lessThanOrEqualTo(cardIcon.width));
    expect(tester.getRect(stage).height, lessThan(cardIcon.height / 2));
    await finish(tester);
  });

  test('아이콘을 바꿔도 전투 단계와 저장 내용은 바뀌지 않는다', () async {
    final playerSvt = PlayerSvtData.base()..onSelectServant(svt, source: PreferPlayerSvtDataSource.current);
    final before = jsonEncode(playerSvt.toStoredData());
    db.userData.customSvtIcon[svt.collectionNo] = svt.ascendIcon(3);
    playerSvt.onSelectServant(svt, source: PreferPlayerSvtDataSource.current);
    expect(playerSvt.limitCount, 4);
    expect(jsonEncode(playerSvt.toStoredData()), before);

    playerSvt.limitCount = 0;
    final savedData = SvtSaveData.fromJson(jsonDecode(jsonEncode(playerSvt.toStoredData())));
    final restored = await PlayerSvtData.fromStoredData(savedData);
    expect(restored.limitCount, 0);
  });

  testWidgets('전투 시뮬레이터는 목록의 그림에 단계 글자를 겹치고 이름 아래에는 넣지 않는다', (tester) async {
    await pumpPage(tester, const SimulationPreview());
    final selectors = find.byType(ServantSelector);
    expect(selectors, findsNWidgets(6));
    final slot = tester.widget<ServantSelector>(selectors.first);
    slot.playerSvtData.onSelectServant(svt, source: PreferPlayerSvtDataSource.current);
    slot.onChanged();
    await tester.pump();
    expect(find.descendant(of: selectors.first, matching: icon(svt.customIcon)), findsOneWidget);
    expect(stageTextOnIcon(4), findsOneWidget);
    // The outline draws the text twice.
    expect(find.descendant(of: selectors.first, matching: find.text(stageText(4))), findsNWidgets(2));
    await finish(tester);
  });

  testWidgets('인연 편성은 목록의 그림에 단계 글자를 겹치고 이름 아래에는 넣지 않는다', (tester) async {
    final option = FormationBondOption(quest: BattleQuestInfo(id: -1, phase: 1, enemyHash: null));
    await pumpPage(tester, FormationBondPage(option: option));
    final selectors = find.byType(ServantSelector);
    expect(selectors, findsNWidgets(6));
    expect(find.textContaining(S.current.ascension_stage_short), findsNothing);
    final slot = tester.widget<ServantSelector>(selectors.first);
    slot.playerSvtData.onSelectServant(svt, source: PreferPlayerSvtDataSource.current);
    slot.onChanged();
    await tester.pump();
    expect(find.descendant(of: selectors.first, matching: icon(svt.customIcon)), findsOneWidget);
    expect(stageTextOnIcon(4), findsOneWidget);
    // The outline draws the text twice.
    expect(find.descendant(of: selectors.first, matching: find.text(stageText(4))), findsNWidgets(2));
    await finish(tester);
  });

  testWidgets('전투 화면에서 내 편은 목록의 그림을 쓰고 적은 원래 그림을 쓴다', (tester) async {
    final ally = await BattleServantData.fromPlayerSvtData(
      PlayerSvtData.svt(svt)
        ..limitCount = 4
        ..lv = 80,
      1,
      isUseGrandBoard: false,
    );
    final enemyData = db.gameData.questPhases[9300040603]!.stages.first.enemies.first;
    final enemy = BattleServantData.fromEnemy(enemyData, 2, null, niceSvt: svt);
    for (final (battleSvt, iconUrl) in [(ally, svt.customIcon), (enemy, enemyData.icon)]) {
      await pumpPage(
        tester,
        Scaffold(
          body: Column(
            children: [
              BattleSvtAvatar(svt: battleSvt, size: 72, showHpBar: false),
              Builder(builder: (context) => battleSvt.iconBuilder(context: context, width: 48)),
            ],
          ),
        ),
      );
      expect(icon(iconUrl), findsNWidgets(2));
    }

    await pumpPage(tester, BattleSvtDetail(key: UniqueKey(), svt: ally, battleData: null));
    expect(icon(svt.customIcon), findsOneWidget);
    expect(icon(GameCardMixin.unBordered(svt.customIcon)), findsOneWidget);
    db.userData.customSvtIcon[svt.collectionNo] = svt.ascendIcon(3);
    await pumpPage(tester, BattleSvtDetail(key: UniqueKey(), svt: enemy, battleData: null));
    expect(icon(svt.ascendIcon(enemy.limitCount)), findsOneWidget);
    expect(icon(enemyData.icon), findsOneWidget);
    expect(icon(svt.customIcon), findsNothing);
    await finish(tester);
  });

  test('피해 계산기에서 만든 자료는 단계 그림을 유지한다', () async {
    final data = TdDmgSolver().getSvtData(svt, 1)!;
    expect(data.keepStageIcon, isTrue);
    expect(data.displayIcon, svt.ascendIcon(1));
    final battleSvt = await BattleServantData.fromPlayerSvtData(data, 1, isUseGrandBoard: false);
    expect(battleSvt.playerIcon, svt.ascendIcon(1));
  });
}
