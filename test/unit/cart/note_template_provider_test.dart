// test/unit/cart/note_template_provider_test.dart
// Provider menyimpan hasil pencatatan dan penghapusan template ke state.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/providers/note_template_provider.dart';
import 'package:tiknol_reserve_mobile/services/note_template_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const product = Product(
    id: 'p1',
    name: 'Americano',
    price: 25000,
    category: 'COFFEE',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await NoteTemplateService.load();
  });

  test('recordFromCart mencatat catatan item', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(noteTemplateProvider.notifier).recordFromCart([
      const CartItem(product: product, note: 'less ice'),
      const CartItem(product: product),
    ]);

    final templates = container.read(noteTemplateProvider);
    expect(templates.single.text, 'less ice');
    expect(templates.single.count, 1);
  });

  test('remove menghapus template dari state', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(noteTemplateProvider.notifier).recordFromCart([
      const CartItem(product: product, note: 'less ice'),
    ]);

    await container.read(noteTemplateProvider.notifier).remove('less ice');

    expect(container.read(noteTemplateProvider), isEmpty);
  });
}
