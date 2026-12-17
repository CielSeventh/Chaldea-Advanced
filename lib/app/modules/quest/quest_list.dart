import 'dart:async';

import 'package:chaldea/app/modules/quest/quest.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/gamedata/mst_data.dart' show MasterDataManager;
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/app_info.dart';
import 'package:chaldea/packages/language.dart';
import 'package:chaldea/packages/query.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/widgets.dart';

import '../../app.dart';
import '../common/filter_group.dart';
import '../common/filter_page_base.dart';
import '../mc/mc_quest.dart';
import '../servant/filter.dart';
import 'timeline_filter.dart';

enum QuestListMode { none, servant, searchOnly }

class QuestListPage extends StatefulWidget {
  final List<Quest> quests;
  final List<int> ids;
  final String? title;
  final bool needSort;
  final NiceWar? war;
  final bool? groupByWar;
  final MasterDataManager? mstData;
  final void Function(int questId, Quest? quest)? onSelected;
  final QuestListMode mode;

  const QuestListPage({
    super.key,
    this.quests = const [],
    this.title,
    this.needSort = true,
    this.war,
    this.groupByWar,
    this.mstData,
    this.onSelected,
    this.mode = QuestListMode.none,
  }) : ids = const [];

  const QuestListPage.ids({
    super.key,
    this.ids = const [],
    this.title,
    this.needSort = true,
    this.war,
    this.groupByWar,
    this.mstData,
    this.onSelected,
    this.mode = QuestListMode.none,
  }) : quests = const [];

  @override
  State<QuestListPage> createState() => _QuestListPageState();
}

class _QuestListPageState extends State<QuestListPage> {
  late MasterDataManager? mstData = widget.mstData;

  Set<int> allMapIds = {};
  int _selectedMapId = 0;

  final Map<int, List<Servant>> _questServants = {};
  final SvtFilterData _svtFilterData = SvtFilterData();
  final FilterGroupData<TimelineUpgradeType> _upgradeType = FilterGroupData<TimelineUpgradeType>();
  final TextEditingController _searchEditingController = TextEditingController();
  final Query _query = Query();
  bool _showSearchBar = false;

  @override
  void initState() {
    super.initState();
    if (widget.mode == QuestListMode.servant) {
      for (final svt in db.gameData.servantsNoDup.values) {
        for (final questId in svt.relateQuestIds) {
          _questServants.putIfAbsent(questId, () => []).add(svt);
        }
      }
    }
    for (final quest in widget.quests) {
      allMapIds.add(quest.mapId);
    }
    for (final questId in widget.ids) {
      final quest = db.gameData.quests[questId];
      if (quest != null) {
        allMapIds.add(quest.mapId);
      }
    }
    allMapIds.remove(0);
  }

  @override
  void dispose() {
    _searchEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allQuestsMap = Map.of(db.gameData.quests);
    for (final q in widget.quests) {
      // override
      allQuestsMap[q.id] = q;
    }
    final questIds = widget.quests.isEmpty ? widget.ids.toList() : widget.quests.map((e) => e.id).toList();

    if (_selectedMapId != 0) {
      questIds.removeWhere((questId) {
        final quest = allQuestsMap[questId];
        return quest != null && quest.mapId != _selectedMapId;
      });
    }

    if (widget.mode != QuestListMode.none) {
      _removeHiddenQuestIds(questIds, allQuestsMap);
    }

    if (widget.needSort) {
      if (const [WarId.rankup, WarId.interlude].contains(widget.war?.id)) {
        questIds.sortByList((questId) {
          final quest = db.gameData.quests[questId];
          return <int>[quest?.openedAt ?? 0, questId];
        }, reversed: true);
      } else {
        questIds.sort(Quest.compareId);
      }
    }

    final hasSpot = questIds.any((q) => allQuestsMap[q]?.spot?.shownImage != null);

    Widget buildQuest(int questId) {
      final quest = allQuestsMap[questId];
      final onSelected = widget.onSelected;
      final VoidCallback? onLongPress = onSelected == null
          ? null
          : () {
              Navigator.pop(context, questId);
              onSelected(questId, quest);
            };

      final spot = db.gameData.spots[quest?.spotId];

      Servant? owner = quest != null && (quest.type == QuestType.friendship || quest.warId == WarId.rankup)
          ? db.gameData.servantsById.values.firstWhereOrNull((svt) => svt.relateQuestIds.contains(quest.id))
          : null;

      String? spotImage = spot?.shownImage;
      if (hasSpot) {
        spotImage ??=
            'https://static.atlasacademy.io/file/aa-fgo-extract-jp/Battle/Common/CommonUIAtlas/img_arrow_under.png';
      }
      final leading = spotImage == null ? null : db.getIconImage(spotImage, width: 56);
      List<String> userQuestInfo = [];
      final userQuest = mstData?.userQuest[questId];
      if (mstData != null) {
        bool hasSvt = mstData!.userSvtCollection[owner?.id]?.isGet == true;
        if (userQuest != null) {
          userQuestInfo.add(userQuest.getText());
        } else if (hasSvt) {
          userQuestInfo.add('❤');
        }
        if (AppInfo.isDebugOn) {
          userQuestInfo.add('$questId  ${quest?.openedAt.sec2date().toCustomString(second: false)}');
        }
      }

      if (quest == null) {
        return ListTile(
          leading: leading,
          // minLeadingWidth: 16,
          title: Text('Quest $questId', textScaler: const TextScaler.linear(0.85)),
          subtitle: userQuestInfo.isEmpty ? null : Text(userQuestInfo.join('\n')),
          contentPadding: leading == null ? null : const EdgeInsetsDirectional.fromSTEB(4, 0, 16, 0),
          horizontalTitleGap: 8,
          onLongPress: onLongPress,
          onTap: () {
            router.push(url: Routes.questI(questId), detail: true);
          },
        );
      }
      bool isMainFree = quest.isMainStoryFree;

      List<InlineSpan> trailings = [TextSpan(text: 'Lv.${quest.recommendLv}')];

      List<InlineSpan> consumes = [];
      if (quest.phases.isNotEmpty &&
          quest.consumeType.useApOrBp &&
          (quest.afterClear.isRepeat || quest.phases.length == 1)) {
        final int consume =
            db.gameData.questPhaseDetails[quest.id * 100 + quest.phases.last]?.actConsume ?? quest.consume;
        consumes.add(TextSpan(text: '${quest.consumeType.unit}$consume'));
      }
      consumes.addAll([
        for (final itemAmount in quest.consumeItem)
          WidgetSpan(
            child: Item.iconBuilder(
              context: context,
              item: itemAmount.item,
              text: itemAmount.amount.format(),
              height: 18,
              jumpToDetail: false,
            ),
          ),
      ]);

      List<InlineSpan> clsIcons = [];

      List<int> clsIconIds = [];
      if (quest.phases.isNotEmpty &&
          (quest.afterClear.isRepeat || (quest.type == QuestType.event && quest.phases.length == 1))) {
        final key = quest.id * 100 + quest.phases.last;
        clsIconIds = db.gameData.questPhases[key]?.classIds ?? db.gameData.questPhaseDetails[key]?.classIds ?? [];
      }
      if (clsIconIds.isNotEmpty) {
        // consumes.add(TextSpan(text: '\n${S.current.bond} ${phase.bond}'));
        clsIcons.addAll([
          for (final clsId in clsIconIds) WidgetSpan(child: db.getIconImage(SvtClassX.clsIcon(clsId, 3), height: 18)),
        ]);
      }

      if (consumes.isNotEmpty) {
        trailings.add(TextSpan(children: consumes));
      }
      if (clsIcons.isNotEmpty) {
        trailings.add(TextSpan(children: clsIcons));
      }

      Widget trailing = Text.rich(
        TextSpan(
          children: divideList(trailings, const TextSpan(text: '\n')),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        textAlign: TextAlign.end,
      );
      if (quest.gifts.isNotEmpty || quest.giftIcon != null) {
        trailing = Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            trailing,
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4),
              child: LoopGift(gifts: quest.gifts, giftIcon: quest.giftIcon),
            ),
          ],
        );
      }
      String chapter = quest.chapter;
      final title = chapter.isEmpty ? quest.lDispName : '$chapter ${quest.lDispName}';

      String subtitle;
      if (isMainFree) {
        subtitle = quest.lName.l;
        final layer = kLB7SpotLayers[quest.spotId];
        if (layer != null) {
          subtitle = '${S.current.map_layer_n(layer)} $subtitle';
        }
      } else {
        subtitle = quest.lSpot.l;
      }
      if (userQuestInfo.isNotEmpty) {
        subtitle = [if (subtitle.isNotEmpty) subtitle, ...userQuestInfo].join('\n');
      }

      return ListTile(
        leading: leading,
        // minLeadingWidth: 16,
        title: Text(
          title,
          style: TextStyle(color: quest.highlightColor(context)),
          textScaler: const TextScaler.linear(0.85),
        ),
        subtitle: subtitle.isEmpty && owner == null
            ? null
            : Text.rich(
                TextSpan(
                  children: [
                    if (owner != null) CenterWidgetSpan(child: owner.iconBuilder(context: context, height: 32)),
                    TextSpan(text: subtitle),
                  ],
                ),
                textScaler: const TextScaler.linear(0.85),
              ),
        trailing: trailing,
        contentPadding: leading == null ? null : const EdgeInsetsDirectional.fromSTEB(4, 0, 16, 0),
        horizontalTitleGap: 8,
        onLongPress: onLongPress,
        onTap: () {
          router.push(
            url: Routes.questI(quest.id),
            child: QuestDetailPage(quest: quest, questIdList: questIds),
            detail: true,
          );
        },
      );
    }

    Map<int, List<int>> warQuestIds = {};
    for (final int questId in questIds) {
      warQuestIds.putIfAbsent(db.gameData.quests[questId]?.warId ?? 0, () => []).add(questId);
    }

    Widget? countHint;
    if (widget.mode != QuestListMode.none) {
      final totalCount = widget.quests.isEmpty ? widget.ids.length : widget.quests.length;
      countHint = SearchableListState.defaultHintBuilder(
        context,
        S.current.list_count_shown_all(questIds.length, totalCount),
      );
    }

    Widget body;
    if (widget.groupByWar ?? warQuestIds.values.where((v) => v.length > 2).length > 1) {
      List<Widget> children = [];
      final warIds = warQuestIds.keys.toList()..sort();
      for (final warId in warIds.reversed) {
        final ids = warQuestIds[warId]!;
        final war = db.gameData.wars[warId];
        children.add(
          SimpleAccordion(
            expanded: questIds.length < 25,
            headerBuilder: (context, _) {
              return ListTile(dense: true, title: Text(war?.lLongName.l.setMaxLines(2) ?? "War $warId"));
            },
            contentBuilder: (context) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: divideList([
                  for (final questId in ids) buildQuest(questId),
                ], const Divider(indent: 16, endIndent: 16, height: 4)),
              );
            },
          ),
        );
      }
      if (countHint != null) {
        children.insert(0, countHint);
        if (questIds.length > 5) {
          children.add(countHint);
        }
      }
      body = ListView.separated(
        separatorBuilder: (context, index) => const Divider(),
        itemBuilder: (context, index) => children[index],
        itemCount: children.length,
      );
    } else if (countHint != null) {
      body = CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: countHint),
          SliverList.separated(
            separatorBuilder: (context, index) => const Divider(indent: 16, endIndent: 16, height: 4),
            itemBuilder: (context, index) {
              return buildQuest(questIds[index]);
            },
            itemCount: questIds.length,
          ),
          if (questIds.length > 5) SliverToBoxAdapter(child: countHint),
          const SliverSafeArea(sliver: SliverPadding(padding: EdgeInsets.zero)),
        ],
      );
    } else {
      body = ListView.separated(
        separatorBuilder: (context, index) => const Divider(indent: 16, endIndent: 16, height: 4),
        itemBuilder: (context, index) {
          return buildQuest(questIds[index]);
        },
        itemCount: questIds.length,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? '${questIds.length} ${S.current.quest}'),
        bottom: _showSearchBar ? _buildSearchBar() : null,
        actions: [
          if (widget.mode == QuestListMode.servant) ...[_buildFavoriteButton(), _buildFilterButton()],
          if (widget.mode != QuestListMode.none) _buildSearchButton(),
          if (Language.isZH) buildPopupMenu(questIds, allQuestsMap),
        ],
      ),
      body: body,
    );
  }

  Widget _buildFavoriteButton() {
    final favorite = _svtFilterData.favorite;
    return IconButton(
      icon: Icon(favorite.icon),
      tooltip: favorite.shownName,
      onPressed: () {
        setState(() {
          _svtFilterData.favorite = EnumUtil.next(FavoriteState.values, favorite);
        });
      },
    );
  }

  Widget _buildFilterButton() {
    return IconButton(
      icon: const Icon(Icons.filter_alt),
      tooltip: S.current.filter,
      onPressed: () {
        FilterPage.show(
          context: context,
          builder: (context) {
            return ServantFilterPage(
              filterData: _svtFilterData,
              planMode: false,
              showSort: false,
              onChanged: (_) {
                if (mounted) {
                  setState(() {});
                }
              },
              onReset: _resetServantFilter,
              extraFilters: (context, update) {
                return [
                  FilterGroup<TimelineUpgradeType>(
                    options: TimelineUpgradeType.values,
                    values: _upgradeType,
                    optionBuilder: (v) => Text(v.shownName),
                    onFilterChanged: (v, _) {
                      update();
                    },
                  ),
                ];
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSearchButton() {
    return IconButton(
      icon: Icon(_showSearchBar ? Icons.search_off : Icons.search),
      tooltip: S.current.search,
      onPressed: () {
        setState(() {
          _showSearchBar = !_showSearchBar;
          if (!_showSearchBar) {
            _searchEditingController.text = '';
          }
        });
      },
    );
  }

  PreferredSizeWidget _buildSearchBar() {
    return SearchBar2(
      controller: _searchEditingController,
      onChanged: (s) {
        EasyDebounce.debounce('quest_list_search_onchanged', const Duration(milliseconds: 300), () {
          if (mounted) {
            setState(() {});
          }
        });
      },
      onSubmitted: (s) {
        FocusScope.of(context).unfocus();
      },
    );
  }

  void _resetServantFilter() {
    _svtFilterData.favorite = FavoriteState.all;
    _svtFilterData.region.reset();
    if (_svtFilterData.priority.isNotEmpty) {
      _svtFilterData.priority.reset();
    }
    _upgradeType.reset();
  }

  void _removeHiddenQuestIds(List<int> questIds, Map<int, Quest> allQuestsMap) {
    _query.parse(_searchEditingController.text.trim());
    final bool hasServantCondition = _hasServantCondition();
    questIds.removeWhere((questId) {
      return !_isQuestShown(questId, allQuestsMap[questId], hasServantCondition);
    });
  }

  bool _hasServantCondition() {
    if (_svtFilterData.favorite != FavoriteState.all) {
      return true;
    }
    if (_upgradeType.isNotEmpty) {
      return true;
    }
    if (_svtFilterData.priority.isNotEmpty) {
      return true;
    }
    if (_svtFilterData.region.radioValue != null && _svtFilterData.region.radioValue != Region.jp) {
      return true;
    }
    final int? bondValue = _svtFilterData.getBondValue();
    if (bondValue != null && bondValue >= 0 && _svtFilterData.bondCompare.options.isNotEmpty) {
      return true;
    }
    for (final group in _svtFilterData.groups) {
      if (identical(group, _svtFilterData.effectScope)) {
        continue;
      }
      if (identical(group, _svtFilterData.region) || identical(group, _svtFilterData.bondValue)) {
        continue;
      }
      if (group.isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  bool _isQuestShown(int questId, Quest? quest, bool hasServantCondition) {
    if (widget.mode == QuestListMode.searchOnly) {
      return _query.match(_getQuestKeys(quest));
    }
    final servants = _questServants[questId];
    if (servants == null || servants.isEmpty) {
      if (hasServantCondition) {
        return false;
      }
      return _query.match(_getQuestKeys(quest));
    }
    if (!_isAnyServantMatched(servants)) {
      return false;
    }
    if (_upgradeType.isNotEmpty && !_upgradeType.matchAny(_getUpgradeTypes(questId, servants))) {
      return false;
    }
    return _query.match(_getQuestAndServantKeys(quest, servants));
  }

  bool _isAnyServantMatched(List<Servant> servants) {
    for (final svt in servants) {
      if (ServantFilterPage.filter(_svtFilterData, svt)) {
        return true;
      }
    }
    return false;
  }

  Set<TimelineUpgradeType> _getUpgradeTypes(int questId, List<Servant> servants) {
    final types = <TimelineUpgradeType>{};
    for (final svt in servants) {
      for (final skill in svt.skills) {
        if (skill.svt.condQuestId == questId) {
          types.add(TimelineUpgradeType.skill);
        }
      }
      for (final td in svt.noblePhantasms) {
        if (td.svt.condQuestId == questId) {
          types.add(TimelineUpgradeType.np);
        }
      }
    }
    return types;
  }

  Iterable<String?> _getQuestKeys(Quest? quest) sync* {
    if (quest == null) {
      return;
    }
    yield* SearchUtil.getAllKeys(quest.lName);
    yield quest.lDispName;
  }

  Iterable<String?> _getQuestAndServantKeys(Quest? quest, List<Servant> servants) sync* {
    yield* _getQuestKeys(quest);
    for (final svt in servants) {
      yield* _getServantKeys(svt);
    }
  }

  Iterable<String?> _getServantKeys(Servant svt) sync* {
    yield svt.collectionNo.toString();
    for (final name in svt.allNames) {
      yield* SearchUtil.getAllKeys(Transl.svtNames(name));
    }
    yield* _getNicknameKeys(svt.extra.nicknames.cn, SearchUtil.getCN);
    yield* _getNicknameKeys(svt.extra.nicknames.jp, SearchUtil.getJP);
    yield* _getNicknameKeys(svt.extra.nicknames.na, SearchUtil.getEn);
    yield* _getNicknameKeys(svt.extra.nicknames.tw, SearchUtil.getCN);
    yield* _getNicknameKeys(svt.extra.nicknames.kr, SearchUtil.getKr);
  }

  Iterable<String?> _getNicknameKeys(List<String>? nicknames, String? Function(String) getter) sync* {
    if (nicknames == null) {
      return;
    }
    for (final nickname in nicknames) {
      yield getter(nickname);
    }
  }

  Widget buildPopupMenu(List<int> questIds, Map<int, Quest> allQuestsMap) {
    return PopupMenuButton(
      itemBuilder: (context) {
        return [
          if (widget.quests.isNotEmpty)
            PopupMenuItem(
              child: const Text('导出至Mooncell'),
              onTap: () {
                final quests = <Quest>[for (final id in questIds) ?allQuestsMap[id]];
                router.pushPage(MCQuestListConvertPage(title: widget.title, quests: quests, war: widget.war));
              },
            ),
          if (allMapIds.length > 1 && allMapIds.length < 50)
            PopupMenuItem(
              child: const Text('Map filter'),
              onTap: () {
                final mapIds = [0, ...allMapIds]..sort();
                router.showDialog(
                  builder: (context) => SimpleDialog(
                    title: Text('Map ID'),
                    children: [
                      for (final mapId in mapIds)
                        SimpleDialogOption(
                          child: Text(mapId == 0 ? S.current.reset : '$mapId'),
                          onPressed: () {
                            Navigator.pop(context);
                            _selectedMapId = mapId;
                            if (mounted) setState(() {});
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
          if (db.runtimeData.clipBoard.mstData != null)
            PopupMenuItem(
              child: const Text('Read Login Data'),
              onTap: () {
                mstData = db.runtimeData.clipBoard.mstData;
                if (mounted) setState(() {});
              },
            ),
        ];
      },
    );
  }
}

class LoopGift extends StatefulWidget {
  final List<Gift> gifts;
  final double size;
  final String? giftIcon;
  const LoopGift({super.key, required this.gifts, this.size = 32, this.giftIcon});

  @override
  State<LoopGift> createState() => _LoopGiftState();
}

class _LoopGiftState extends State<LoopGift> {
  int tick = 0;
  int first = 0;
  int second = 1;
  bool showFirst = true;
  late Timer timer;

  @override
  void didUpdateWidget(covariant LoopGift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.gifts != oldWidget.gifts) {
      tick = 0;
      first = 0;
      second = 1;
      showFirst = true;
    }
  }

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(milliseconds: 3000), (t) async {
      tick += 1;
      showFirst = !showFirst;
      if (mounted) setState(() {});
      await Future.delayed(const Duration(milliseconds: 500));
      if (showFirst) {
        second += 2;
      } else {
        first += 2;
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
    timer.cancel();
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    final total = widget.gifts.length + (widget.giftIcon != null ? 1 : 0);
    if (total <= 0) {
      child = const SizedBox();
    } else if (total == 1) {
      child = _buildGift(0);
    } else {
      child = AnimatedCrossFade(
        firstChild: _buildGift(first),
        secondChild: _buildGift(second),
        crossFadeState: showFirst ? CrossFadeState.showFirst : CrossFadeState.showSecond,
        duration: const Duration(milliseconds: 600),
      );
    }
    return child;
  }

  Widget _buildGift(int index) {
    if (widget.giftIcon != null) {
      if (index == 0) {
        return db.getIconImage(widget.giftIcon, width: widget.size);
      }
      index -= 1;
    }
    return widget.gifts[index % widget.gifts.length].iconBuilder(context: context, width: widget.size, showOne: false);
  }
}
