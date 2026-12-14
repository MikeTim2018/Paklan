import 'package:paklan/domain/exchange/entity/exchange.dart';

abstract class SearchExchangePostsState {}

class ExchangePostLoaded extends SearchExchangePostsState{ 
  final List<ExchangeEntity> posts;
  ExchangePostLoaded({required this.posts});
 }

class ExchangePostLoading extends SearchExchangePostsState{}

class ExchangePostFailed extends SearchExchangePostsState{
  final String error;
  ExchangePostFailed({required this.error});
}

class ExchangePostEmpty extends SearchExchangePostsState{}

class ExchangePostInitial extends SearchExchangePostsState{}