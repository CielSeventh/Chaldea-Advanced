import 'dart:convert';

import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/app.dart';
import 'package:chaldea/app/battle/models/battle.dart';
import 'package:chaldea/app/modules/battle/formation/svt_selector.dart';
import 'package:chaldea/app/modules/battle/simulation_preview.dart';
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

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(900, 3000));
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

  Future<void> pumpSelector(WidgetTester tester, PlayerSvtData playerSvt, {bool useCustomSvtIcon = true}) async {
    final hovered = ValueNotifier<String?>('${playerSvt.hashCode}-svt');
    addTearDown(hovered.dispose);
    await pumpPage(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 120,
            child: StatefulBuilder(
              builder: (context, setState) => ServantSelector(
                playerSvtData: playerSvt,
                questPhase: null,
                onChanged: () => setState(() {}),
                hovered: hovered,
                useCustomSvtIcon: useCustomSvtIcon,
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
    return '${S.current.ascension_stage_short} $limitCount';
  }

  testWidgets('지정한 아이콘은 그대로 두고 전투 단계만 바뀐다', (tester) async {
    final customIcon = db.userData.customSvtIcon[svt.collectionNo];
    expect(customIcon, isNot(svt.ascendIcon(4)));
    for (final limitCount in [4, 3, 0]) {
      final playerSvt = PlayerSvtData.svt(svt)..limitCount = limitCount;
      await pumpSelector(tester, playerSvt);
      expect(icon(customIcon), findsOneWidget);
      expect(find.text(stageText(limitCount)), findsOneWidget);
    }
    final playerSvt = PlayerSvtData.svt(svt)..limitCount = 800140;
    await pumpSelector(tester, playerSvt);
    expect(icon(customIcon), findsOneWidget);
    expect(find.text(svt.getCostume(800140)!.lName.l), findsOneWidget);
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
    expect(find.text(stageText(4)), findsOneWidget);
    await finish(tester);
  });

  testWidgets('지정한 아이콘이 없으면 전투 단계의 그림을 쓴다', (tester) async {
    db.userData.customSvtIcon.clear();
    await pumpSelector(tester, PlayerSvtData.svt(svt)..limitCount = 4);
    expect(icon(svt.ascendIcon(4)), findsOneWidget);
    expect(find.text(stageText(4)), findsOneWidget);
    await finish(tester);
  });

  testWidgets('퀘스트 지원 서번트는 퀘스트가 정한 그림을 쓴다', (tester) async {
    final playerSvt = PlayerSvtData.svt(svt)
      ..limitCount = 4
      ..supportType = SupportSvtType.npc;
    await pumpSelector(tester, playerSvt);
    expect(icon(svt.ascendIcon(4)), findsOneWidget);
    await finish(tester);
  });

  testWidgets('변신한 서번트는 변신 후 그림을 쓴다', (tester) async {
    final baseSvt = db.gameData.servantsById.values.firstWhere((e) {
      return e.collectionNo > 0 && e.script?.transformInfo?.saveTransformSvt != null;
    });
    final transformSvt = baseSvt.script!.transformInfo!.saveTransformSvt!;
    final customIcon = baseSvt.bordered(baseSvt.extraAssets.faces.ascension!.values.first);
    db.userData.customSvtIcon[baseSvt.collectionNo] = customIcon;
    final playerSvt = PlayerSvtData.svt(baseSvt)
      ..limitCount = 4
      ..transformSvt = transformSvt
      ..transformVal = true;
    await pumpSelector(tester, playerSvt);
    expect(icon(transformSvt.ascendIcon(4)), findsOneWidget);
    expect(icon(customIcon), findsNothing);
    await finish(tester);
  });

  testWidgets('인자를 끄면 전투 단계의 그림만 나온다', (tester) async {
    await pumpSelector(tester, PlayerSvtData.svt(svt)..limitCount = 4, useCustomSvtIcon: false);
    expect(icon(svt.ascendIcon(4)), findsOneWidget);
    expect(find.text(stageText(4)), findsNothing);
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

  testWidgets('전투 시뮬레이터의 모든 칸에서 켜진다', (tester) async {
    await pumpPage(tester, const SimulationPreview());
    final selectors = tester.widgetList<ServantSelector>(find.byType(ServantSelector));
    expect(selectors, hasLength(6));
    expect(selectors.every((selector) => selector.useCustomSvtIcon), isTrue);
    await finish(tester);
  });

  testWidgets('인연 편성에서는 꺼져 있다', (tester) async {
    final option = FormationBondOption(quest: BattleQuestInfo(id: -1, phase: 1, enemyHash: null));
    await pumpPage(tester, FormationBondPage(option: option));
    final selectors = tester.widgetList<ServantSelector>(find.byType(ServantSelector));
    expect(selectors, hasLength(6));
    expect(selectors.any((selector) => selector.useCustomSvtIcon), isFalse);
    await finish(tester);
  });
}
