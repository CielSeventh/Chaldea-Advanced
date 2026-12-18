import 'dart:async';

import 'package:flutter/scheduler.dart';

import 'package:flutter_easyloading/flutter_easyloading.dart';

import 'package:chaldea/app/app.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/analysis/analysis.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/widgets.dart';

import '../war/wars_page.dart';
import 'input_tab.dart';
import 'quest_efficiency_tab.dart';
import 'quest_plan_tab.dart';

class FreeQuestCalcPage extends StatefulWidget {
  final Map<int, int>? objectiveCounts;

  FreeQuestCalcPage({super.key, this.objectiveCounts});

  /// Ask for item abundance (bronze/silver/gold), then open this page with
  /// [objectiveCounts]. Shared by item list and item statistics entries.
  static Future<void> showPlanDialog(BuildContext context, Map<int, int> objectiveCounts) async {
    await _FreeQuestAbundantDialog(objectiveCounts: objectiveCounts).showDialog(context);
  }

  @override
  _FreeQuestCalcPageState createState() => _FreeQuestCalcPageState();
}

class _FreeQuestAbundantDialog extends StatefulWidget {
  final Map<int, int> objectiveCounts;

  const _FreeQuestAbundantDialog({required this.objectiveCounts});

  @override
  State<_FreeQuestAbundantDialog> createState() => _FreeQuestAbundantDialogState();
}

class _FreeQuestAbundantDialogState extends State<_FreeQuestAbundantDialog> {
  late final List<TextEditingController> _controllers = List.generate(
    3,
    (index) => TextEditingController(text: db.userData.itemAbundantValue[index].toString()),
  );

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SimpleConfirmDialog(
      title: Text(S.current.item_exceed_hint, style: const TextStyle(fontSize: 16)),
      confirmText: S.current.plan,
      content: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (int index = 0; index < 3; index++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text([S.current.bronze, S.current.silver, S.current.gold][index]),
                SizedBox(
                  width: 40,
                  child: TextFormField(
                    controller: _controllers[index],
                    keyboardType: const TextInputType.numberWithOptions(signed: true),
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(isDense: true),
                    onChanged: (s) {
                      if (s == '-') {
                        db.userData.itemAbundantValue[index] = 0;
                      } else {
                        db.userData.itemAbundantValue[index] = int.tryParse(s) ?? db.userData.itemAbundantValue[index];
                      }
                    },
                  ),
                ),
              ],
            ),
        ],
      ),
      onTapOk: () {
        Future.delayed(const Duration(milliseconds: 500), () {
          router.push(
            url: Routes.freeCalc,
            child: FreeQuestCalcPage(objectiveCounts: widget.objectiveCounts),
          );
        });
      },
      actions: [
        TextButton(
          onPressed: () {
            for (final controller in _controllers) {
              controller.text = '0';
            }
            db.userData.itemAbundantValue.fillRange(0, db.userData.itemAbundantValue.length, 0);
          },
          child: Text(S.current.clear),
        ),
      ],
    );
  }
}

class _FreeQuestCalcPageState extends State<FreeQuestCalcPage> with SingleTickerProviderStateMixin {
  static const int _demandsTabIndex = 0;
  static const int _planTabIndex = 1;
  static const int _efficiencyTabIndex = 2;

  LPSolution? solution;
  late TabController _tabController;
  final ExpandedQuests _planExpandedQuests = ExpandedQuests();
  final ExpandedQuests _efficiencyExpandedQuests = ExpandedQuests();

  // Local history entries of the route make the back button go back one step at a time.
  // The tab entry exists while the current tab is not the demands tab.
  // The expanded entry is above it and exists while the current tab lists an expanded quest.
  LocalHistoryEntry? _tabEntry;
  LocalHistoryEntry? _expandedEntry;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_updateBackEntries);
    _planExpandedQuests.addListener(_updateBackEntries);
    _efficiencyExpandedQuests.addListener(_updateBackEntries);
  }

  @override
  void dispose() {
    _removeExpandedEntry();
    _removeTabEntry();
    _tabController.dispose();
    _planExpandedQuests.dispose();
    _efficiencyExpandedQuests.dispose();
    super.dispose();
  }

  ExpandedQuests? _getCurrentExpandedQuests() {
    if (_tabController.index == _planTabIndex) {
      return _planExpandedQuests;
    }
    if (_tabController.index == _efficiencyTabIndex) {
      return _efficiencyExpandedQuests;
    }
    return null;
  }

  void _updateBackEntries() {
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route == null || !route.isActive) {
      return;
    }
    final bool needTabEntry = _tabController.index != _demandsTabIndex;
    final ExpandedQuests? expandedQuests = _getCurrentExpandedQuests();
    final bool needExpandedEntry = expandedQuests != null && expandedQuests.hasListedExpanded();

    if (!needExpandedEntry) {
      _removeExpandedEntry();
    }
    if (!needTabEntry) {
      _removeTabEntry();
    }
    if (needTabEntry && _tabEntry == null) {
      _tabEntry = LocalHistoryEntry(onRemove: _onTabEntryRemoved);
      route.addLocalHistoryEntry(_tabEntry!);
    }
    if (needExpandedEntry && _expandedEntry == null) {
      _expandedEntry = LocalHistoryEntry(onRemove: _onExpandedEntryRemoved);
      route.addLocalHistoryEntry(_expandedEntry!);
    }
  }

  // Clear the field first, so that _onTabEntryRemoved knows it is not removed by back button.
  void _removeTabEntry() {
    final LocalHistoryEntry? entry = _tabEntry;
    if (entry != null) {
      _tabEntry = null;
      entry.remove();
    }
  }

  void _removeExpandedEntry() {
    final LocalHistoryEntry? entry = _expandedEntry;
    if (entry != null) {
      _expandedEntry = null;
      entry.remove();
    }
  }

  void _onTabEntryRemoved() {
    if (_tabEntry == null) {
      return;
    }
    _tabEntry = null;
    _runIfPageStays(() {
      _tabController.animateTo(_demandsTabIndex);
      FocusScope.of(context).unfocus();
    });
  }

  void _onExpandedEntryRemoved() {
    if (_expandedEntry == null) {
      return;
    }
    _expandedEntry = null;
    final ExpandedQuests? expandedQuests = _getCurrentExpandedQuests();
    _runIfPageStays(() {
      expandedQuests?.collapseAll();
    });
  }

  // The left pane's back button and popAll remove the entries one by one and then close the page
  // in the same call, so the step runs only if the route is still there afterwards.
  void _runIfPageStays(VoidCallback step) {
    scheduleMicrotask(() {
      if (!mounted) {
        return;
      }
      final ModalRoute<dynamic>? route = ModalRoute.of(context);
      if (route == null || !route.isActive) {
        return;
      }
      step();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(S.current.free_quest_calculator),
        actions: [ChaldeaUrl.docsHelpBtn('free_calculator')],
        bottom: FixedHeight.tabBar(
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            tabs: [
              Tab(text: S.current.demands),
              Tab(text: S.current.plan),
              Tab(text: S.current.efficiency),
              Tab(text: S.current.free_quest),
            ],
            onTap: (_) {
              FocusScope.of(context).unfocus();
            },
          ),
        ),
      ),
      body: InheritSelectionArea(
        child: GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
          },
          behavior: HitTestBehavior.translucent,
          child: TabBarView(
            controller: _tabController,
            children: [
              KeepAliveBuilder(
                builder: (context) => DropCalcInputTab(objectiveCounts: widget.objectiveCounts, onSolved: onSolved),
              ),
              KeepAliveBuilder(
                builder: (context) => QuestPlanTab(solution: solution, expandedQuests: _planExpandedQuests),
              ),
              KeepAliveBuilder(
                builder: (context) {
                  return QuestEfficiencyTab(solution: solution, expandedQuests: _efficiencyExpandedQuests);
                },
              ),
              KeepAliveBuilder(
                builder: (context) {
                  return WarListPage(
                    wars: [
                      for (final war in db.gameData.wars.values)
                        if (war.isMainStory && war.spots.isNotEmpty ||
                            war.id == WarId.chaldeaGate ||
                            war.id == WarId.grandBoardWar)
                          war,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void onSolved(LPSolution? s) {
    if (s == null) {
      EasyLoading.showToast('no solution');
    } else {
      setState(() {
        solution = s;
      });
      _planExpandedQuests.clear();
      _efficiencyExpandedQuests.clear();
      AppAnalysis.instance.logEvent('free_calc');
      // if change tab index immediately, the second tab won't re-render
      SchedulerBinding.instance.addPostFrameCallback((timeStamp) {
        if (!mounted) return;
        if (solution!.destination > 0 && solution!.destination < 3) {
          _tabController.index = solution!.destination;
        } else {
          _tabController.index = 1;
        }
      });
    }
  }
}
