import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_stepper/easy_stepper.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_rating/flutter_rating.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:paklan/common/bloc/button/button_state.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/common/widgets/button/basic_app_button.dart';
import 'package:paklan/common/widgets/button/custom_reactive_button.dart';
import 'package:paklan/core/configs/assets/app_images.dart';
import 'package:paklan/core/configs/assets/app_vectors.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/auth/models/user.dart';
import 'package:paklan/data/common/models/buyer.dart';
import 'package:paklan/data/common/models/seller.dart';
import 'package:paklan/data/transactions/models/status.dart';
import 'package:paklan/data/transactions/models/transaction.dart';
import 'package:paklan/domain/auth/entity/user.dart';
import 'package:paklan/domain/common/entity/buyer.dart';
import 'package:paklan/domain/common/entity/seller.dart';
import 'package:paklan/domain/common/usecases/get_buyer_profile.dart';
import 'package:paklan/domain/common/usecases/get_seller_profile.dart';
import 'package:paklan/domain/common/usecases/get_user_info.dart';
import 'package:paklan/domain/transactions/entity/status.dart';
import 'package:paklan/domain/transactions/entity/transaction.dart';
import 'package:paklan/domain/transactions/usecases/update_deal.dart';
import 'package:paklan/domain/transactions/usecases/get_transaction.dart';
import 'package:paklan/presentation/payments/pages/payment.dart';
import 'package:paklan/presentation/payments/widgets/payout_account_button.dart';
import 'package:paklan/presentation/help/widgets/help_button.dart';
import 'package:paklan/presentation/transactions/bloc/stepper_selection_cubit.dart';
import 'package:paklan/presentation/transactions/widgets/cancel_deal.dart';
import 'package:paklan/presentation/fulfillment/shipments_section.dart';
import 'package:paklan/presentation/transactions/widgets/in_person_qr.dart';
import 'package:paklan/presentation/transactions/widgets/rating.dart';
import 'package:paklan/presentation/transactions/widgets/rating_buyer.dart';
import 'package:paklan/service_locator.dart';
import 'package:rxdart/rxdart.dart';

class TransactionDetail extends StatefulWidget {
  final TransactionEntity transaction;
  
  const TransactionDetail({super.key, required this.transaction});

  @override
  State<TransactionDetail> createState() => _TransactionDetailState();
}

class _TransactionDetailState extends State<TransactionDetail> {
  // 1. Declare variables to hold the cached stream and user ID
  late final String _currentUserId;
  late final Stream<QuerySnapshot> _transactionStream;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _buyerSellerProfileStream;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _userProfileStream;
  late var _combinedStreams;
  static bool _hasRating(Map<String, dynamic> doc, String ratingKey, String messageKey) {
    final messages = doc[messageKey];
    return doc[ratingKey] != null || (messages is List && messages.isNotEmpty);
  }

  bool _sellerRated = false;
  bool _buyerRated = false;
  late var isSeller;
  
  // 2. Keep controllers here so they survive rebuilds
  final TextEditingController _cancelCon1 = TextEditingController();
  final GlobalKey<FormState> _formKeyCancel = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    // 3. Call the use case exactly ONCE here
    final Map<String, dynamic> transactionStreamMap = sl<GetTransactionUseCase>().call(
      params: TransactionModel(
        name: widget.transaction.name,
        amount: widget.transaction.amount, 
        status: widget.transaction.status, 
        sellerDisplayName: widget.transaction.sellerDisplayName, 
        buyerDisplayName: widget.transaction.buyerDisplayName, 
        transactionId: widget.transaction.transactionId,
        statusId: widget.transaction.statusId,
        typeOfProduct: widget.transaction.typeOfProduct,
        dealDetails: widget.transaction.dealDetails,
        typeOfDeal: widget.transaction.typeOfDeal,
      ),
    );
    
    // 4. Extract and safely store the results
    _currentUserId = transactionStreamMap['currentUserId'];

    isSeller = widget.transaction.sellerId == _currentUserId;

    _transactionStream = transactionStreamMap['transactionStream'];

    if (isSeller){
      _buyerSellerProfileStream = sl<GetBuyerProfileUseCase>().call(
      params: widget.transaction.buyerId,
    );

      _userProfileStream = sl<GetUserInfoUseCase>().call(
      params: widget.transaction.buyerId,
    );
    }
    else {
     _buyerSellerProfileStream = sl<GetSellerProfileUseCase>().call(
      params: widget.transaction.sellerId,
    );

     _userProfileStream = sl<GetUserInfoUseCase>().call(
      params: widget.transaction.sellerId,
    );
    }
    _combinedStreams = CombineLatestStream.combine3(_transactionStream, _buyerSellerProfileStream, _userProfileStream, 
    (QuerySnapshot transactionStreamData, DocumentSnapshot buyerProfileStreamData, DocumentSnapshot userStreamData) => [transactionStreamData, buyerProfileStreamData, userStreamData],);


  }

  @override
  void dispose() {
    // 5. Always dispose controllers to prevent memory leaks
    _cancelCon1.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The build method is now clean and only handles UI rendering
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Icon(Icons.horizontal_rule, size: 45),
      ),
      resizeToAvoidBottomInset: true,
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (context) => StepperSelectionCubit()),
          BlocProvider(create: (context) => ButtonStateCubit()),
        ],
        child: BlocListener<ButtonStateCubit, ButtonState>(
          listener: (context, state) {
            if (state is ButtonFailureState) {
              var snackbar = SnackBar(
                content: Text(
                  state.errorMessage,
                  style: const TextStyle(color: Colors.white70),
                ),
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.black87,
                showCloseIcon: true,
                closeIconColor: Colors.white70,
              );
              ScaffoldMessenger.of(context).showSnackBar(snackbar);
            }
            if (state is ButtonSuccessState) {
              var snackbar = const SnackBar(
                content: Text(
                  "¡Trato Actualizado!",
                  style: TextStyle(color: Colors.white70),
                ),
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.black87,
                showCloseIcon: true,
                closeIconColor: Colors.white70,
              );
              ScaffoldMessenger.of(context).showSnackBar(snackbar);
            }
          },
          child: Scaffold(
            appBar: BasicAppbar(
              height: 80,
              hideBack: true,
              action: HelpButton(
                kind: 'deal',
                transactionId: widget.transaction.transactionId!,
                transactionName: widget.transaction.name ?? 'Trato',
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 4. Update isoEntity to widget.isoEntity where it sits outside the StreamBuilder
                  Text(toBeginningOfSentenceCase(widget.transaction.name!) ?? ''),
                  GestureDetector(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (BuildContext context) {
                          return AlertDialog(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            title: const Text("Detalles del producto"),
                            content: Text(
                              widget.transaction.dealDetails!,
                              textAlign: TextAlign.justify,
                              style: const TextStyle(fontSize: 15, height: 1.3),
                            ),
                            actions: [
                              BasicAppButton(
                                onPressed: () => Navigator.of(context).pop(),
                                content: const Text(
                                  "Entendido",
                                  style: TextStyle(color: AppColors.primary),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.background,
                      ),
                      child: const Icon(
                        Icons.info_outline,
                        size: 20,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: const BottomAppBar(
              height: 20,
              color: Colors.transparent,
              child: SizedBox(height: 5),
            ),
            body: SingleChildScrollView(
              child: StreamBuilder<List>(
                // 7. Pass the cached stream directly
                stream: _combinedStreams,
                builder: (context, state) {
                  if (state.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (state.hasError) {
                    return const Center(
                      child: Text("Ha ocurrido un Error, porfavor intenta de nuevo."),
                    );
                  }
                  
                  StatusEntity statusEntity = state.data![0].docs.map(
                    (element) => StatusModel.fromMap(
                      element.data() as Map<String, dynamic>
                    ).toEntity()
                  ).toList()[0];
                  final statusDocs = state.data![0].docs;
                  _sellerRated = statusDocs.any((d) => _hasRating(d.data() as Map<String, dynamic>, 'sellerRating', 'completedRatingMessageForSeller'));
                  _buyerRated = statusDocs.any((d) => _hasRating(d.data() as Map<String, dynamic>, 'buyerRating', 'completedRatingMessageForBuyer'));
                  UserEntity buyerSellerEntityUser = UserModel.fromMap(
                          state.data![2].data()! as Map<String, dynamic>)
                      .toEntity();
                  late var buyerSellerProfileEntity;
                  if (!state.data![1].exists){
                    if (!isSeller){
                      buyerSellerProfileEntity = BuyerEntity(
                      totalRatingSum: 0, 
                      transactionId: '', 
                      totalRatingCount: 0, 
                      averageRating: 0.0, 
                      lastRatingMessage: '', 
                      updatedDate: ''
                    );
                    }
                    else {
                      buyerSellerProfileEntity = SellerEntity(
                      totalRatingSum: 0, 
                      transactionId: '', 
                      totalRatingCount: 0, 
                      averageRating: 0.0, 
                      lastRatingMessage: '', 
                      updatedDate: ''
                    );
                    }
                  }
                  else{
                    if (!isSeller){
                      buyerSellerProfileEntity = BuyerModel.fromMap(
                          state.data![1].data()! as Map<String, dynamic>)
                      .toEntity();
                    }
                    else {
                      buyerSellerProfileEntity = SellerModel.fromMap(
                          state.data![1].data()! as Map<String, dynamic>)
                      .toEntity();
                    }
                  }
                  return BlocBuilder<StepperSelectionCubit, int>(
                      builder: (context, stepperState){
                      // 0 Enviado, 1 Confirmado, 2 Pagado, 3 Verificación Paklan, 4 Completado
                      if(statusEntity.paymentDone!){
                        context.read<StepperSelectionCubit>().selectStep(5);
                      }
                      else if(statusEntity.paymentTransferred!){
                        context.read<StepperSelectionCubit>().selectStep(3);
                      }
                      else if (statusEntity.buyerConfirmation! && statusEntity.sellerConfirmation!){
                        context.read<StepperSelectionCubit>().selectStep(2);
                      }
                      else{
                        context.read<StepperSelectionCubit>().selectStep(1);
                      }
                      double transactionAmount = double.parse(widget.transaction.amount!);
                      return SingleChildScrollView(
                        child: Column(
                          children: [
                            StepperDeal(inPerson: widget.transaction.typeOfDeal == 'En persona'),
                              SizedBox(height: 10,),
                            Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: SizedBox(
                      height: MediaQuery.sizeOf(context).height*0.3, // Taller display canvas optimized for detailed product views
                      width: double.infinity,
                      child: Card(
                        elevation: 6,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(
                            children: [
                              // Gallery Viewer Layer
                              GestureDetector(
                                onTap: () {
                   if (widget.transaction.images != null && widget.transaction.images!.isNotEmpty) {
                     showDialog(
        context: context,
        barrierDismissible: true, 
        barrierColor: Colors.black87, 
        builder: (BuildContext context) {
          return Dialog(
                  backgroundColor: Colors.transparent,
                  insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // 1. Core Popup Card Container
                      Container(
                        width: double.infinity,
                        height: MediaQuery.of(context).size.height * 0.6, 
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          color: Colors.black,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: PageView.builder(
                            itemCount: widget.transaction.images!.length,
                            controller: PageController(viewportFraction: 1.0),
                            itemBuilder: (context, imageIndex) {
                              return InteractiveViewer(
                                clipBehavior: Clip.none,
                                minScale: 1.0,
                                maxScale: 4.0, 
                                child: Image(
                                  image: NetworkImage(widget.transaction.images![imageIndex]),
                                  fit: BoxFit.contain, 
                                ),
                              );
                            },
                          ),
                        ),
                      ),
      
                      // 2. Clear Close Action Trigger (Top Right corner) - inside the Stack
                      Positioned(
                        top: 12,
                        right: 12,
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: const CircleAvatar(
                            radius: 20,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close, size: 22, color: Colors.white),
                          ),
                        ),
                      ),
      
                      // 3. Pinch Hint text overlay (Bottom Center) - inside the Stack
                      const Positioned(
                        bottom: 16,
                        child: IgnorePointer(
                          child: Row(
                            children: [
                              Icon(Icons.zoom_in, size: 16, color: Colors.white60),
                              SizedBox(width: 6),
                              Text(
                                "Pellizca para hacer zoom",
                                style: TextStyle(color: Colors.white60, fontSize: 13),
                              ),
                              SizedBox(width: 12,),
                              Icon(Icons.swipe_left, size: 16, color: Colors.white60),
                              Icon(Icons.swipe_right, size: 16, color: Colors.white60)
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
    
                        },
                      );
                    }
                  },
                child:SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: (widget.transaction.images == null || widget.transaction.images!.isEmpty)
                    ? const Image(
                        image: AssetImage(AppImages.userLogo),
                        fit: BoxFit.cover,
                      )
                    : PageView.builder(
                        itemCount: widget.transaction.images!.length,
                        controller: PageController(viewportFraction: 1.0),
                        itemBuilder: (context, imageIndex) {
                          return Image(
                            image: NetworkImage(widget.transaction.images![imageIndex]),
                            fit: BoxFit.cover,
                          );
                        },
                      ),
              ),
            ),

                              // Product Condition Corner Band Layer
                              Positioned(
                                top: 6,
                                left: -20,
                                child: Transform.rotate(
                                  angle: -0.785398, // -45 Degrees rotation angle
                                  child: Container(
                                    width: 100,
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    decoration: BoxDecoration(
                                      color: (widget.transaction.typeOfProduct == 'Original')
                                          ? Colors.green.withValues(alpha: 0.95)
                                          : Colors.orange.withValues(alpha: 0.95),
                                      boxShadow: const [
                                        BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
                                      ],
                                    ),
                                    child: Text(
                                      widget.transaction.typeOfProduct == 'Reproducción' ? 'Repro' : 'Original',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Swipe Navigation Indicator (Only visible if multi-image array populates)
                              if (widget.transaction.images != null && widget.transaction.images!.length > 1)
                                Positioned(
                                  bottom: 12,
                                  right: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.swipe_left, size: 16, color: Colors.white70),
                                        SizedBox(width: 4),
                                        Icon(Icons.swipe_right, size: 16, color: Colors.white70),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 5),
                  GestureDetector(
                                       onTap: () {
                                        showModalBottomSheet(
                                                        context: context,
                                                        shape: const RoundedRectangleBorder(
                                                          borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
                                                        ),
                                                        builder: (modalContext) {
                                                          return Container(
                                                            height: 400,
                                                            width: double.infinity,
                                                            padding: const EdgeInsets.all(5.0),
                                                            child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 5,
                                            margin: const EdgeInsets.only(bottom: 15),
                                            decoration: BoxDecoration(
                                              color: Colors.grey[300],
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                          Text(
                                            buyerSellerEntityUser.displayName,
                                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                          ),
                                          Text(buyerSellerEntityUser.email, style: const TextStyle(fontSize: 15, color: Colors.grey),),
                                          const SizedBox(height: 10),
                                          Container(
                                                                height: 100,
                                                                width: 100,
                                                                decoration: BoxDecoration(
                                                                  image: DecorationImage(
                                                                    image: buyerSellerEntityUser.photoLink.isEmpty ? 
                                                                    const AssetImage(
                                                                      AppImages.userLogo
                                                                    ) : NetworkImage(
                                                                      buyerSellerEntityUser.photoLink,
                                                                    ),
                                                                    fit: BoxFit.cover
                                                                  ),
                                                                  color: Colors.white,
                                                                  shape: BoxShape.circle,
                                                                  border: BoxBorder.all(
                                                                  color: buyerSellerEntityUser.active ? 
                                                                  Colors.greenAccent[200]!
                                                                  :Colors.yellowAccent[400]!
                                                                  ,
                                                                  width: 1.5
                                                                )
                                                                ),
                                           ),
                                          const SizedBox(height: 10),
                                          StarRating(
                                                    borderColor: Colors.amberAccent,
                                                    size: 25,
                                                    rating: buyerSellerProfileEntity.averageRating,
                                                    allowHalfRating: true,
                                                    
                                                   ),
                                          Text(
                                            "Rating Promedio: ${buyerSellerProfileEntity.averageRating.toStringAsFixed(1)}",
                                            maxLines: 2,
                                            
                                            ),
                                          const SizedBox(height: 5),
                                          Text("Total de Ratings: ${buyerSellerProfileEntity.totalRatingCount}"),
                                          const SizedBox(height: 5),
                                          Text(
                                            "Último Mensaje de Rating:\n ${buyerSellerProfileEntity.lastRatingMessage}",
                                            maxLines: 2,),
                                        ],
                                      ),
                                                          );
                                                        }
                                        );
                                       },
                                       child: Row(
                                         children: [
                                          SizedBox(width: 15,),
                                           Container(
                                                                height: 60,
                                                                width: 60,
                                                                decoration: BoxDecoration(
                                                                  image: DecorationImage(
                                                                    image: buyerSellerEntityUser.photoLink.isEmpty ? 
                                                                    const AssetImage(
                                                                      AppImages.userLogo
                                                                    ) : NetworkImage(
                                                                      buyerSellerEntityUser.photoLink,
                                                                    ),
                                                                    fit: BoxFit.cover
                                                                  ),
                                                                  color: Colors.white,
                                                                  shape: BoxShape.circle,
                                                                  border: BoxBorder.all(
                                                                  color: buyerSellerEntityUser.active ? 
                                                                  Colors.greenAccent[200]!
                                                                  :Colors.yellowAccent[400]!
                                                                  ,
                                                                  width: 1.5
                                                                )
                                                                ),
                                           ),
                                           SizedBox(width: 10,),
                                           Column(
                                             children: [
                                               Row(
                                                 children: [
                                                   SizedBox(
                                                        width: 120,
                                                        child: Text(
                                                          buyerSellerEntityUser.displayName,
                                                          style: TextStyle(fontSize: 15, overflow: TextOverflow.ellipsis, decoration: TextDecoration.underline),
                                                          ),
                                                                                         ),
                                                    Text("(${buyerSellerProfileEntity.totalRatingCount})", style: TextStyle(fontSize: 15, overflow: TextOverflow.ellipsis),),
                                                 ],
                                               ),
                                              SizedBox(height: 5,),
                                              Row(
                                                children: [
                                                  StarRating(
                                                    borderColor: Colors.amberAccent,
                                                    size: 15,
                                                    rating: buyerSellerProfileEntity.averageRating,
                                                    allowHalfRating: true,
                                                    
                                                   ),
                                                                                         Text(
                                                    buyerSellerProfileEntity.averageRating.toStringAsFixed(1),
                                                    style: TextStyle(fontSize: 15, overflow: TextOverflow.ellipsis),
                                                                                         ),
                                                ],
                                              ),
                                             ],
                                           ),
                                         ],
                                       ),
                                              ),
                            
                            SizedBox(height: 15,),
                            ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Container(
          width: MediaQuery.sizeOf(context).width/1.1,
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(23), // Matches ClipRRect bounds perfectly
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(10.0),
                    child: Text(
                      "Detalle del trato",
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                 // Interactive Info Icon
                 GestureDetector(
                   onTap: () {
                     showDialog(
                       context: context,
                       builder: (BuildContext context) {
                         return AlertDialog(
                           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                           title: const Text("Nota de Información"),
                           content: Text(
                                     statusEntity.details!,
                                     textAlign: TextAlign.justify,
                                     style: const TextStyle(fontSize: 15, height: 1.3),
                                   ),
                           actions: [
                             BasicAppButton(
                                       onPressed: () => Navigator.of(context).pop(),
                                       content: const Text("Entendido", 
                                       style: TextStyle(color: AppColors.primary)),
                                         ),
                                       ],
                                         );
                                       },
                                     );
                                   },
                                       child: Container(
                                         padding: const EdgeInsets.all(4), // Increases tap target size slightly
                                         decoration: BoxDecoration(
                                           shape: BoxShape.circle,
                                           color: Colors.transparent, // Subtle background bubble
                                         ),
                                         child: const Icon(
                                           Icons.info_outline,
                                           size: 20,
                                           color: Colors.black54,
                                         ),
                                       ),
                                     ),
                                   ],
                                 ),
      
              // 2. Structured Information Blocks
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    
                    Text("Modo: ${widget.transaction.typeOfDeal}",
                      style: const TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 12),
                    Row(
                     children: [
                       Text(
                         "Total a pagar: \$${(transactionAmount + double.parse(widget.transaction.fee!)).toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d{1,2})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')} mxn",
                         style: const TextStyle(
                           fontSize: 18,
                           fontWeight: FontWeight.bold,
                         ),
                       ),
                       const SizedBox(width: 8),
                       
                       // Interactive Info Icon
                       GestureDetector(
                         onTap: () {
                           showDialog(
                             context: context,
                             builder: (BuildContext context) {
                               return AlertDialog(
                                 shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                 title: const Text("Desglose del Precio"),
                                 content: Column(
                                   mainAxisSize: MainAxisSize.min, // Wraps content tightly
                                   crossAxisAlignment: CrossAxisAlignment.start,
                                   children: [
                                     // Breakdown 1: Agreed Amount
                                     Text(
                                       "• Monto acordado: \$${widget.transaction.amount!.replaceAllMapped(RegExp(r'(\d{1,2})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')} mxn",
                                       style: const TextStyle(fontSize: 16, color: Colors.black87),
                                     ),
                                     const SizedBox(height: 12),
                                     
                                     // Breakdown 2: shipping, IVA and Paklan fee
                                     Text(
                                       _feeBreakdownText(widget.transaction),
                                       style: const TextStyle(fontSize: 16, color: Colors.black87),
                                     ),
                                   ],
                                 ),
                                 actions: [
                                   BasicAppButton(
                                             onPressed: () => Navigator.of(context).pop(),
                                             content: const Text("Entendido", 
                                             style: TextStyle(color: AppColors.primary)),
                                               ),
                                             ],
                                               );
                                             },
                                           );
                                         },
                                             child: Container(
                                               padding: const EdgeInsets.all(4), // Increases tap target size slightly
                                               decoration: BoxDecoration(
                                                 shape: BoxShape.circle,
                                                 color: Colors.transparent, // Subtle background bubble
                                               ),
                                               child: const Icon(
                                                 Icons.info_outline,
                                                 size: 20,
                                                 color: Colors.black54,
                                               ),
                                             ),
                                           ),
                                         ],
                                       ),
                                       const SizedBox(height: 16),
                                     ],
                                   ),
                                 ),
        
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Divider(),
        ),
        
        // 4. Action Blocks Section Flow
        const SizedBox(height: 10),
        const Center(
          child: Text(
            "Acciones a realizar",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 20.0),
          child: Column(
            children: [
              actions(context, statusEntity, _currentUserId, widget.transaction),
              if (widget.transaction.typeOfDeal != 'En persona' && statusEntity.paymentTransferred! && !statusEntity.cancelled!)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ShipmentsSection(
                    kind: 'deal',
                    transactionId: widget.transaction.transactionId!,
                    currentUserId: _currentUserId,
                  ),
                ),
            ],
          ),
                ),
              ],
            ),
          ),
        ),
        
                          ],
                        ),
                      );
                  }
                    );
                  },
                  ),
            ),
            ),
        )
          ),
    );
  }


String _feeBreakdownText(TransactionEntity t) {
  String money(num v) => '\$${v.toStringAsFixed(2)} mxn';
  final b = t.feeBreakdown;
  if (b == null) {
    return "• Comisión Paklan: ${money(double.tryParse(t.fee ?? '') ?? 0)}";
  }
  final shipping = (b['shipping'] ?? 0) as num;
  final ivaPct = ((b['ivaRate'] ?? 0.16) as num) * 100;
  final lines = <String>[
    if (shipping > 0) "• Envío: ${money(shipping)}",
    "• IVA (${ivaPct.toStringAsFixed(0)}%): ${money((b['iva'] ?? 0) as num)}",
    "• Comisión Paklan (10%, Stripe incluido): ${money((b['paklan'] ?? 0) as num)}",
  ];
  return lines.join('\n');
}

Widget actions(BuildContext context, StatusEntity state, String currentUserId, TransactionEntity transaction){
  final String currentUser = currentUserId == state.buyerId ? 'Comprador' : 'Vendedor';
  final bool inPerson = transaction.typeOfDeal == 'En persona';
  if(state.cancelled!){
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Text(
        "No hay acciones disponibles a realizar, el trato ya está cancelado",
        style: TextStyle(fontSize: 16),
        ),
    );
  }
  if(state.status == 'Completado'){
    final bool canRate = currentUser == 'Comprador' ? !_sellerRated : !_buyerRated;
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Column(
        children: [
          Text(
            inPerson
                ? (currentUser == 'Comprador'
                    ? "La entrega en persona fue confirmada y el pago fue liberado al vendedor. El trato quedó completado."
                    : "La entrega en persona fue confirmada y el pago fue transferido a tu cuenta. El trato quedó completado.")
                : currentUser == 'Comprador'
                ? "Paklan te entregó el producto y el pago fue liberado al vendedor. El trato quedó completado."
                : "Paklan entregó el producto al comprador y el pago fue transferido a tu cuenta. El trato quedó completado.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          if (canRate) ...[
            SizedBox(height: 10,),
            currentUser == 'Comprador' ? calificarVendedor(context, state) : calificarUsuario(context, state),
          ],
          if (currentUser == 'Vendedor') ...[
            SizedBox(height: 10,),
            const PayoutAccountButton(),
          ],
        ],
      ),
    );
  }
  if(state.status == 'En entrega'){
    final bool canRateBuyer = currentUser == 'Vendedor' && !_buyerRated;
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Column(
        children: [
          Text(
            currentUser == 'Comprador'
                ? "Paklan verificó el producto, recibió tu visto bueno y liberó el pago al vendedor. Paklan te enviará el producto a tu dirección; cuando te sea entregado el trato quedará completado y podrás calificar al vendedor."
                : "Paklan verificó tu producto y el pago fue transferido a tu cuenta. El trato quedará completado cuando Paklan entregue el producto al comprador. Mientras tanto ya puedes calificar al comprador.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          if (canRateBuyer) ...[
            SizedBox(height: 10,),
            calificarUsuario(context, state),
          ],
          if (currentUser == 'Vendedor') ...[
            SizedBox(height: 10,),
            const PayoutAccountButton(),
          ],
        ],
      ),
    );
  }
  if(state.status == 'Liberar'){
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Column(
        children: [
          Text(
            inPerson
                ? (currentUser == 'Comprador'
                    ? "Entrega confirmada. Estamos liberando el pago al vendedor."
                    : "Entrega confirmada. Estamos transfiriendo el pago a tu cuenta de cobro; si aún no la has configurado, hazlo para recibir el dinero.")
                : currentUser == 'Comprador'
                ? "Paklan verificó el producto y recibió tu visto bueno. Estamos liberando el pago al vendedor."
                : "Paklan verificó tu producto. Estamos transfiriendo el pago a tu cuenta de cobro; si aún no la has configurado, hazlo para recibir el dinero.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          if (currentUser == 'Vendedor') ...[
            SizedBox(height: 10,),
            const PayoutAccountButton(),
          ],
        ],
      ),
    );
  }
  if(state.paymentTransferred! && inPerson){
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Column(
        children: [
          Text(
            currentUser == 'Comprador'
                ? "Tu pago está resguardado por Paklan. Cuando recibas el producto en persona, muestra este código QR al vendedor para liberar el pago."
                : "El pago está resguardado por Paklan. Entrega el producto y escanea el código QR del comprador para recibir el pago.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          SizedBox(height: 12,),
          if (currentUser == 'Comprador')
            BuyerReleaseQr(transactionId: transaction.transactionId!)
          else ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryButton,
                minimumSize: Size(200, 50),
              ),
              icon: Icon(Icons.qr_code_scanner, color: Colors.white),
              label: Text("Escanear QR", style: TextStyle(color: Colors.white),),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(builder: (_) => const ScanReleaseQrPage()),
              ),
            ),
            SizedBox(height: 10,),
            const PayoutAccountButton(hint: "Para recibir el dinero necesitas una cuenta de cobro."),
          ],
        ],
      ),
    );
  }
  if(state.paymentTransferred!){
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Column(
        children: [
          Text(
            currentUser == 'Comprador'
                ? "Tu pago está resguardado por Paklan. El vendedor enviará el producto al Centro de verificación Paklan; ahí lo revisaremos, te enviaremos fotos y videos para tu visto bueno y, una vez aprobado, liberaremos el pago y te lo enviaremos a tu dirección."
                : "Tu trato está en revisión por Administración. Paklan te dará una guía prepagada para enviar el producto al Centro de verificación Paklan; una vez recibido y verificado, se liberarán los recursos.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          if (currentUser == 'Vendedor') ...[
            SizedBox(height: 10,),
            const PayoutAccountButton(hint: "Para recibir el dinero necesitas una cuenta de cobro."),
          ],
        ],
      ),
    );
  }
  if(currentUser == 'Comprador' && state.buyerConfirmation! && state.sellerConfirmation!){
    return Column(
      children: [
        Text("Proceder a pagar la cantidad acordada",
        style: TextStyle(
          fontSize: 16
        ),),
        SizedBox(height: 5,),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton(
            style:  ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryButton,
               minimumSize: Size(
                120,
                50
               ),
             ),
             child: Text(
                    "Pagar",
                    style: TextStyle(color: Colors.white),
                    ),
              onPressed: () {
                Navigator.of(context).push(
                                    CupertinoSheetRoute<void>(
                                     scrollableBuilder: (BuildContext context, ScrollController controller) {
      WidgetBuilder widgetBuilder = (BuildContext context) => Payment(
                                      transaction: transaction,
                                      status: state,
                                      );
      return widgetBuilder(context);
    },
                                    ),
                                    );
              }
              ),
              ElevatedButton(
            style:  ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
               minimumSize: Size(
                120,
                50
               ),
             ),
              child: Text(
                    "Cancelar",
                    style: TextStyle(color: Colors.white),
                    ),
              onPressed: () {
                Navigator.of(context).push(
                                    CupertinoSheetRoute<void>(
                                     scrollableBuilder: (BuildContext context, ScrollController controller) {
      WidgetBuilder widgetBuilder = (BuildContext context) => CancelDeal(
                                      transaction: transaction,
                                      status: state,
                                      currentUserId: currentUserId,
                                      );
      return widgetBuilder(context);
    },
                                    ),
                                    );
              }
              ),
          ],
        )
      ],
    );
  }
  if(currentUser == 'Vendedor' && state.buyerConfirmation! && state.sellerConfirmation!){
    return Column(
      children: [
        Text("El comprador está en proceso de pago...",
        style: TextStyle(
          fontSize: 16
        ),),
        SizedBox(height: 5,),
        
      ],
    );
  }
  if((currentUser == 'Comprador' && state.buyerConfirmation!) || (currentUser == 'Vendedor' && state.sellerConfirmation!)){
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Text(
        "No hay acciones de tu parte, hay que esperar a que la otra parte acepte el trato",
        style: TextStyle(
          fontSize: 16
        ),
        ),
      
      );
  
  }
  if((currentUser == 'Comprador' && !state.buyerConfirmation!) || (currentUser == 'Vendedor' && !state.sellerConfirmation!)){
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Builder(
              builder: (context) {
            return CustomReactiveButton(
                                color: AppColors.primaryButton,
                                title: "Aceptar Trato",
                                onPressed: (){
                                    context.read<ButtonStateCubit>().execute(
                                          usecase: UpdateDealUseCase(),
                                          params: StatusModel(
                                              status: "Aceptado", 
                                              details: "Trato aceptado por $currentUser .\nRecuerda que tienes 8 días para concretar el trato, de lo contrario se cancelará por sistema.", 
                                              buyerConfirmation: currentUser == 'Comprador' ? true:state.buyerConfirmation, 
                                              sellerConfirmation: currentUser == 'Vendedor' ? true:state.sellerConfirmation, 
                                              transactionId: state.transactionId, 
                                              buyerId: state.buyerId, 
                                              sellerId: state.sellerId, 
                                              paymentDone: state.paymentDone, 
                                              paymentTransferred: state.paymentTransferred, 
                                              reimbursementDone: state.reimbursementDone, 
                                              cancelled: state.cancelled, 
                                              statusId: state.statusId,
                                          )
                                        );
                                  
                                },
                                );
              }
            ),
            Builder(
              builder: (context) {
                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      minimumSize: Size(50, 50),
                      backgroundColor: Colors.redAccent,
                       ),
                  child: Text(
                     "Rechazar Trato",
                     style: const TextStyle(
                       color: Colors.white,
                       fontWeight: FontWeight.w400
                     ),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context, 
                      builder: (innerContext) => 
                      BlocProvider.value(
                    value: context.read<ButtonStateCubit>(),
                    child: AlertDialog(
        title: const Text('¿Quieres Cancelar el Trato?'),
        content: Text("Cancelar el trato notificará al vendedor/comprador"),
        actions: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                         minimumSize: Size(50, 50),
                        ),
                  child: Text(
                     "Regresar",
                     style: const TextStyle(
                       color: Colors.white,
                       fontWeight: FontWeight.w400
                     ),
                  ),
                  onPressed: () => Navigator.pop(innerContext)
                      ),
                      VerticalDivider(width: 10,),
                      CustomReactiveButton(
                                        color: Colors.redAccent,
                                        title: "Rechazar",
                                        onPressed: (){
                                          context.read<ButtonStateCubit>().execute(
                                          usecase: UpdateDealUseCase(),
                                          params: StatusModel(
                                              status: "Cancelado", 
                                              details: "Trato Cancelado por $currentUser", 
                                              buyerConfirmation: state.buyerConfirmation, 
                                              sellerConfirmation: state.sellerConfirmation, 
                                              transactionId: state.transactionId, 
                                              buyerId: state.buyerId, 
                                              sellerId: state.sellerId, 
                                              paymentDone: state.paymentDone, 
                                              paymentTransferred: state.paymentTransferred, 
                                              reimbursementDone: state.reimbursementDone, 
                                              cancelled: true, 
                                              statusId: state.statusId,
                                              cancelledBy: currentUserId,
                                          )
                                        );
                                        Navigator.pop(innerContext);
                                        },
                                        ),
                                        ],
      )
                      
                    ) );
                  },
                );
              
              
              }
            ),
          ],
        ),
        SizedBox(height: 15,),
        
      ],

    );
  }
  return Column();
}


  Form reasonToCancelForm(BuildContext context) {
    return Form(
        key: _formKeyCancel,
        child: TextFormField(
        controller: _cancelCon1,
        keyboardType: TextInputType.multiline,
        maxLines: null,
        validator: (value){
        if (value!.isEmpty){
          return 'El campo no debe estar vacío';
        }
        if (value.length>150){
          return 'El Campo no debe exceder los 150 caracteres';
        }
        if (value.length<5){
          return 'El Campo debe ser mayor a 5 caracteres';
        }
        else{
          return null;
        }
                },
            
          ),
      );
  }

Builder calificarVendedor(BuildContext mainContext, StatusEntity state) {
  return Builder(
            builder: (mainContext) {
              return ElevatedButton(
                style: ElevatedButton.styleFrom(
                    minimumSize: Size(120, 50),
                    backgroundColor: AppColors.primaryButton,
                     ),
                child:  Row(
                children: [
                  Text(
                    "Calificar Vendedor",
                    style: TextStyle(color: Colors.white),
                    ),
                    SizedBox(width: 5,),
                    Icon(Icons.rate_review_sharp)
                ],
              ),
                onPressed: () {
                              Navigator.of(mainContext).push(
                              CupertinoSheetRoute<void>(
                              scrollableBuilder: (BuildContext context, ScrollController controller) {
      WidgetBuilder widgetBuilder = (BuildContext context) => Rating(
                              transaction: widget.transaction,
                              status: state,
                              currentUserId: "Comprador",
                              );
      return widgetBuilder(context);
    },
                            ),
                            );
                              }
                    
                 );
                },
              );
            
            
            }
  
  Builder calificarUsuario(BuildContext mainContext, StatusEntity state) {
  return Builder(
            builder: (mainContext) {
              return ElevatedButton(
                style: ElevatedButton.styleFrom(
                    minimumSize: Size(120, 50),
                    backgroundColor: AppColors.primaryButton,
                     ),
                child:  Row(
                children: [
                  Text(textAlign: TextAlign.center,
                    "Calificar Usuario",
                    style: TextStyle(color: Colors.white,),
                    ),
                    SizedBox(width: 5,),
                    Icon(Icons.rate_review_sharp)
                ],
              ),
                onPressed: () {
                              Navigator.of(mainContext).push(
                              CupertinoSheetRoute<void>(
                              scrollableBuilder: (BuildContext context, ScrollController controller) {
      WidgetBuilder widgetBuilder = (BuildContext context) => RatingBuyer(
                              transaction: widget.transaction,
                              status: state,
                              currentUserId: "Comprador",
                              );
      return widgetBuilder(context);
    },
                            ),
                            );
                              }
                    
                 );
                },
              );
            
            
            }
}



class StepperDeal extends StatelessWidget {
  final bool inPerson;
  const StepperDeal({
    super.key,
    this.inPerson = false,
  });

  @override
  Widget build(BuildContext context) {
    return EasyStepper(
      stepRadius: 20.0,
      borderThickness: 2.0,
      padding: const EdgeInsets.symmetric(horizontal: 9.0),
      activeStepBackgroundColor: AppColors.primary,
      unreachedStepBackgroundColor: AppColors.secondBackground,
      finishedStepBackgroundColor: Colors.green[200],
      activeStep: context.read<StepperSelectionCubit>().selectedIndex,
      direction: Axis.horizontal,
       steps: [
        EasyStep(
          enabled: false,
          customStep: ClipRRect(
            borderRadius: BorderRadiusGeometry.circular(15),
            child: Opacity(
              opacity: context.read<StepperSelectionCubit>().selectedIndex >= 0 ? 1 : 0.3,
              child: SvgPicture.asset(
                AppVectors.check,
                height: 38,
                width: 38,
              ),
              ),
          ),
          customTitle: const Text(
              softWrap: true,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              "Trato\n Envíado",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500
              ),
              ),
          ),
                        
          EasyStep(
          enabled: false,
          customStep: ClipRRect(
            borderRadius: BorderRadiusGeometry.circular(15),
            child: Opacity(
              opacity: context.read<StepperSelectionCubit>().selectedIndex >= 1 ? 1 : 0.3,
              child: SvgPicture.asset(
                AppVectors.handshake,
                height: 38,
                width: 38,
              ),
              ),
          ),
          customTitle: const Text(
            "Trato\n Confirmado",
            maxLines: 2,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500
              )
            )
          ),
    
          EasyStep(
          icon: const Icon(CupertinoIcons.bitcoin_circle_fill),
          enabled: false,
          customStep: ClipRRect(
            borderRadius: BorderRadiusGeometry.circular(15),
            child: Opacity(
              opacity: context.read<StepperSelectionCubit>().selectedIndex >= 2 ? 1 : 0.3,
              child: SvgPicture.asset(
                AppVectors.pay,
                height: 38,
                width: 38,
              ),
              ),
          ),
          customTitle: const Text(
            "Trato\n Pagado",
            maxLines: 2,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500
              )
            )
          ),
    
          EasyStep(
          enabled: false,
          customStep: Opacity(
            opacity: context.read<StepperSelectionCubit>().selectedIndex >= 3 ? 1 : 0.3,
            child: const Icon(Icons.verified_user_outlined, size: 32),
          ),
          customTitle: Text(
            inPerson ? "Entrega\n en persona" : "Centro de\n verificación",
            maxLines: 2,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500
              )
            )
          ),

          EasyStep(
          enabled: false,
          customStep: ClipRRect(
            borderRadius: BorderRadiusGeometry.circular(15),
            child: Opacity(
              opacity: context.read<StepperSelectionCubit>().selectedIndex >= 4 ? 1 : 0.3,
              child: SvgPicture.asset(
                AppVectors.finish,
                height: 38,
                width: 38,
              ),
              ),
          ),
          customTitle: const Text(
            "Trato\n Completado",
            maxLines: 2,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500
              )
            )
          ),
       ]
       );
  }
}