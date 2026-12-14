import 'package:dartz/dartz.dart';
import 'package:paklan/core/usecase/usecase.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/domain/sell/repository/sell_repository.dart';
import 'package:paklan/service_locator.dart';

class CreateSellPostUseCase extends UseCase<Either, SellModel>{
  @override
  Future <Either> call({SellModel ? params}) async{
    return await sl<SellRepository>().createSellPost(params!);
  }
}