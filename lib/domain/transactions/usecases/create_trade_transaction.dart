import 'package:dartz/dartz.dart';
import 'package:paklan/core/usecase/usecase.dart';
import 'package:paklan/data/transactions/models/new_trade_transaction.dart';
import 'package:paklan/domain/transactions/repository/transaction.dart';
import 'package:paklan/service_locator.dart';

class CreateTradeTransactionUseCase extends UseCase<Either, NewTradeTransactionModel> {
  @override
  Future<Either> call({NewTradeTransactionModel? params}) async {
    return await sl<TransactionRepository>().createTradeTransaction(params!);
  }
}
