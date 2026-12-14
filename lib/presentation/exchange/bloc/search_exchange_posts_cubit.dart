import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/domain/exchange/usecases/search_exchange_posts.dart';
import 'package:paklan/presentation/exchange/bloc/search_exchange_posts_state.dart';
import 'package:paklan/service_locator.dart';

class SearchExchangePostsCubit extends Cubit<SearchExchangePostsState> {
  SearchExchangePostsCubit(): super(ExchangePostInitial());

  void searchExchangePosts({String ? searchVal}) async{
    emit(
      ExchangePostLoading()
    );

    var returnedData = await sl<SearchExchangePostsUseCase>().call(params: searchVal!);

    returnedData.fold(
      (error){
        emit(
          ExchangePostFailed(error: error)
        );
      }, 
      (data){
        if (data.length == 0){
          emit(ExchangePostEmpty());
        }
        else{
        emit(
          ExchangePostLoaded(
            posts: data
          )
        );
        }
      }
  );
  }
  
  void resetSearch(){
    emit (ExchangePostInitial());
  }
}