// test/unit/printer/receipt_note_test.dart
// Catatan item ikut tercetak pada preview struk.

import 'package:flutter_test/flutter_test.dart';
import 'package:tiknol_reserve_mobile/models/cart_item.dart';
import 'package:tiknol_reserve_mobile/models/product.dart';
import 'package:tiknol_reserve_mobile/models/receipt_template.dart';
import 'package:tiknol_reserve_mobile/services/receipt_service.dart';

void main() {
  test('preview struk memuat catatan item', () {
    const product = Product(
      id: 'p1',
      name: 'Americano',
      price: 25000,
      category: 'COFFEE',
    );
    const item = CartItem(product: product, note: 'less ice, tanpa gula');

    final preview = ReceiptGenerator.generateAsciiPreview(
      orderId: 'ORD-1',
      items: [item],
      subtotal: 25000,
      discount: 0,
      total: 25000,
      paymentType: 'CASH',
      cashierName: 'Test',
      branchName: 'HQ',
      template: const ReceiptTemplate(),
    );

    expect(preview, contains('Catatan: less ice, tanpa gula'));
  });
}
