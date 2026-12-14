import 'package:paklan/domain/sell/entity/sell.dart';

abstract class SearchSellPostsState {}

class SellPostLoaded extends SearchSellPostsState{ 
  final List<SellEntity> posts;
  SellPostLoaded({required this.posts});
 }

class SellPostLoading extends SearchSellPostsState{}

class SellPostFailed extends SearchSellPostsState{
  final String error;
  SellPostFailed({required this.error});
}

class SellPostEmpty extends SearchSellPostsState{}

class SellPostInitial extends SearchSellPostsState{}