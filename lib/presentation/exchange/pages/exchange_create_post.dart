import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/common/bloc/button/button_state.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/common/widgets/button/basic_reactive_button.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/domain/exchange/usecases/create_exchange_post.dart';
import 'package:paklan/presentation/home/bloc/user_info_display_cubit.dart';
import 'package:paklan/presentation/home/bloc/user_info_display_state.dart';
import 'package:paklan/common/bloc/photo_selection/photo_selection_cubit.dart';
import 'package:paklan/common/bloc/photo_selection/photo_selection_state.dart';
import 'package:paklan/presentation/transactions/bloc/user_type_selection_cubit.dart';
import 'package:paklan/presentation/transactions/pages/transaction_success_post.dart';


// ignore: must_be_immutable
class ExchangeCreatePost extends StatelessWidget {
  final TextEditingController _amountCon = TextEditingController();
  final ValueNotifier<List<String>> _products = ValueNotifier<List<String>>([]);
  final TextEditingController _descriptionCon = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCon = TextEditingController();
  String userId = '';
  String userFirstName = '';
  ExchangeCreatePost({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => UserTypeSelectionCubit()),
        BlocProvider(create: (context) => ButtonStateCubit()),
        BlocProvider(create: (context) => ImagePickerCubit()),
        ],
      child: MultiBlocListener(
        listeners: [
        BlocListener<ButtonStateCubit, ButtonState>(
        listener: (context, state) {
          if (state is ButtonFailureState){
                var snackbar = SnackBar(
                  content: Text(
                    state.errorMessage,
                    style: TextStyle(
                      color: Colors.white70
                    ),),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: Colors.black87,
                  showCloseIcon: true,
                  closeIconColor: Colors.white70,
                  );
                ScaffoldMessenger.of(context).showSnackBar(snackbar);
              }
          if (state is ButtonSuccessState){
            AppNavigator.pushAndRemove(context, TransactionSuccessPost());
          }
        },
        ),
        ],
        child: BlocBuilder<UserInfoDisplayCubit, UserInfoDisplayState>(
          builder: (context, state) {
            if (state is UserInfoLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is UserInfoLoaded) {
              userId = state.user.userId;
              userFirstName = state.user.displayName;
            }
            return Scaffold(
              appBar: BasicAppbar(
                title: Text(
                  "Publicar producto para trueque",
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold)
                  ),
                height: 60,
              ),
              bottomNavigationBar: BottomAppBar(
                height: 20,
                color: Colors.transparent,
                child: SizedBox(height: 10,)
                ),
              body: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      _name(context),
                      SizedBox(height: 10,),
                      _nameField(context),
                      SizedBox(height: 10,),
                      _description(context),
                      SizedBox(height: 10,),
                      _descriptionField(context),
                      SizedBox(height: 10,),
                      _typeOfProduct(context),
                      SizedBox(height: 10,),
                      _users(context),
                      SizedBox(height: 10,),
                      _photosRequest(context),
                      SizedBox(height: 10,),
                      _photoUpload(context),
                      SizedBox(height: 10,),
                      _amount(context),
                      SizedBox(height: 10,),
                      _amountField(context),
                      SizedBox(height: 10,),
                      _sendDeal(context),
                          
                    ],
                  ),
                ),
              )
              );
          }
        ),
        )
    );
    }

 Widget _amount(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(
        '¿Qué buscas a cambio por tu artículo?',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold
        ),
      ),
    );
  }

  Widget _name(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(
        '¿Qué producto estás ofreciendo?',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold
        ),
      ),
    );
  }

 Widget _photosRequest(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(
        'Sube al menos 1 foto del producto:',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold
        ),
      ),
    );
  }
  
  Widget _photoUpload(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BlocListener<ImagePickerCubit, ImagePickerState>(
                  listener: (context, state) {
                    if (state is ImagePickerErrorState){
                    ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.errorMessage), backgroundColor: Colors.red),
              );
                  }
                  },
                  child: BlocBuilder<ImagePickerCubit, ImagePickerState>(builder: (context, state){
                    if (state is ImagePickerInitialState){
                      return const Text(
                        'No se ha seleccionado ninguna imagen',
                        style: TextStyle(color: Colors.black87),
                      );
                    }
                    List<dynamic> imagesToDisplay = [];
                    if (state is ImagePickerLoadingState){
                      return const CircularProgressIndicator();
                    }
                    if (state is ImagePickerLoadedState){
                      imagesToDisplay = state.images;
                      return Column(
                        children: [
                          SizedBox(
                            height: 130,
                            child: GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: imagesToDisplay.length,
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: Image.file(
                          imagesToDisplay[index],
                          fit: BoxFit.cover,
                        ),
                      ),
                      // Delete Action Button Overlay
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => context.read<ImagePickerCubit>().deleteImage(index),
                          child: const CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close, size: 16, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${state.images.length} imagen(es) seleccionada(s)',
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ],
                      );
                    }
                    return Container();
                  }),
                ),
                
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    BlocBuilder<ImagePickerCubit, ImagePickerState> (builder: (context, state) 
                    {
                    return ElevatedButton.icon(
                      style: ButtonStyle(
                        backgroundColor: WidgetStatePropertyAll<Color>(
                          AppColors.secondBackground
                        ),
                      ),
                      onPressed: () => context.read<ImagePickerCubit>().pickCameraImage(),
                      icon: const Icon(Icons.camera_alt, color: Colors.black87,),
                      label: const Text('Cámara', style: TextStyle(color: Colors.black87),),
                    );
                    },
                    ),
                    const SizedBox(width: 10),
                      BlocBuilder<ImagePickerCubit, ImagePickerState> (builder: (context, state) {
                        return ElevatedButton.icon(
                          style: ButtonStyle(
                            backgroundColor: WidgetStatePropertyAll<Color>(
                              AppColors.secondBackground
                            ),
                          ),
                          onPressed: () => context.read<ImagePickerCubit>().pickMultipleImages(),
                          icon: const Icon(Icons.photo_library, color: Colors.black87,),
                          label: const Text('Galería', style: TextStyle(color: Colors.black87),),
                        );
                      }
                    ),
                    
                  ],
                ),
              ],
            ),
        ),
      ),
    );
  }
  Widget _descriptionField(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: TextFormField(
        maxLines: 4,
        validator: (value){
          if (value!.isEmpty || value.length<5){
            return 'El campo debe tener al menos 5 caracteres';
          }
          if(value.length>250){
            return 'El campo debe tener menos de 250 caracteres';
          }
          else{
            return null;
          }
        },
        controller: _descriptionCon,
        decoration: InputDecoration(
          hintText: "Etiqueta desgastada, no tiene pila, etc."
        ),
      ),
    );
  }
  Widget _typeOfProduct(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(
        '¿Qué tipo de producto es?',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold
        ),
      ),
    );
  }
  Widget _typeOfDealText(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(
        '¿Qué tipo de trato deseas hacer?',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold
        ),
      ),
    );
  }
  void _addProduct() {
    final value = _amountCon.text.trim();
    if (value.isEmpty || _products.value.contains(value)) return;
    _products.value = [..._products.value, value];
    _amountCon.clear();
  }

  Widget _amountField(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _amountCon,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _addProduct(),
            decoration: InputDecoration(
              hintText: "Ej. Bicicleta, consola, etc.",
              suffixIcon: IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: _addProduct,
              ),
            ),
          ),
          ValueListenableBuilder<List<String>>(
            valueListenable: _products,
            builder: (context, items, _) => Wrap(
              spacing: 8,
              children: items
                  .map((e) => Chip(
                        label: Text(e),
                        onDeleted: () => _products.value =
                            items.where((i) => i != e).toList(),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nameField(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: TextFormField(
        validator: (value){
          if (value!.isEmpty || value.length<3){
            return 'El campo debe tener al menos 3 caracteres';
          }
          if(value.length>24){
            return 'El campo debe tener menos de 25 caracteres';
          }
          else{
            return null;
          }
        },
        controller: _nameCon,
        decoration: InputDecoration(
          hintText: "Nombre del producto"
        ),
      ),
    );
  }


  Widget _description(BuildContext context){
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(
        'Describe el producto que ofreces para trueque',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold
        ),
      ),
    );
  }

  Widget _users(BuildContext context) {
    return BlocBuilder<UserTypeSelectionCubit,int>(
      builder: (context,state) {
        return Padding(
          padding: const EdgeInsets.all(13.0),
          child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            userTile(context,1,'Original'),
            const SizedBox(width: 20,),
            userTile(context,2,'Reproducción'),
          ],
                ),
        );
      }

    );
  }
  

  Expanded userTile(BuildContext context,int userIndex,String gender) {
    return Expanded(
        flex: 1,
        child: GestureDetector(
          onTap: (){
            context.read<UserTypeSelectionCubit>().selectUser(userIndex);
          },
          child: Container(
            height: 60,
            decoration: BoxDecoration(
              color: context.read<UserTypeSelectionCubit>().selectedIndex == userIndex ?
               AppColors.primaryButton : AppColors.secondBackground,
              borderRadius: BorderRadius.circular(30)
            ),
            child: Center(
              child: Text(
                gender,
                style: TextStyle(
                  color: context.read<UserTypeSelectionCubit>().selectedIndex == userIndex ?
                  AppColors.primary : Colors.black87,
                  fontWeight: FontWeight.w400,
                  fontSize: 16
                ),
              ),
            ),
          ),
        ),
      );
  }

  Widget _sendDeal(context){
        return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        child: Builder(
          builder: (context) {
            return BasicReactiveButton(
              onPressed: (){
                _addProduct();
                int image_count = context.read<ImagePickerCubit>().getCurrentImageCount();
                if (_products.value.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Agrega al menos un artículo que buscas a cambio",
                        style: TextStyle(color: Colors.white70),
                      ),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: Colors.black87,
                      showCloseIcon: true,
                      closeIconColor: Colors.white70,
                    ),
                  );
                  return;
                }
                if (_formKey.currentState!.validate() && image_count>0){
                int userType = context.read<UserTypeSelectionCubit>().selectedIndex;
                context.read<ButtonStateCubit>().execute(
                  usecase: CreateExchangePostUseCase(),
                  params: ExchangeModel(
                    sellerId: userId,
                    sellerDisplayName: userFirstName,
                    status: "Trueque",
                    name: _nameCon.text,
                    dealDetails: "Trato publicado para trueque",
                    details: _descriptionCon.text,
                    typeOfProduct: userType==1 ? 'Original' : 'Reproducción',
                    typeOfDeal: 'Envío',
                    exchangeProducts: _products.value,
                    images: context.read<ImagePickerCubit>().getCurrentImages(),
                  )
                );
              }
              else if(image_count==0){
                var snackbar = SnackBar(
                  content: Text(
                    "Debes subir al menos una foto o imagen del producto",
                    style: TextStyle(
                      color: Colors.white70
                    ),),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: Colors.black87,
                  showCloseIcon: true,
                  closeIconColor: Colors.white70,
                  );
                ScaffoldMessenger.of(context).showSnackBar(snackbar);
              }
              },
              title: 'Publicar',
            );
          }
        ),
      ),
    );
  }
}

