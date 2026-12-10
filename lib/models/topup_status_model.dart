class TopUpStatusModel {
  const TopUpStatusModel({
    required this.referenceNumber,
    required this.transactionId,
    required this.status,
    required this.amount,
    required this.credited,
    required this.currentBalance,
  });

  final String referenceNumber;
  final int? transactionId;
  final String status;
  final String amount;
  final bool credited;
  final String currentBalance;

  factory TopUpStatusModel.fromJson(Map<String, dynamic> json) {
    return TopUpStatusModel(
      referenceNumber: (json['reference_number'] ?? '').toString(),
      transactionId: json['transaction_id'] is int ? json['transaction_id'] as int : int.tryParse('${json['transaction_id'] ?? ''}'),
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      amount: (json['amount'] ?? '').toString(),
      credited: json['credited'] == true,
      currentBalance: (json['current_balance'] ?? '0').toString(),
    );
  }

  bool get isCompleted => status == 'COMPLETED' || credited;
  bool get isFailed => status == 'FAILED';
  bool get isPending => !isCompleted && !isFailed;
}
