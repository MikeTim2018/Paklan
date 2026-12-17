import 'package:dartz/dartz.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/common/bloc/button/button_state.dart';

import '../../../core/usecase/usecase.dart';

class ButtonStateCubit extends Cubit<ButtonState> {
  ButtonStateCubit() : super(ButtonInitialState());


  Future<void> execute({dynamic params,required UseCase usecase }) async {
    emit(ButtonLoadingState());
    try {
      Either returnedData = await usecase.call(params: params);
      if (isClosed) return;
      returnedData.fold(
        (error) {
          emit(
            ButtonFailureState(
            errorMessage: _message(error)
          )
         );
        },
        (data) {
          emit(ButtonSuccessState());
        }
      );

    } catch (e) {
      if (isClosed) return;
      emit(
        ButtonFailureState(
          errorMessage: e.toString()
        )
      );
    }
  }

  /// Services may fail with an exception object instead of a message.
  String _message(dynamic error) {
    if (error is String) return error;
    if (error is FirebaseException) return '${error.message ?? error.code} (${error.plugin}/${error.code})';
    return error.toString();
  }
}
