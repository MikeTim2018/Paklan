import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_multi_select_items/flutter_multi_select_items.dart';
import 'package:paklan/common/bloc/bottom_nav_bar/bottom_nav_cubit.dart';
import 'package:paklan/common/widgets/image_gallery.dart';
import 'package:paklan/core/configs/assets/app_images.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/in_search_of/models/in_search_of.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/domain/exchange/entity/exchange.dart';
import 'package:paklan/data/transactions/models/trade_transaction.dart';
import 'package:paklan/presentation/transactions/pages/trade_transaction_detail.dart';
import 'package:paklan/domain/transactions/entity/trade_transaction.dart';
import 'package:paklan/presentation/exchange/pages/exchange_detail.dart';
import 'package:paklan/presentation/exchange/pages/exchange_home.dart';
import 'package:paklan/data/transactions/models/transaction.dart';
import 'package:paklan/domain/sell/entity/sell.dart';
import 'package:paklan/presentation/sell/pages/sell_detail.dart';
import 'package:paklan/presentation/sell/pages/sell_home.dart';
import 'package:paklan/domain/in_search_of/entity/in_search_of.dart';
import 'package:paklan/domain/transactions/entity/transaction.dart';
import 'package:paklan/presentation/in_search_of/pages/in_search_of_detail.dart';
import 'package:paklan/presentation/in_search_of/pages/in_search_of_home.dart';
import 'package:paklan/presentation/transactions/bloc/status_filter_selection_cubit.dart';
import 'package:paklan/presentation/transactions/pages/transaction_detail.dart';
import 'package:intl/intl.dart' show toBeginningOfSentenceCase;
import 'package:rxdart/rxdart.dart';

class TransactionDisplay extends StatefulWidget {
  final Stream<QuerySnapshot> transactionsStream;
  final Stream<QuerySnapshot> isoPostsStream;
  final Stream<QuerySnapshot> sellPostsStream;
  final Stream<QuerySnapshot> exchangePostsStream;
  final Stream<QuerySnapshot> tradeTransactionsStream;
  final String currentUserId;
  
  const TransactionDisplay({
    super.key,
    required this.transactionsStream,
    required this.isoPostsStream,
    required this.currentUserId,
    required this.sellPostsStream,
    required this.exchangePostsStream,
    required this.tradeTransactionsStream,
  });

  @override
  State<TransactionDisplay> createState() => _TransactionDisplayState();
}

class _TransactionDisplayState extends State<TransactionDisplay> 
    with AutomaticKeepAliveClientMixin {
  late final ScrollController _scrollController;
  late final ScrollController _isoScrollController;
  late final MultiSelectController<String> _multicontroller;
  late final Stream<List<QuerySnapshot>> _combinedStreams;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _multicontroller = MultiSelectController<String>();
    _isoScrollController = ScrollController();
    _combinedStreams = CombineLatestStream.combine5(
      widget.transactionsStream,
      widget.isoPostsStream,
      widget.sellPostsStream,
      widget.exchangePostsStream,
      widget.tradeTransactionsStream,
      (QuerySnapshot transactionStreamData, QuerySnapshot isoStreamData, QuerySnapshot sellPostsStreamData, QuerySnapshot exchangePostsStreamData, QuerySnapshot tradeStreamData) => 
        [transactionStreamData, isoStreamData, sellPostsStreamData, exchangePostsStreamData, tradeStreamData],
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _isoScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => StatusFilterSelectionCubit()),
          ],
          child: StreamBuilder<List<QuerySnapshot<Object?>>>(
                stream: _combinedStreams,
                builder: (context, state){
                if (!state.hasData && state.connectionState == ConnectionState.waiting){
                  return SizedBox(
                    height: 400,
                    child: Container(
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator()
                      ),
                  );
                }
                if (state.hasError){
                  return SizedBox(
                    height: 400,
                    child: Container(
                      alignment: Alignment.center,
                      child: Text(
                        "Ha ocurrido un error, por favor intenta más tarde.",
                        style: TextStyle(
                          fontSize: 24
                        ),
                      ),
                    ),
                  );
                }
                if (!state.hasData){
                  return SizedBox(
                       height: 400,
                       child: Container(
                         alignment: Alignment.center,
                         child: const CircularProgressIndicator()
                       ),
                     );
                }
                List<InSearchOfEntity> listISOPosts = state.data![1].docs.map(
                          (element) => InSearchOfModel.fromMap(element.data() as Map<String, dynamic>).toEntity()
                          ).toList();
                List<SellEntity> listSellPosts = state.data![2].docs.map(
                          (element) => SellModel.fromMap(element.data() as Map<String, dynamic>).toEntity()
                          ).toList();
                List<ExchangeEntity> listExchangePosts = state.data![3].docs.map(
                          (element) => ExchangeModel.fromMap(element.data() as Map<String, dynamic>).toEntity()
                          ).toList();
                List<TradeTransactionEntity> listTrades = state.data![4].docs.map(
                          (element) => TradeTransactionModel.fromMap(element.data() as Map<String, dynamic>).toEntity()
                          ).toList();
                if (state.data == null || state.data![0].docs.isEmpty){
                  return Column(
                    children: [
                      SectionTradeTransactions(trades: listTrades, currentUserId: widget.currentUserId),
                      SectionSellPosts(sellPosts: listSellPosts, currentUserId: widget.currentUserId),
                      SectionExchangePosts(exchangePosts: listExchangePosts, currentUserId: widget.currentUserId),
                      SectionIsoPosts(isoPosts: listISOPosts, currentUserId: widget.currentUserId),
                    ],
                  );
                }
                List<TransactionEntity> listEntities = state.data![0].docs.map(
                          (element) => TransactionModel.fromMap(element.data() as Map<String, dynamic>).toEntity()
                          ).toList();
                
                return Column(
                      children: [
                        SizedBox(height: 20,),
                        Text(
                          "Tratos en curso",
                          style: TextStyle(
                            fontSize: 20
                          ),
                          ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Container(
                            padding: EdgeInsets.all(13),
                            height: 60,
                            child: Row(
                              children: [
                                SizedBox(width: 10,),
                                MultiSelectContainer(
                                  maxSelectableCount: 1,
                                  controller: _multicontroller,
                                  wrapSettings: WrapSettings(direction: Axis.horizontal),
                                    itemsDecoration: MultiSelectDecorations(
                                     decoration: BoxDecoration(
                                         gradient: LinearGradient(colors: [
                                           Colors.white30,
                                           AppColors.primary,
                                         ]),
                                         border: Border.all(color: Colors.black26),
                                         borderRadius: BorderRadius.circular(20)),
                                    
                                     selectedDecoration: BoxDecoration(
                                         gradient: LinearGradient(colors: [
                                           const Color.fromARGB(255, 32, 68, 117).withValues(alpha: 0.8),
                                           Colors.white38.withValues(alpha: 0.3),
                                         ]),
                                         border: Border.all(color: Colors.black38),
                                         borderRadius: BorderRadius.circular(13)),
                                     disabledDecoration: BoxDecoration(
                                         color: Colors.grey,
                                         border: Border.all(color: Colors.grey[500]!),
                                         borderRadius: BorderRadius.circular(10)),
                                   ),
                                  
                                    showInListView: true,
                                    listViewSettings: ListViewSettings(
                                        scrollDirection: Axis.horizontal,
                                        separatorBuilder: (_, _) => const SizedBox(
                                              width: 10,
                                            )),
                                    
                                    items: [
                                      MultiSelectCard(
                                        value: 'Todos', 
                                        label: 'Todos', 
                                        selected: true,
                                        textStyles: MultiSelectItemTextStyles(
                                          selectedTextStyle: TextStyle(color: Colors.black87)
                                          )
                                        ),
                                      MultiSelectCard(
                                        value: 'En trato', 
                                        label: 'En trato', 
                                        selected: false,
                                        textStyles: MultiSelectItemTextStyles(
                                          selectedTextStyle: TextStyle(color: Colors.black87)
                                          )
                                        ),
                                      MultiSelectCard(
                                        value: 'Depositado', 
                                        label: 'Depositado', 
                                        selected: false,
                                        textStyles: MultiSelectItemTextStyles(
                                          selectedTextStyle: TextStyle(color: Colors.black87)
                                          )
                                        ),
                                      MultiSelectCard(
                                        value: 'Aceptado', 
                                        label: 'Aceptado', 
                                        selected: false,
                                        textStyles: MultiSelectItemTextStyles(
                                          selectedTextStyle: TextStyle(color: Colors.black87)
                                          )
                                          ),
                                      MultiSelectCard(
                                        value: 'Enviado', 
                                        label: 'Enviado', 
                                        selected: false,
                                        textStyles: MultiSelectItemTextStyles(
                                          selectedTextStyle: TextStyle(color: Colors.black87)
                                          )
                                          ),
                                      
                                    ],
                                    onChange: (allSelectedItems, selectedItem) {
                                      _multicontroller.select(selectedItem);
                                      allSelectedItems = [selectedItem];
                                      context.read<StatusFilterSelectionCubit>().selectFilters(allSelectedItems.toSet().toList());
                                    }
                                    ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 10,),
                        BlocBuilder<StatusFilterSelectionCubit, List<String>>(
                          builder: (context, state) {
                            if (context.read<StatusFilterSelectionCubit>().selectedFilters.contains("Todos")){
                              return listTransactions(context, listEntities,_scrollController, widget.currentUserId);
                            }
                            return listTransactions(context, listEntities.where((element) {
                                  return context.read<StatusFilterSelectionCubit>().selectedFilters.contains(element.status == 'Liberar' ? 'Depositado' : element.status);
                                }).toList(),
                              _scrollController, widget.currentUserId
                              );
                          }
                        ),
                        SectionTradeTransactions(trades: listTrades, currentUserId: widget.currentUserId),
                        SectionSellPosts(sellPosts: listSellPosts, currentUserId: widget.currentUserId),
                        SectionExchangePosts(exchangePosts: listExchangePosts, currentUserId: widget.currentUserId),
                        SectionIsoPosts(isoPosts: listISOPosts, currentUserId: widget.currentUserId),
                        
                      ],
                  );
                }
              ),  
    );
  }

Widget listNoTransaction(BuildContext context) {
    return SingleChildScrollView(
        child: Column(
          children: [
                  Container(
                    width: MediaQuery.sizeOf(context).width * 0.9,
                    height: 120,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      shape: BoxShape.circle,
                      image: DecorationImage(
                        image: const AssetImage(
                          AppImages.dealSuccess
                        ),
                        )
                    ),
                  ),
                  SizedBox(height: 10,),
                  Text(
                    "Aún no tienes tratos",
                    style: TextStyle(
                      fontSize: 23,
                      color: Colors.black87
                    ),
                  ),
                  SizedBox(height: 15,),
                  Text(
                    "¡Comienza ahora!",
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.black
                    ),
                  ),
                  ]
                  ),
    );
  }
    
}
Widget transactionTile(List<dynamic> status, int index, String user, context) {
    return SizedBox(
             width: MediaQuery.sizeOf(context).width * 0.45,
             child: ClipRRect(
               borderRadius: BorderRadius.circular(20),
               child: Container(
                 decoration: BoxDecoration(
                   color: AppColors.background,
                   borderRadius: BorderRadius.circular(20),
                 ),
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   mainAxisSize: MainAxisSize.min,
                   children: [
                     // 1. Interactive Image Gallery (Top Area)
                         SizedBox(
                           height: 120, 
                           width: double.infinity,
                           child: Stack(
              children: [
                // Base Layer: Photos (either fallback or full multi-page stream)
                Positioned.fill(
                  child: status[index].images!.isEmpty
                      ? const Image(
                          image: AssetImage(AppImages.userLogo),
                          fit: BoxFit.cover,
                        )
                      : PageView.builder(
                          itemCount: status[index].images!.length,
                          controller: PageController(viewportFraction: 1.0),
                          itemBuilder: (context, imageIndex) {
                            return Image(
                              image: NetworkImage(status[index].images![imageIndex]),
                              fit: BoxFit.cover,
                            );
                          },
                        ),
                ),
                         Positioned(
                           top: 8,  // Slightly offset outward to tuck nicely under borders
                           left: -20, // Pulled left to create the corner anchor overflow look
                           child: Transform.rotate(
                             angle: -0.785398, // Rotates exactly -45 degrees into a diagonal layout
                             child: Container(
                               width: 90, // Strict fixed width to align text perfectly across the corner
                               padding: const EdgeInsets.symmetric(vertical: 4), // Vertical padding for text breathing room
                               decoration: BoxDecoration(
                                 // Dynamic conditional color formatting
                                 color: status[index].typeOfProduct == 'Original' 
                                     ? Colors.green.withValues(alpha: 0.95) 
                                     : Colors.orange.withValues(alpha: 0.95),
                                 boxShadow: const [
                                   BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
                                 ],
                               ),
                               child: Text(
                                 // Evaluates condition parameter dynamically or defaults to standard fallback
                                 status[index].typeOfProduct == 'Reproducción' ? 'Repro' : 'Original',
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
                      
                         // Floating Indicator (Only shows if there are multiple images to navigate)
                         if (status[index].images!.length > 1)
                           Positioned(
                             bottom: 8,
                             right: 8,
                             child: Container(
                               padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                               decoration: BoxDecoration(
                                 color: Colors.black54,
                                 borderRadius: BorderRadius.circular(12),
                               ),
                               child: const Icon(
                                 Icons.swipe_right_alt,
                                 size: 15,
                                 color: Colors.white70,
                               ),
                             ),
                           ),
                       ],
                     ),
                   ),
                     
                     // Text padding content block
                     Padding(
                       padding: const EdgeInsets.all(12.0),
                       child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           // 2. Name of the product
                           Center(
                             child: Text(
                               '${toBeginningOfSentenceCase(status[index].name)}',
                               maxLines: 2,
                               style: const TextStyle(
                                 color: Colors.black87,
                                 fontWeight: FontWeight.bold,
                                 fontSize: 14,
                                 overflow: TextOverflow.ellipsis,
                               ),
                             ),
                           ),
                           const SizedBox(height: 4),
                           
                           // 3. Name of the seller
                           Center(
                             child: Text(
                               user == status[index].sellerId 
                                   ? '${status[index].buyerDisplayName}'
                                   : '${status[index].sellerDisplayName}',
                               style: const TextStyle(
                                 color: Colors.black54,
                                 fontSize: 9,
                                 overflow: TextOverflow.ellipsis,
                               ),
                               maxLines: 1,
                             ),
                           ),
                           const SizedBox(height: 8),
                           
                           // 4. Price (Bottom)
                           Center(
                             child: Text(
                               '\$${(double.parse(status[index].amount!) + double.parse(status[index].fee!))
                                   .truncateToDouble()
                                   .toStringAsFixed(2)
                                   .replaceAllMapped(RegExp(r'(\d{1,2})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')} ',
                               style: const TextStyle(
                                 fontSize: 11, 
                                 color: Colors.black54,
                                 fontWeight: FontWeight.bold,
                               ),
                               overflow: TextOverflow.ellipsis,
                               maxLines: 1,
                             ),
                           ),
                         ],
                       ),
                     ),
                   ],
                 ),
               ),
             ),
              );


   }
Widget listTransactions(BuildContext context, List<dynamic> status, ScrollController scrollController, String user) {
    return SizedBox(
          height: 230,
          width: MediaQuery.sizeOf(context).width * 0.95,
          child: RawScrollbar(
          controller: scrollController,
          thumbColor: Colors.black12,
          timeToFade: Duration(seconds: 1),
          thickness: 3.5,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            controller: scrollController,
            padding: EdgeInsets.all(9),
                                      shrinkWrap: true,
                                      itemBuilder: (context, index) {
                                        return GestureDetector(
                                          onTap: (){
                                            Navigator.of(context).push(
                                            CupertinoSheetRoute<void>(
                                             scrollableBuilder: (BuildContext context, ScrollController controller) {
      WidgetBuilder widgetBuilder = (BuildContext context) => TransactionDetail(
                                              transaction: status[index]
                                              );
      return widgetBuilder(context);
    },
                                            ),
                                            );
                                          },
                                          child: transactionTile(status, index, user, context),
                                        );
                                      },
                                       separatorBuilder: (context, index) => const SizedBox(width: 10,),
                                       itemCount: status.length
                                    ),
              ),
            );
  }


class SectionIsoPosts extends StatelessWidget {
  const SectionIsoPosts({
    super.key,
    required List<InSearchOfEntity> isoPosts,
    required this.currentUserId,
  }) : _isoPosts = isoPosts;

  final List<InSearchOfEntity> _isoPosts;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    return _buildCategoryCarouselIso("Se busca", _isoPosts, context, currentUserId,
    onTapSeeMore: () {
                          context.read<BottomNavCubit>().changeSelectedIndex(1);
                           });
    }
  }

  Widget _buildCategoryCarouselIso(
  String categoryTitle, 
  List<InSearchOfEntity> items, 
  BuildContext context,
  String currentUserId,
  {VoidCallback? onTapSeeMore}
) {
  if (items.isEmpty) return const SizedBox.shrink();

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(height: 10,),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              categoryTitle,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            
            GestureDetector(
              onTap: onTapSeeMore,
              child: Row(
                children: [
                  RichText(
                    text: const TextSpan(
                      text: 'Ver más',
                      style: TextStyle(
                        color: AppColors.primaryButton,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: AppColors.primaryButton, 
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      
      const SizedBox(height: 12), // Space between header and list
      
      // 3. Your horizontal carousel
      listISOPosts(context, items, ScrollController(), currentUserId),
    ],
  );
}
Widget listISOPosts(BuildContext context, List<InSearchOfEntity> status, ScrollController scrollController, String user) {
    return SizedBox(
          height: 250,
          width: MediaQuery.sizeOf(context).width * 0.95,
          child: RawScrollbar(
          controller: scrollController,
          thumbVisibility: true,
          thumbColor: Colors.black12,
          timeToFade: Duration(seconds: 1),
          thickness: 3.5,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            controller: scrollController,
            padding: EdgeInsets.all(9),
                                      shrinkWrap: true,
                                      itemBuilder: (context, index) {
                                        return GestureDetector(
                                          onTap: (){
              Navigator.of(context).push(
                CupertinoSheetRoute<void>(
                  scrollableBuilder: (BuildContext context, ScrollController controller) {
                    WidgetBuilder widgetBuilder = (BuildContext context) => InSearchOfDetail(
                      isoEntity: status[index]
                    );
                    return widgetBuilder(context);
                  },
                ),
              );
            },
                                          child: isoTile(status, index, user, context),
                                        );
                                      },
                                       separatorBuilder: (context, index) => const SizedBox(width: 10,),
                                       itemCount: status.length
                                    ),
              ),
            );
  }

class SectionSellPosts extends StatelessWidget {
  const SectionSellPosts({
    super.key,
    required List<SellEntity> sellPosts,
    required this.currentUserId,
  }) : _sellPosts = sellPosts;

  final List<SellEntity> _sellPosts;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    return _buildCategoryCarouselSell("Se vende", _sellPosts, context, currentUserId,
    onTapSeeMore: () {
      context.read<BottomNavCubit>().changeSelectedIndex(2);
    });
  }
}

Widget _buildCategoryCarouselSell(
  String categoryTitle,
  List<SellEntity> items,
  BuildContext context,
  String currentUserId,
  {VoidCallback? onTapSeeMore}
) {
  if (items.isEmpty) return const SizedBox.shrink();

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 10,),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              categoryTitle,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            GestureDetector(
              onTap: onTapSeeMore,
              child: const Row(
                children: [
                  Text(
                    'Ver más',
                    style: TextStyle(
                      color: AppColors.primaryButton,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: AppColors.primaryButton,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      listSellPosts(context, items, ScrollController(), currentUserId),
    ],
  );
}

Widget listSellPosts(BuildContext context, List<SellEntity> status, ScrollController scrollController, String user) {
  return SizedBox(
    height: 250,
    width: MediaQuery.sizeOf(context).width * 0.95,
    child: RawScrollbar(
      controller: scrollController,
      thumbVisibility: true,
      thumbColor: Colors.black12,
      timeToFade: const Duration(seconds: 1),
      thickness: 3.5,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        controller: scrollController,
        padding: const EdgeInsets.all(9),
        shrinkWrap: true,
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                CupertinoSheetRoute<void>(
                  scrollableBuilder: (BuildContext context, ScrollController controller) {
                    return SellDetail(sellEntity: status[index]);
                  },
                ),
              );
            },
            child: sellTile(status, index, user, context),
          );
        },
        separatorBuilder: (context, index) => const SizedBox(width: 10,),
        itemCount: status.length,
      ),
    ),
  );
}

class SectionExchangePosts extends StatelessWidget {
  const SectionExchangePosts({
    super.key,
    required List<ExchangeEntity> exchangePosts,
    required this.currentUserId,
  }) : _exchangePosts = exchangePosts;

  final List<ExchangeEntity> _exchangePosts;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    return _buildCategoryCarouselExchange("Trueque", _exchangePosts, context, currentUserId,
    onTapSeeMore: () {
      context.read<BottomNavCubit>().changeSelectedIndex(3);
    });
  }
}

Widget _buildCategoryCarouselExchange(
  String categoryTitle,
  List<ExchangeEntity> items,
  BuildContext context,
  String currentUserId,
  {VoidCallback? onTapSeeMore}
) {
  if (items.isEmpty) return const SizedBox.shrink();

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 10,),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              categoryTitle,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            GestureDetector(
              onTap: onTapSeeMore,
              child: const Row(
                children: [
                  Text(
                    'Ver más',
                    style: TextStyle(
                      color: AppColors.primaryButton,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: AppColors.primaryButton,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      listExchangePosts(context, items, ScrollController(), currentUserId),
    ],
  );
}

Widget listExchangePosts(BuildContext context, List<ExchangeEntity> status, ScrollController scrollController, String user) {
  return SizedBox(
    height: 250,
    width: MediaQuery.sizeOf(context).width * 0.95,
    child: RawScrollbar(
      controller: scrollController,
      thumbVisibility: true,
      thumbColor: Colors.black12,
      timeToFade: const Duration(seconds: 1),
      thickness: 3.5,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        controller: scrollController,
        padding: const EdgeInsets.all(9),
        shrinkWrap: true,
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                CupertinoSheetRoute<void>(
                  scrollableBuilder: (BuildContext context, ScrollController controller) {
                    return ExchangeDetail(exchangeEntity: status[index]);
                  },
                ),
              );
            },
            child: exchangeTile(status, index, user, context),
          );
        },
        separatorBuilder: (context, index) => const SizedBox(width: 10,),
        itemCount: status.length,
      ),
    ),
  );
}

class SectionTradeTransactions extends StatelessWidget {
  const SectionTradeTransactions({
    super.key,
    required this.trades,
    required this.currentUserId,
  });

  final List<TradeTransactionEntity> trades;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    if (trades.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Text("Trueques en curso", style: TextStyle(fontSize: 20)),
        ),
        SizedBox(
          height: 230,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(9),
            itemCount: trades.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) => _tradeTile(context, trades[index]),
          ),
        ),
      ],
    );
  }

  Widget _tradeTile(BuildContext context, TradeTransactionEntity trade) {
    final isTraderA = trade.traderAId == currentUserId;
    final otherName = isTraderA ? trade.traderBDisplayName : trade.traderADisplayName;
    final receiving = [
      ...trade.itemsReceiving,
      if (trade.money != null) '\$${trade.money!.toStringAsFixed(2)}',
    ];
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        CupertinoSheetRoute<void>(
          scrollableBuilder: (context, controller) => TradeTransactionDetail(trade: trade),
        ),
      ),
      child: SizedBox(
      width: MediaQuery.sizeOf(context).width * 0.45,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          color: AppColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 110,
                width: double.infinity,
                child: ImageGallery(images: trade.imageUrls, height: 110),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trade.productOffered,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(otherName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black54, fontSize: 11)),
                    const SizedBox(height: 4),
                    Text('${isTraderA ? 'Recibes' : 'Ofreces'}: ${receiving.join(', ')}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
