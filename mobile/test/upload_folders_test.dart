import 'package:flutter_test/flutter_test.dart';
import 'package:mediarr/l10n/l10n.dart';
import 'package:mediarr/screens/upload_screen.dart';
import 'package:photo_manager/photo_manager.dart';

void main() {
  setUpAll(() async => useLanguage('en'));

  test('the folder with every photo is called Recents, the others by their own name', () {
    expect(
      folderLabel(AssetPathEntity(id: 'isAll', name: 'Recent', isAll: true)),
      'Recents',
    );
    expect(
      folderLabel(AssetPathEntity(id: 'camera', name: 'Camera')),
      'Camera',
    );
  });

  test('photos are listed newest first', () {
    final orders = newestFirst().orders;
    expect(orders, hasLength(1));
    expect(orders.single.type, OrderOptionType.createDate);
    expect(orders.single.asc, isFalse);
  });
}
