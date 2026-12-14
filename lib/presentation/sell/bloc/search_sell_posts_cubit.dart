import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/domain/sell/usecases/search_sell_posts.dart';
import 'package:paklan/presentation/sell/bloc/search_sell_posts_state.dart';
import 'package:paklan/service_locator.dart';

class SearchSellPostsCubit extends Cubit<SearchSellPostsState> {
  SearchSellPostsCubit(): super(SellPostInitial());

  void searchSellPosts({String ? searchVal}) async{
    emit(
      SellPostLoading()
    );

    var returnedData = await sl<SearchSellPostsUseCase>().call(params: searchVal!);

    returnedData.fold(
      (error){
        emit(
          SellPostFailed(error: error)
        );
      }, 
      (data){
        if (data.length == 0){
          emit(SellPostEmpty());
        }
        else{
        emit(
          SellPostLoaded(
            posts: data
          )
        );
        }
      }
  );
  }
  
  void resetSearch(){
    emit (SellPostInitial());
  }
}