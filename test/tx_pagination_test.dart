import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/models/transaction_model.dart';

void main() {
  test('parses paginated transaction response', () {
    final page = TransactionPage.fromJson({
      'items': [
        {'id': 1, 'reference': 'TX-1', 'account_id': 'a', 'transaction_type': 'TRANSFER', 'status': 'COMPLETED', 'amount': '-10.00'}
      ],
      'total_count': 5,
      'limit': 1,
      'offset': 0,
      'has_more': true,
    });
    expect(page.items.single.reference, 'TX-1');
    expect(page.totalCount, 5);
    expect(page.hasMore, isTrue);
  });
}
