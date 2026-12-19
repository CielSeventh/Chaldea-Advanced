import 'package:flutter/rendering.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/modules/class_board/class_board.dart';
import 'package:chaldea/app/modules/class_board/class_board_list_page.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/language.dart';

class _TestBoard extends ClassBoard {
  _TestBoard({required super.id, super.squares});

  @override
  String get btnIcon => '';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    final settings = db.settings;
    final gameData = db.gameData;
    addTearDown(() {
      db.settings = settings;
      db.gameData = gameData;
    });
    db.settings = LocalSettings();
    await db.settings.setLanguage(Language.ko);
    db.gameData = GameData();
  });

  test('한국어 이름 자료가 없어도 일반과 그랜드 보드 18개를 구별한다', () {
    const names = ['세이버', '아처', '랜서', '라이더', '캐스터', '어새신', '버서커', '엑스트라 Ⅰ', '엑스트라 Ⅱ'];
    for (var id = 1; id <= names.length; id++) {
      expect(classBoardName(ClassBoard(id: id)), names[id - 1]);
      expect(classBoardName(ClassBoard(id: 10000 + id)), '그랜드 ${names[id - 1]}');
    }
    for (final id in [0, 10, 10000, 10010, 20001]) {
      expect(classBoardName(ClassBoard(id: id, name: 'Other')), 'Other');
    }
  });

  test('앱 언어와 다른 번역 우선순위를 따르고 다른 지역의 표시명을 유지한다', () async {
    db.gameData.mappingData = MappingData(
      enums: EnumMapping(
        svtClass: {1: SvtClassMapping(na: 'Saber', jp: 'セイバー')},
      ),
    );
    final saber = ClassBoard(id: 1, classes: [ClassBoardClass(classId: 1)]);
    expect(classBoardName(saber), '세이버');
    db.settings.locale.preferredRegions = [Region.na, Region.kr];
    expect(classBoardName(saber), 'Saber');
    db.settings.locale.preferredRegions = [Region.jp, Region.kr];
    expect(classBoardName(saber), 'セイバー');
    final board = ClassBoard(id: 8);
    for (final region in Region.values) {
      if (region == Region.kr) continue;
      db.settings.locale.preferredRegions = [region, Region.kr];
      expect(classBoardName(board), board.dispName);
    }
    await db.settings.setLanguage(Language.en);
    db.settings.locale.preferredRegions = [Region.kr, Region.na];
    expect(classBoardName(board), '엑스트라 Ⅰ');
  });

  testWidgets('좁은 화면에서 한국어와 영어 그랜드 엑스트라 보드명을 자르지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    const toolbarHeight = 48.0;
    final theme = ThemeData(appBarTheme: const AppBarThemeData(toolbarHeight: toolbarHeight));
    final board = _TestBoard(id: 10009);
    db.gameData.classBoards[board.id] = board;
    final items = [ItemAmount(itemId: 1, amount: 1)];
    db.gameData.classBoards[1] = _TestBoard(
      id: 1,
      squares: [
        ClassBoardSquare(
          id: 11,
          items: items,
          lock: ClassBoardLock(id: 21, items: items),
        ),
      ],
    );
    db.curUser.classBoardStatusOf(1).unlockedSquares.add(11);
    addTearDown(() => db.curUser.classBoards.remove(1));
    await tester.pumpWidget(MaterialApp(theme: theme, home: ClassBoardListPage()));
    expect(tester.getTopLeft(find.text('No.1')).dy, lessThan(tester.getTopLeft(find.text('No.10009')).dy));
    expect(find.text('0/1\n1/1'), findsOneWidget);
    expect(find.text(S.current.class_board), findsOneWidget);
    final listName = tester.renderObject<RenderParagraph>(find.text('그랜드 엑스트라 Ⅱ'));
    expect(listName.didExceedMaxLines, isFalse);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: ClassBoardDetailPage(board: board),
      ),
    );
    final title = tester.renderObject<RenderParagraph>(find.text('${S.current.class_board} 그랜드 엑스트라 Ⅱ'));
    expect(title.didExceedMaxLines, isFalse);
    expect(title.size.height, lessThanOrEqualTo(toolbarHeight));
    expect(find.textContaining('그랜드 엑스트라 Ⅱ', findRichText: true), findsNWidgets(2));

    await db.settings.setLanguage(Language.en);
    await tester.pumpWidget(MaterialApp(theme: theme, home: ClassBoardListPage()));
    final englishName = tester.renderObject<RenderParagraph>(find.text(board.dispName));
    expect(englishName.didExceedMaxLines, isFalse);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: ClassBoardDetailPage(board: board),
      ),
    );
    final englishTitle = tester.renderObject<RenderParagraph>(find.text('${S.current.class_board} ${board.dispName}'));
    expect(englishTitle.didExceedMaxLines, isFalse);
    expect(englishTitle.size.height, lessThanOrEqualTo(toolbarHeight));
  });
}
