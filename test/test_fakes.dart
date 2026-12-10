import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/models/checkout_model.dart';
import 'package:ite152_mobile/models/kyc_model.dart';
import 'package:ite152_mobile/models/transaction_model.dart';
import 'package:ite152_mobile/models/topup_status_model.dart';
import 'package:ite152_mobile/models/user_model.dart';
import 'package:ite152_mobile/services/account_api_service.dart';
import 'package:ite152_mobile/services/auth_api_service.dart';
import 'package:ite152_mobile/services/kyc_api_service.dart';
import 'package:ite152_mobile/services/payment_api_service.dart';

ApiClient _dummyClient() {
  return ApiClient(
    tokenStorage: InMemoryTokenStorage(),
    client: MockClient((_) async => http.Response('{}', 200)),
    baseUrl: 'http://localhost',
  );
}

class FakeAuthApiService extends AuthApiService {
  FakeAuthApiService() : super(_dummyClient());

  bool token = false;
  UserModel? currentUser;
  String? lastEmail;
  String? lastPassword;
  String? lastFullName;
  Object? loginError;
  Object? registerError;
  bool loggedOut = false;

  @override
  bool get hasToken => token;

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    lastEmail = email;
    lastPassword = password;
    if (loginError != null) throw loginError!;
    token = true;
    return currentUser ?? _user(email: email);
  }

  @override
  Future<UserModel> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    lastEmail = email;
    lastPassword = password;
    lastFullName = fullName;
    if (registerError != null) throw registerError!;
    return currentUser ?? _user(email: email, fullName: fullName);
  }

  @override
  Future<UserModel> loadCurrentUser() async {
    if (currentUser == null) throw const ApiException('No user');
    return currentUser!;
  }

  @override
  Future<void> logout() async {
    loggedOut = true;
    token = false;
  }
}

class FakeKycApiService extends KycApiService {
  FakeKycApiService() : super(_dummyClient());

  KycStatusModel status = KycStatusModel(kycStatus: 'UNVERIFIED');
  KycSessionModel? session;
  Object? statusError;
  Future<KycStatusModel>? pendingStatus;
  Object? startError;
  Object? refreshError;
  int startCalls = 0;
  int statusCalls = 0;

  @override
  Future<KycStatusModel> fetchStatus() async {
    statusCalls++;
    if (statusError != null) throw statusError!;
    return pendingStatus ?? status;
  }

  @override
  Future<KycSessionModel> createSession() async {
    startCalls++;
    if (startError != null) throw startError!;
    session ??= KycSessionModel(
      sessionId: 'sess-1',
      sessionUrl: 'https://example.test/kyc',
      providerStatus: 'NOT_STARTED',
      kycStatus: 'PENDING',
    );
    status = KycStatusModel(kycStatus: session!.kycStatus);
    return session!;
  }

  @override
  Future<KycSessionModel> fetchSession(String sessionId) async {
    if (refreshError != null) throw refreshError!;
    return session ??
        KycSessionModel(
          sessionId: sessionId,
          sessionUrl: '',
          providerStatus: 'PENDING',
          kycStatus: 'PENDING',
        );
  }
}

class FakeAccountApiService extends AccountApiService {
  FakeAccountApiService() : super(_dummyClient());

  List<AccountModel> accounts = <AccountModel>[];
  List<TransactionModel> transactions = <TransactionModel>[];
  RecipientLookupModel? lookup;
  Map<String, dynamic> transferResult = <String, dynamic>{};
  Object? lookupError;
  Object? transferError;
  String? lastLookup;
  Map<String, dynamic>? lastTransferBody;

  @override
  Future<List<AccountModel>> fetchAccounts() async => accounts;

  @override
  Future<AccountModel> createAccount(
    String currency, {
    String? idempotencyKey,
  }) async {
    final account = AccountModel(
      id: 'acct-new',
      userId: 'u1',
      accountNumber: '100000000099',
      currency: currency,
      balance: '0.00',
      status: 'ACTIVE',
    );
    accounts = [...accounts, account];
    return account;
  }

  @override
  Future<RecipientLookupModel> lookupAccount(String accountNumber) async {
    lastLookup = accountNumber;
    if (lookupError != null) throw lookupError!;
    return lookup ??
        RecipientLookupModel(
          accountNumber: accountNumber,
          recipientName: 'Recipient Name',
          accountStatus: 'ACTIVE',
          isSelf: false,
        );
  }

  @override
  Future<TransactionPage> fetchTransactions(
    String accountId, {
    int limit = 20,
    int offset = 0,
    String? txType,
    String? status,
    String? search,
  }) async => TransactionPage(
    items: transactions.skip(offset).take(limit).toList(),
    totalCount: transactions.length,
    limit: limit,
    offset: offset,
    hasMore: offset + limit < transactions.length,
  );

  @override
  Future<Map<String, dynamic>> transfer({
    required String fromAccountId,
    required String toAccountNumber,
    required String amount,
    String? reference,
    String? description,
    String? idempotencyKey,
  }) async {
    lastTransferBody = {
      'from_account_id': fromAccountId,
      'to_account_number': toAccountNumber,
      'amount': amount,
      'reference': reference,
      'description': description,
      'idempotency_key': idempotencyKey,
    };
    if (transferError != null) throw transferError!;
    return transferResult.isEmpty
        ? {'reference': reference ?? 'TR-1', 'amount': amount}
        : transferResult;
  }
}

class FakePaymentApiService extends PaymentApiService {
  FakePaymentApiService() : super(_dummyClient());

  CheckoutModel? checkout;
  Object? createError;
  Object? fetchError;
  String? lastAmount;
  String? lastAccountId;

  @override
  Future<CheckoutModel> createCheckout({
    required String accountId,
    required String amount,
    String? description,
    String? idempotencyKey,
  }) async {
    lastAccountId = accountId;
    lastAmount = amount;
    if (createError != null) throw createError!;
    return checkout ??
        CheckoutModel(
          accountId: accountId,
          checkoutSessionId: 'cs_1',
          checkoutUrl: 'https://checkout.example.test/cs_1',
          referenceNumber: 'ref-1',
          amount: amount,
          currency: 'PHP',
          providerStatus: 'PENDING',
          paid: false,
        );
  }

  @override
  Future<CheckoutModel> fetchCheckout(String sessionId) async {
    if (fetchError != null) throw fetchError!;
    return checkout ??
        CheckoutModel(
          accountId: 'a1',
          checkoutSessionId: sessionId,
          checkoutUrl: '',
          referenceNumber: 'ref-1',
          amount: '100.00',
          currency: 'PHP',
          providerStatus: 'PAID',
          paid: true,
        );
  }

  TopUpStatusModel? topupStatus;
  Future<TopUpStatusModel>? pendingTopupStatus;
  final List<TopUpStatusModel> topupStatuses = <TopUpStatusModel>[];
  int topupStatusCalls = 0;

  @override
  Future<TopUpStatusModel> getTopUpStatus(String referenceNumber) async {
    topupStatusCalls++;
    if (pendingTopupStatus case final pending?) return pending;
    if (topupStatuses.isNotEmpty) {
      final next = topupStatuses.first;
      if (topupStatuses.length > 1) topupStatuses.removeAt(0);
      return next;
    }
    return topupStatus ??
        TopUpStatusModel(
          referenceNumber: referenceNumber,
          transactionId: 1,
          status: 'PENDING',
          amount: '100.00',
          credited: false,
          currentBalance: '0.00',
        );
  }
}

UserModel _user({required String email, String fullName = 'Test User'}) {
  return UserModel(
    id: 'u1',
    email: email,
    fullName: fullName,
    kycStatus: 'VERIFIED',
    isActive: true,
  );
}
