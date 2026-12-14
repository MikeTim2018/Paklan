import 'package:dartz/dartz.dart';
import 'package:paklan/core/usecase/usecase.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/domain/exchange/repository/exchange_repository.dart';
import 'package:paklan/service_locator.dart';

class CreateExchangePostUseCase extends UseCase<Either, ExchangeModel>{
  @override
  Future <Either> call({ExchangeModel ? params}) async{
    return await sl<ExchangeRepository>().createExchangePost(params!);
  }
}