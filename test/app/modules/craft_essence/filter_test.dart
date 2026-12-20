import 'package:flutter/rendering.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/modules/common/filter_group.dart';
import 'package:chaldea/app/modules/craft_essence/filter.dart';
import 'package:chaldea/app/modules/effect_search/util.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/gamedata/effect.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/language.dart';
import 'package:chaldea/widgets/widget_builders.dart';

const _scrollId = 'ce_list_filter';

Future<void> _open(WidgetTester tester, CraftFilterData data, Language language) async {
  await tester.pumpWidget(const SizedBox());
  ScrollRestoration.reset(_scrollId);
  await db.settings.setLanguage(language);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: CraftFilterPage(filterData: data)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<Finder> _option(WidgetTester tester, FilterGroupData group, Object value) async {
  final option = find.descendant(
    of: find.byWidgetPredicate((w) => w is FilterGroup && w.values == group),
    matching: find.byWidgetPredicate((w) => w is FilterOption && w.value == value),
  );
  await tester.scrollUntilVisible(option, 180, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  return option;
}

Future<void> _labels(WidgetTester tester, CraftFilterData data, bool korean) async {
  Future<void> check(FilterGroupData group, Object value, String expected) async {
    final option = await _option(tester, group, value);
    final label = find.descendant(of: option, matching: find.text(expected));
    expect(label, findsOneWidget, reason: '$value');
    final long =
        value == CEObtain.davinciBondBonus || value == EffectTarget.ptOther || value == SkillEffect.eventDropUp;
    if (korean && long) {
      expect(tester.renderObject<RenderParagraph>(label).didExceedMaxLines, isFalse);
      final bounds = tester.getRect(label);
      expect(tester.getRect(option).intersect(bounds), bounds);
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(group.options, {value});
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(group.options, isEmpty);
    }
  }

  const categories = {
    CEObtain.davinciBondBonus: '다빈치 상점 인연예장',
    CEObtain.permanent: '상시',
    CEObtain.story: '스토리',
    CEObtain.eventReward: '이벤트 보상',
    CEObtain.limited: '한정',
    CEObtain.manaShop: '다빈치 상점',
    CEObtain.bond: '인연',
    CEObtain.valentine: '발렌타인',
    CEObtain.campaign: '캠페인',
    CEObtain.drop: '드랍률 상승',
    CEObtain.regionSpecific: '지역한정',
    CEObtain.unknown: '알수없음',
  };
  for (final entry in categories.entries) {
    await check(data.obtain, entry.key, korean ? entry.value : Transl.ceObtain(entry.key).l);
  }
  await check(data.obtain, CEObtain.exp, Transl.ceObtain(CEObtain.exp).l);
  await check(data.atkType, CraftATKType.none, korean ? '없음' : 'NONE');
  await check(data.atkType, CraftATKType.hp, 'HP');
  await check(data.atkType, CraftATKType.atk, 'ATK');
  await check(data.atkType, CraftATKType.mix, korean ? '혼합' : 'MIX');
  const targets = {
    EffectTarget.ptAll: '아군 전체',
    EffectTarget.ptOne: '단일 아군',
    EffectTarget.ptOther: '자신 제외 모든 아군',
    EffectTarget.enemy: '단일 적군',
    EffectTarget.enemyAll: '적군 전체',
  };
  for (final target in EffectTarget.values) {
    await check(data.effectTarget, target, korean && targets.containsKey(target) ? targets[target]! : target.shownName);
  }
  const cards = {Trait.cardArts: '아츠', Trait.cardBuster: '버스터', Trait.cardQuick: '퀵', Trait.cardExtra: '엑스트라'};
  for (final card in cards.entries) {
    await check(data.targetTrait, card.key.value, korean ? card.value : card.key.name.substring(4));
  }
  const buffs = {Trait.buffPositiveEffect: '이로운 효과', Trait.buffNegativeEffect: '해로운 효과', Trait.buffBurn: '화상'};
  for (final trait in [...buffs.keys, Trait.buffPoison, Trait.buffCurse]) {
    final fallback = Transl.traitName(trait.value).replaceFirst(RegExp(r'^buff\s*'), '');
    await check(data.targetTrait, trait.value, korean ? buffs[trait] ?? fallback : fallback);
  }
  await check(data.isEventEffect, true, S.current.event);
  await check(data.isEventEffect, false, korean ? '비 이벤트' : '${Transl.special.not()} ${S.current.event}');
  await check(data.effectType, SkillEffect.eventDropUp, korean ? '드랍·포인트 획득 증가' : SkillEffect.eventDropUp.lName);
  expect(SkillEffect.upArts.lName, endsWith('*'));
  await check(data.effectType, SkillEffect.upArts, SkillEffect.upArts.lName);
  await check(data.effectType, SkillEffect.subState, korean ? '효과 해제' : SkillEffect.subState.lName);
  await check(data.effectType, SkillEffect.subStateNegative, SkillEffect.subStateNegative.lName);
}

CraftEssence _craft(int id, FuncType type, {bool event = false}) {
  final func = NiceFunction(
    funcId: id,
    funcType: type,
    funcTargetType: FuncTargetType.self,
    svals: [
      DataVals({'EventId': event ? 1 : 0}),
    ],
  );
  return CraftEssence(
    id: id,
    collectionNo: id,
    name: 'CE $id',
    rarity: 4,
    flags: [SvtFlag.svtEquipManaExchange],
    skills: [
      NiceSkill(id: id, functions: [func]),
    ],
  );
}

void main() {
  setUp(() {
    final settings = db.settings;
    final language = Language.current;
    final gameData = db.gameData;
    final offset = ScrollRestoration.get(_scrollId);
    addTearDown(() async {
      ScrollRestoration.reset(_scrollId);
      if (offset != null) ScrollRestoration.set(_scrollId, offset);
      await db.settings.setLanguage(language);
      db.settings = settings;
      db.gameData = gameData;
    });
    db.settings = LocalSettings();
    db.gameData = GameData();
  });

  testWidgets('폭 320에서 번역 자료 없이 한국어 선택지를 표시하고 긴 문구를 선택할 수 있다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final data = CraftFilterData()..region.set(Region.jp);
    await _open(tester, data, Language.ko);
    await _labels(tester, data, true);
  });

  testWidgets('언어를 바꾸고 다시 열면 게임 자료의 우선 언어와 무관하게 한국어 선택지를 적용한다', (tester) async {
    db.gameData.mappingData = MappingData(
      enums: EnumMapping(
        ceObtain: {for (final v in CEObtain.values) v.name: MappingBase(na: 'NA ${v.name}', kr: 'KR ${v.name}')},
        effectType: {'eventDropUp': MappingBase(na: 'Drop Amount', kr: '수량')},
      ),
      trait: {Trait.buffBurn.value: MappingBase(na: 'buff Burn', kr: '연소')},
    );
    final data = CraftFilterData()..region.set(Region.kr);
    db.settings.locale.preferredRegions = [Region.na, Region.kr];
    await _open(tester, data, Language.ko);
    await _labels(tester, data, true);
    db.settings.locale.preferredRegions = [];
    await _open(tester, data, Language.en);
    expect(Transl.ceObtain(CEObtain.drop).l, 'NA drop');
    await _labels(tester, data, false);
    db.settings.locale.preferredRegions = [Region.kr, Region.na];
    await _open(tester, data, Language.en);
    expect(Transl.ceObtain(CEObtain.drop).l, 'KR drop');
    await _labels(tester, data, false);
    await _open(tester, data, Language.ko);
    await _labels(tester, data, true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(builder: (context) => EffectFilterUtil.buildTraitFilter(context, data.targetTrait, () {})),
        ),
      ),
    );
    expect(find.text('Arts'), findsOneWidget);
    expect(find.text('연소'), findsOneWidget);
  });

  testWidgets('드랍률과 드랍량의 선택·해제, 비 이벤트 조합과 초기화 결과가 언어에 따라 달라지지 않는다', (tester) async {
    final cards = [
      _craft(1, FuncType.eventDropRateUp),
      _craft(2, FuncType.eventDropUp, event: true),
      _craft(3, FuncType.dropUp),
      _craft(4, FuncType.subState),
    ];
    final data = CraftFilterData();
    List<int> results() => [
      for (final ce in cards)
        if (CraftFilterPage.filter(data, ce, status: CraftStatus())) ce.id,
    ];
    Future<void> toggle(FilterGroupData group, Object value, bool selected) async {
      await tester.tap(await _option(tester, group, value));
      await tester.pumpAndSettle();
      expect(group.options, selected ? {value} : <Object>{});
    }

    for (final language in [Language.ko, Language.en]) {
      await _open(tester, data, language);
      await toggle(data.obtain, CEObtain.drop, true);
      expect(results(), [1]);
      await toggle(data.obtain, CEObtain.drop, false);
      expect(results(), [1, 2, 3, 4]);
      await toggle(data.effectType, SkillEffect.eventDropUp, true);
      expect(results(), [1, 2, 3]);
      await toggle(data.effectType, SkillEffect.eventDropUp, false);
      expect(results(), [1, 2, 3, 4]);
      await _open(tester, data, language);
      await toggle(data.isEventEffect, false, true);
      await toggle(data.effectType, SkillEffect.eventDropUp, true);
      expect(results(), [1, 3]);
      await tester.tap(find.text(S.current.reset.toUpperCase()));
      await tester.pumpAndSettle();
      expect(data.effectType.options, isEmpty);
      expect(data.isEventEffect.options, isEmpty);
      expect(results(), [1, 2, 3, 4]);
    }
  });
}
