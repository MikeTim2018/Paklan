import 'package:dartz/dartz.dart';
import 'package:paklan/core/usecase/usecase.dart';
import 'package:paklan/domain/transactions/repository/transaction.dart';
import 'package:paklan/service_locator.dart';

/// params: {'transactionId': String, 'data': Map<String, dynamic>}
class UpdateTradeTransactionUseCase extends UseCase<Either, Map<String, dynamic>> {
  @override
  Future<Either> call({Map<String, dynamic>? params}) async {
    return await sl<TransactionRepository>()
        .updateTradeTransaction(params!['transactionId'], Map<String, dynamic>.from(params['data']));
  }
}
