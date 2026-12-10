import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/core/formatters.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/models/checkout_model.dart';
import 'package:ite152_mobile/models/transaction_model.dart';
import 'package:ite152_mobile/models/user_model.dart';

void main() {
  const userId = '11111111-1111-1111-1111-111111111111';
  const accountId = '22222222-2222-2222-2222-222222222222';

  test('parses a user response and normalizes KYC status', () {
    final user = UserModel.fromJson(<String, dynamic>{
      'id': userId,
      'email': 'juan@example.com',
      'full_name': 'Juan Dela Cruz',
      'kyc_status': 'verified',
      'is_active': true,
    });

    expect(user.id, userId);
    expect(user.fullName, 'Juan Dela Cruz');
    expect(user.kycStatus, 'VERIFIED');
    expect(user.isVerified, isTrue);
  });

  test('parses an account response and formats money', () {
    final account = AccountModel.fromJson(<String, dynamic>{
      'id': accountId,
      'user_id': userId,
      'account_number': '1234567890',
      'currency': 'php',
      'balance': '1234.50',
      'status': 'active',
    });

    expect(account.id, accountId);
    expect(account.userId, userId);
    expect(account.isPhp, isTrue);
    expect(account.isActive, isTrue);
    expect(account.balanceValue, 1234.5);
    expect(formatMoney('10.00', currency: 'USD'), r'$ 10.00');
    expect(formatSignedMoney('25.00'), '+₱ 25.00');
    expect(maskAccountNumber(account.accountNumber), '•••• 7890');
  });

  test('parses recipient lookup details without masking the number', () {
    final recipient = RecipientLookupModel.fromJson(<String, dynamic>{
      'account_number': '123456789012',
      'recipient_name': 'Bob Santos',
      'account_status': 'active',
      'is_self': false,
    });

    expect(recipient.accountNumber, '123456789012');
    expect(recipient.recipientName, 'Bob Santos');
    expect(recipient.accountStatus, 'ACTIVE');
    expect(recipient.isActive, isTrue);
    expect(recipient.isSelf, isFalse);
  });

  test('signs withdrawal transactions as debits', () {
    final transaction = TransactionModel.fromJson(<String, dynamic>{
      'id': 3,
      'reference': 'TRF-1',
      'account_id': accountId,
      'transaction_type': 'withdrawal',
      'status': 'completed',
      'amount': '25.00',
      'balance_after': '975.00',
      'created_at': '2026-01-15T10:30:00Z',
    });

    expect(transaction.id, 3);
    expect(transaction.accountId, accountId);
    expect(transaction.transactionType, 'WITHDRAWAL');
    expect(transaction.amountValue, -25.0);
    expect(transaction.isCredit, isFalse);
    expect(transaction.isCompleted, isTrue);
    expect(transaction.signedDisplayAmount, '-25.00');
  });

  test('preserves the signed amount on transfer transactions', () {
    final outgoing = TransactionModel.fromJson(<String, dynamic>{
      'id': 4,
      'reference': 'TRF-2-OUT',
      'account_id': accountId,
      'transaction_type': 'transfer',
      'status': 'completed',
      'amount': '-25.00',
    });
    final incoming = TransactionModel.fromJson(<String, dynamic>{
      'id': 5,
      'reference': 'TRF-2-IN',
      'account_id': accountId,
      'transaction_type': 'transfer',
      'status': 'completed',
      'amount': '25.00',
    });

    expect(outgoing.amountValue, -25.0);
    expect(outgoing.isCredit, isFalse);
    expect(incoming.amountValue, 25.0);
    expect(incoming.isCredit, isTrue);
  });

  test('parses checkout UUID and payment ids as strings', () {
    final checkout = CheckoutModel.fromJson(<String, dynamic>{
      'account_id': accountId,
      'checkout_session_id': 'cs_123',
      'checkout_url': 'https://checkout.xendit.com/cs_123',
      'reference_number': 'TOPUP-1',
      'amount': '500.00',
      'currency': 'PHP',
      'provider_status': 'PENDING',
      'paid': false,
      'payment_id': 'pay_123',
    });

    expect(checkout.accountId, accountId);
    expect(checkout.paymentId, 'pay_123');
    expect(checkout.isPending, isTrue);
  });

  test('builds initials from a full name', () {
    expect(initials('Juan Dela Cruz'), 'JC');
    expect(initials('Maria'), 'MA');
    expect(humanizeStatus('PENDING_REVIEW'), 'Pending Review');
  });
}
