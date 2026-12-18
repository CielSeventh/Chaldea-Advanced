import 'package:flutter/rendering.dart';

import 'package:chaldea/models/models.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/widgets.dart';

import '../../../generated/l10n.dart';
import '../quest/quest_card.dart';

/// Quests expanded in one tab. The page owns it so that the back button can collapse them.
class ExpandedQuests extends ChangeNotifier {
  final Set<int> _questIds = {};
  final Map<int, ValueNotifier<bool>> _rowNotifiers = {};
  final Map<int, BuildContext> _rowContexts = {};

  /// Returns the quests listed in the tab. All quests are listed if this is null.
  Set<int> Function()? getListedQuestIds;

  /// Only the row of the quest listens to it, so that toggling does not rebuild the other rows.
  ValueNotifier<bool> getRowNotifier(int questId) {
    return _rowNotifiers.putIfAbsent(questId, () => ValueNotifier<bool>(_questIds.contains(questId)));
  }

  void registerRow(int questId, BuildContext rowContext) {
    _rowContexts[questId] = rowContext;
  }

  void toggle(int questId) {
    final bool expanded = !_questIds.contains(questId);
    if (expanded) {
      _questIds.add(questId);
    } else {
      _questIds.remove(questId);
    }
    getRowNotifier(questId).value = expanded;
    notifyListeners();
  }

  void clear() {
    if (_questIds.isEmpty) {
      return;
    }
    for (final questId in _questIds) {
      getRowNotifier(questId).value = false;
    }
    _questIds.clear();
    notifyListeners();
  }

  void listedQuestsChanged() {
    notifyListeners();
  }

  bool hasListedExpanded() {
    final Set<int>? listedQuestIds = getListedQuestIds?.call();
    for (final questId in _questIds) {
      if (listedQuestIds == null || listedQuestIds.contains(questId)) {
        return true;
      }
    }
    return false;
  }

  void collapseAll() {
    scrollReferenceRowIntoView();
    clear();
  }

  /// The reference row is the topmost expanded row that is partly visible.
  /// After collapsing, it keeps its screen position if its header is fully visible,
  /// otherwise its header is moved to the top. Built expanded rows above it shrink
  /// and pull it up, so the scroll offset is compensated for them before collapsing.
  /// Without a reference row, only that compensation is applied.
  void scrollReferenceRowIntoView() {
    final List<RenderFlex> rows = [];
    final List<double> tops = [];
    ScrollableState? scrollable;
    for (final questId in _questIds) {
      final BuildContext? rowContext = _rowContexts[questId];
      if (rowContext == null || !rowContext.mounted) {
        continue;
      }
      final RenderObject? row = rowContext.findRenderObject();
      final ScrollableState? rowScrollable = Scrollable.maybeOf(rowContext);
      final RenderAbstractViewport? viewport = RenderAbstractViewport.maybeOf(row);
      if (row is! RenderFlex || !row.hasSize || rowScrollable == null || viewport == null) {
        continue;
      }
      rows.add(row);
      tops.add(row.localToGlobal(Offset.zero, ancestor: viewport).dy);
      scrollable = rowScrollable;
    }
    if (scrollable == null) {
      return;
    }

    final ScrollPosition position = scrollable.position;
    int referenceIndex = -1;
    for (int index = 0; index < rows.length; index++) {
      final double bottom = tops[index] + rows[index].size.height;
      if (bottom <= 0 || tops[index] >= position.viewportDimension) {
        continue;
      }
      if (referenceIndex == -1 || tops[index] < tops[referenceIndex]) {
        referenceIndex = index;
      }
    }

    double boundary = 0;
    if (referenceIndex != -1) {
      boundary = tops[referenceIndex];
    }
    double shrinkAbove = 0;
    for (int index = 0; index < rows.length; index++) {
      if (tops[index] < boundary) {
        shrinkAbove += rows[index].size.height - _getHeaderHeight(rows[index]);
      }
    }

    double target = position.pixels - shrinkAbove;
    if (referenceIndex != -1) {
      final double referenceTop = tops[referenceIndex];
      final double headerBottom = referenceTop + _getHeaderHeight(rows[referenceIndex]);
      final bool headerVisible = referenceTop >= 0 && headerBottom <= position.viewportDimension;
      if (!headerVisible) {
        target += referenceTop;
      }
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if (target != position.pixels) {
      position.jumpTo(target);
    }
  }

  double _getHeaderHeight(RenderFlex row) {
    final RenderBox? header = row.firstChild;
    if (header == null) {
      return 0;
    }
    return header.size.height;
  }

  @override
  void dispose() {
    for (final notifier in _rowNotifiers.values) {
      notifier.dispose();
    }
    super.dispose();
  }
}

class QuestPlanTab extends StatefulWidget {
  final LPSolution? solution;

  /// Each row keeps its own expanded state if this is null.
  final ExpandedQuests? expandedQuests;

  const QuestPlanTab({super.key, this.solution, this.expandedQuests});

  @override
  _QuestPlanTabState createState() => _QuestPlanTabState();
}

class _QuestPlanTabState extends State<QuestPlanTab> {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    super.dispose();
    _scrollController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> children = [];
    final solution = widget.solution;
    List<int> ignoredItems = solution?.getIgnoredKeys() ?? [];
    if (ignoredItems.isNotEmpty) {
      children.add(
        Card(
          margin: const EdgeInsets.all(8),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 3,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(S.current.ignore),
                const SizedBox(width: 4),
                ...ignoredItems.map((e) => Item.iconBuilder(context: context, item: db.gameData.items[e], width: 32)),
              ],
            ),
          ),
        ),
      );
    }
    final allBonus = solution?.params?.validBonuses ?? {};
    allBonus.removeWhere((key, value) => ignoredItems.contains(key));
    if (allBonus.isNotEmpty) {
      children.add(
        Card(
          margin: const EdgeInsets.all(8),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 3,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(S.current.event_bonus),
                const SizedBox(width: 4),
                for (final itemId in allBonus.keys) ...[
                  Item.iconBuilder(context: context, item: db.gameData.items[itemId], width: 32),
                  Text('+${allBonus[itemId]}%', style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
      );
    }
    if (solution != null && solution.countVars.isNotEmpty) {
      for (final v in solution.countVars) {
        children.add(buildQuest(v));
      }
      Map<int, double> totalItems = Maths.sumDict(solution.countVars.map((e) => e.detail));
      totalItems = Item.sortMapByPriority(totalItems, reversed: true);
      children.add(ListTile(dense: true, title: Text(S.current.total), subtitle: buildRichDetails(totalItems.entries)));
      children.add(SFooter(S.current.fq_plan_decimal_hint));
    }

    return Column(
      children: <Widget>[
        Container(
          decoration: BoxDecoration(border: Border(bottom: Divider.createBorderSide(context))),
          child: ListTile(
            title: Text('${S.current.total_counts}: ${widget.solution?.totalNum ?? "-"}'),
            trailing: Text('${S.current.total_ap}: ${widget.solution?.totalCost ?? "-"}'),
          ),
        ),
        Expanded(
          child: ListView(controller: _scrollController, children: children),
        ),
      ],
    );
  }

  Widget buildQuest(LPVariable variable) {
    final questId = variable.name;
    final ExpandedQuests? expandedQuests = widget.expandedQuests;
    Widget child;
    if (expandedQuests == null) {
      child = ValueStatefulBuilder<bool>(
        key: ObjectKey(variable),
        initValue: false,
        builder: (context, value) {
          return buildQuestContent(variable, value.value, () {
            value.value = !value.value;
          });
        },
      );
    } else {
      child = ValueListenableBuilder<bool>(
        key: ObjectKey(variable),
        valueListenable: expandedQuests.getRowNotifier(questId),
        builder: (context, expanded, _) {
          expandedQuests.registerRow(questId, context);
          return buildQuestContent(variable, expanded, () {
            expandedQuests.toggle(questId);
          });
        },
      );
    }
    return Container(
      decoration: BoxDecoration(border: Border(bottom: Divider.createBorderSide(context))),
      child: child,
    );
  }

  Widget buildQuestContent(LPVariable variable, bool expanded, VoidCallback onTap) {
    final questId = variable.name;
    final Quest? quest = db.gameData.getQuestPhase(questId) ?? db.gameData.quests[questId];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        CustomTile(
          title: Text(variable.displayName ?? quest?.lDispName ?? 'Quest $questId'),
          subtitle: buildRichDetails(variable.detail.entries),
          trailing: Text('${variable.value}*${variable.cost} AP'),
          onTap: onTap,
        ),
        if (expanded && widget.solution?.params != null)
          widget.solution!.params!.blacklist.contains(questId)
              ? TextButton.icon(
                  onPressed: () {
                    setState(() {
                      widget.solution!.params!.blacklist.remove(questId);
                    });
                  },
                  icon: Icon(Icons.clear, color: Theme.of(context).colorScheme.primary),
                  label: Text(
                    S.current.remove_from_blacklist,
                    style: TextStyle(color: Theme.of(context).colorScheme.primary),
                  ),
                )
              : TextButton.icon(
                  onPressed: () {
                    setState(() {
                      widget.solution!.params!.blacklist.add(questId);
                    });
                  },
                  icon: const Icon(Icons.add, color: Colors.redAccent),
                  label: Text(S.current.add_to_blacklist, style: const TextStyle(color: Colors.redAccent)),
                ),
        if (expanded) QuestCard(quest: quest, questId: questId),
      ],
    );
  }

  // (icon name, display text)
  Widget buildRichDetails(Iterable<MapEntry<int, double>> entries) {
    List<InlineSpan> children = [];
    for (final entry in entries) {
      if (entry.key == Items.bondPointId) {
        children.add(TextSpan(text: S.current.bond));
      } else if (entry.key == Items.expPointId) {
        children.add(const TextSpan(text: 'EXP'));
      } else {
        children.add(
          CenterWidgetSpan(
            child: Opacity(
              opacity: 0.75,
              child: db.getIconImage(db.gameData.items[entry.key]?.borderedIcon, height: 18),
            ),
          ),
        );
      }
      String s = entry.value.abs() < 1 ? entry.value.toStringAsPrecision(1) : entry.value.floor().toString();
      children.add(TextSpan(text: '×$s '));
    }
    return Text.rich(TextSpan(children: children));
  }
}
