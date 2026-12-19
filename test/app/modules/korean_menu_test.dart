import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/modules/home/elements/gallery_item.dart';
import 'package:chaldea/app/modules/item/tabs/cost_detail.dart';
import 'package:chaldea/app/tools/item_center.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/db.dart';
import 'package:chaldea/packages/language.dart';

void main() {
  setUp(() async {
    await db.settings.setLanguage(Language.ko);
    db.itemCenter.init();
  });

  test('홈 메뉴에 한국어 이름을 표시한다', () {
    expect(GalleryItem.lostRoom.titleBuilder!(), '로스트룸');
    expect(GalleryItem.bondBonus.titleBuilder!(), '인연 보너스');
    expect(GalleryItem.formationBond.titleBuilder!(), '인연작 계산');
    expect(GalleryItem.classBoards.titleBuilder!(), '클래스 스코어');
  });

  testWidgets('전체 선택 후에도 필요 수량을 표시한다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ItemCostSvtDetailTab(itemId: 1))));
    expect(find.textContaining('필요 수량 0'), findsOneWidget);
    await tester.tap(find.text(S.current.general_all));
    await tester.pump();
    expect(find.textContaining('필요 수량 0'), findsOneWidget);
  });

  for (final language in Language.supportLanguages) {
    testWidgets('${language.name} 누적 사용량 탭의 합계와 로스트룸 메뉴', (tester) async {
      await db.settings.setLanguage(language);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ItemCostSvtDetailTab(itemId: 1, matType: SvtMatCostDetailType.consumed)),
        ),
      );
      final label = language == Language.ko ? '누적 사용량' : S.current.demands;
      expect(find.textContaining('$label 0'), findsOneWidget);
      expect(GalleryItem.lostRoom.titleBuilder!(), language == Language.ko ? '로스트룸' : 'LOSTROOM');
    });
  }
}
