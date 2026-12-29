import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_talent/providers/favorites_provider.dart';

void main() {
  group('FavoriteTalent.fromMap', () {
    test('extracts id, name, image from assets, category list, and city', () {
      final talent = FavoriteTalent.fromMap({
        'product_id': '42',
        'name': 'Asha',
        'assets': [
          {'image_source': 'https://example.com/asha.jpg'},
        ],
        'categories': [
          {'name': 'Singer'},
        ],
        'city': 'Chennai',
      });

      expect(talent.id, 42);
      expect(talent.name, 'Asha');
      expect(talent.profileImage, 'https://example.com/asha.jpg');
      expect(talent.category, 'Singer');
      expect(talent.city, 'Chennai');
      expect(talent.toMap()['id'], 42);
    });
  });

  group('FavoriteTalentsNotifier', () {
    test('toggles, deduplicates, and removes favorite talents cleanly',
        () async {
      final notifier = FavoriteTalentsNotifier();
      const asha = FavoriteTalent(id: 1, name: 'Asha', category: 'Singer');
      const vikram = FavoriteTalent(id: 2, name: 'Vikram', category: 'Actor');

      expect(notifier.isFavorite(1), isFalse);

      final addedAsha = await notifier.toggle(asha);
      expect(addedAsha, isTrue);
      expect(notifier.isFavorite(1), isTrue);
      expect(notifier.state.length, 1);

      final addedVikram = await notifier.toggle(vikram);
      expect(addedVikram, isTrue);
      expect(notifier.state.map((t) => t.id).toList(), [2, 1]);

      final removedAsha = await notifier.toggle(asha);
      expect(removedAsha, isFalse);
      expect(notifier.isFavorite(1), isFalse);
      expect(notifier.state.map((t) => t.id).toList(), [2]);

      await notifier.remove(2);
      expect(notifier.state, isEmpty);
    });
  });
}
