import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/helper/pagination/posts_pager.dart';
import 'package:paklan/domain/exchange/usecases/get_exchange_posts.dart';
import 'package:paklan/service_locator.dart';
import 'package:paklan/common/helper/stream_provider/app_stream_provider.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/common/widgets/button/basic_app_button.dart';
import 'package:paklan/core/configs/assets/app_images.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';
import 'package:paklan/presentation/wishlist/widgets/wishlist_button.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/domain/exchange/entity/exchange.dart';
import 'package:paklan/presentation/exchange/bloc/search_exchange_posts_cubit.dart';
import 'package:paklan/presentation/exchange/bloc/search_exchange_posts_state.dart';
import 'package:paklan/presentation/exchange/pages/exchange_create_post.dart';
import 'package:paklan/presentation/exchange/pages/exchange_detail.dart';
import 'package:paklan/presentation/exchange/widgets/search_field_exchange.dart';
import 'package:paklan/presentation/transactions/bloc/status_filter_history_selection_cubit.dart';
import 'package:flutter_multi_select_items/flutter_multi_select_items.dart';
import 'package:intl/intl.dart' show toBeginningOfSentenceCase;


class ExchangeHome extends StatefulWidget {
  const ExchangeHome({super.key});

  @override
  State<ExchangeHome> createState() => _ExchangeHomeState();
}

class _ExchangeHomeState extends State<ExchangeHome> 
    with AutomaticKeepAliveClientMixin { 
  
  late final MultiSelectController<String> _multicontroller2;

  // ✅ Keep page alive in PageView
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _multicontroller2 = MultiSelectController<String>();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    final streams = AppStreamsProvider.of(context);
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => StatusFilterHistorySelectionCubit()),
        BlocProvider(create: (context) => SearchExchangePostsCubit())
      ],
      child: Scaffold(
        appBar: BasicAppbar(
          height: 90,
          title: SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.96,
            height: 80,
            child: Column(
              children: [
                Text("Trueque de productos", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
                    SizedBox(height: 7,),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(child: SearchFieldExchange()),
                    SizedBox(
                      width: MediaQuery.sizeOf(context).width * 0.28,
                      child: BasicAppButton(
                        onPressed: (){
                          AppNavigator.push(context, ExchangeCreatePost());
                        },
                        title: "Publicar"
                      ),
                    )
                  ],
                ),
              ],
            ),
          ),
          hideBack: true,
        ),
        body: BlocBuilder<SearchExchangePostsCubit, SearchExchangePostsState>(
          builder: (context, state) {
            if (state is ExchangePostLoading){
              return const Center(child: CircularProgressIndicator());
            }
            if (state is ExchangePostLoaded){
              return SingleChildScrollView(
                child: _buildCategoryCarousel(
                  'Productos encontrados',
                  state.posts, 
                  context,
                  streams.currentUserId,
                  onTapSeeMore: () => context.read<SearchExchangePostsCubit>().resetSearch()
                ),
              );
            }
            if (state is ExchangePostEmpty){
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      "No se encontró el producto que buscabas",
                      style: TextStyle(fontSize: 20),
                    ),
                  )
                ],
              );
            }
            return BuildExchangePosts(
              exchangePostsStream: streams.exchangePostsStream, 
              multicontroller2: _multicontroller2, 
              currentUserId: streams.currentUserId
            );
          }
        ),
      )
    );
  }

  Widget _buildCategoryCarousel(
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
        const Divider(
          thickness: 1, 
          height: 24, 
          color: Colors.black26,
        ),
        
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
        
        const SizedBox(height: 12),
        
        listTransactions(context, items, ScrollController(), currentUserId),
      ],
    );
  }
}

class BuildExchangePosts extends StatefulWidget {  // ✅ Change to StatefulWidget
  final Stream<QuerySnapshot<Object?>> exchangePostsStream;
  final MultiSelectController<String> multicontroller2;
  final String currentUserId;
  
  const BuildExchangePosts({
    super.key,
    required this.exchangePostsStream,
    required this.multicontroller2,
    required this.currentUserId,
  });

  @override
  State<BuildExchangePosts> createState() => _BuildExchangePostsState();
}

class _BuildExchangePostsState extends State<BuildExchangePosts> {
  late final ScrollController _scrollController;  // ✅ Create once
  final PostsPager _pager = PostsPager(
    pageSize: 200,
    loadPage: (after) => sl<GetExchangePostsUseCase>().nextPage(after),
  );
  
  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }
  
  @override
  void dispose() {
    _pager.dispose();
    _scrollController.dispose();  // ✅ Dispose properly
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _pager,
      builder: (context, _) => _buildList(context),
    );
  }

  Widget _buildList(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: widget.exchangePostsStream,
      builder: (context, AsyncSnapshot<QuerySnapshot> state) {
        if (!state.hasData && state.connectionState == ConnectionState.waiting) {
          return SizedBox(
            height: 400,
            child: Container(
              alignment: Alignment.center,
              child: const CircularProgressIndicator()
            ),
          );
        }
        
        if (state.hasError) {
          return SizedBox(
            height: 400,
            child: Container(
              alignment: Alignment.center,
              child: Text(
                "Ha ocurrido un error, por favor intenta más tarde",
                style: TextStyle(fontSize: 24),
              ),
            ),
          );
        }
        
        if (!state.hasData) {
          return SizedBox(
            height: 400,
            child: Container(
              alignment: Alignment.center,
              child: const CircularProgressIndicator()
            ),
          );
        }
        
        if (state.data!.docs.isEmpty) {
          return listNoDeal(context);
        }
        
        final firstPage = state.data!.docs;
        final allDocs = _pager.merge(firstPage);
        List<ExchangeEntity> listEntities = allDocs.map(
          (element) => ExchangeModel.fromMap(element.data() as Map<String, dynamic>).toEntity()
        ).toList();
        
        return SingleChildScrollView(
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.all(13),
                height: 60,
                child: MultiSelectContainer(
                  controller: widget.multicontroller2,
                  itemsDecoration: MultiSelectDecorations(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        Colors.white30,
                        AppColors.primary,
                      ]),
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(20)
                    ),
                    selectedDecoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        const Color.fromARGB(255, 32, 68, 117).withValues(alpha: 0.8),
                        Colors.white38.withValues(alpha: 0.3),
                      ]),
                      border: Border.all(color: Colors.black38),
                      borderRadius: BorderRadius.circular(13)
                    ),
                    disabledDecoration: BoxDecoration(
                      color: Colors.grey,
                      border: Border.all(color: Colors.grey[500]!),
                      borderRadius: BorderRadius.circular(10)
                    ),
                  ),
                  showInListView: true,
                  listViewSettings: ListViewSettings(
                    scrollDirection: Axis.horizontal,
                    separatorBuilder: (_, _) => const SizedBox(width: 10,)
                  ),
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
                      value: 'Reproducción', 
                      label: 'Reproducción', 
                      selected: false,
                      textStyles: MultiSelectItemTextStyles(
                        selectedTextStyle: TextStyle(color: Colors.black87)
                      )
                    ),
                    MultiSelectCard(
                      value: 'Original', 
                      label: 'Original', 
                      selected: false,
                      textStyles: MultiSelectItemTextStyles(
                        selectedTextStyle: TextStyle(color: Colors.black87)
                      )
                    ),
                  ],
                  onChange: (allSelectedItems, selectedItem) {
                    widget.multicontroller2.select(selectedItem);
                    allSelectedItems = [selectedItem];
                    context.read<StatusFilterHistorySelectionCubit>().selectFilters(allSelectedItems.toSet().toList());
                  }
                ),
              ),
              SizedBox(height: 10),
              BlocBuilder<StatusFilterHistorySelectionCubit, List<String>>(
                builder: (context, state) {
                  if (context.read<StatusFilterHistorySelectionCubit>().selectedFilters.contains("Todos")) {
                    return listTransactions(
                      context, 
                      listEntities, 
                      _scrollController,  // ✅ Reuse same controller
                      widget.currentUserId
                    );
                  }
                  return listTransactions(
                    context, 
                    listEntities.where((element) {
                      return context.read<StatusFilterHistorySelectionCubit>().selectedFilters.contains(element.typeOfProduct);
                    }).toList(),
                    _scrollController,  // ✅ Reuse same controller
                    widget.currentUserId
                  );
                }
              ),
              _loadMoreButton(firstPage),
            ],
          ),
        );
      }
    );
  }

  Widget _loadMoreButton(List<PostDoc> firstPage) {
    if (_pager.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_pager.hasMore(firstPage)) return const SizedBox(height: 16);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: OutlinedButton(
          onPressed: () => _pager.loadMore(firstPage),
          child: const Text('Ver más'),
        ),
      ),
    );
  }
}


Widget listNoDeal(BuildContext context) {
  return SingleChildScrollView(
    child: Column(
      children: [
        SizedBox(height: 10,),
        Container(
          height: MediaQuery.sizeOf(context).height * 0.4,
          decoration: BoxDecoration(
            color: AppColors.background,
            shape: BoxShape.circle,
            image: DecorationImage(
              image: const AssetImage(AppImages.dealSuccess),
            )
          ),
        ),
        SizedBox(height: 10,),
        Text(
          "Aún no hay artículos para trueque",
          style: TextStyle(
            fontSize: 18,
            color: Colors.black87
          ),
        ),
      ]
    ),
  );
}

Widget listTransactions(BuildContext context, List<ExchangeEntity> status, ScrollController scrollController, String user) {
  return RawScrollbar(
    controller: scrollController,
    thumbColor: Colors.black12,
    timeToFade: const Duration(seconds: 1),
    thickness: 3,
    child: GridView.builder(
      shrinkWrap: true, 
      physics: const NeverScrollableScrollPhysics(), 
      controller: scrollController,
      padding: const EdgeInsets.all(9),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.75, 
      ),
      itemCount: status.length,
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              CupertinoSheetRoute<void>(
                scrollableBuilder: (BuildContext context, ScrollController controller) {
                  WidgetBuilder widgetBuilder = (BuildContext context) => ExchangeDetail(
                    exchangeEntity: status[index]
                  );
                  return widgetBuilder(context);
                },
              ),
            );
          },
          child: exchangeTile(status, index, user, context),
        );
      },
    ),
  );
}

Widget exchangeTile(List<ExchangeEntity> status, int index, String user, context) {
  return SizedBox(
    width: MediaQuery.sizeOf(context).width * 0.45,
    height: MediaQuery.sizeOf(context).height * 0.4,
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
            SizedBox(
              height: 123, 
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: status[index].imageUrls!.isEmpty
                      ? const Image(
                          image: AssetImage(AppImages.userLogo),
                          fit: BoxFit.cover,
                        )
                      : PageView.builder(
                          itemCount: status[index].imageUrls!.length,
                          controller: PageController(viewportFraction: 1.0),
                          itemBuilder: (context, imageIndex) {
                            return Image(
                              image: NetworkImage(status[index].imageUrls![imageIndex]),
                              fit: BoxFit.cover,
                            );
                          },
                        ),
                  ),
                  Positioned(
                    top: 8,
                    child: Container(
                      width: 90,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: AppColors.secondBackground,
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
                        ],
                      ),
                      child: Text(
                        "Trueque",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            status[index].typeOfDeal == 'En persona'
                                ? Icons.handshake_outlined
                                : Icons.local_shipping_outlined,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            status[index].typeOfDeal ?? 'Envío',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: WishlistButton(
                      kind: PostKind.trade,
                      postId: status[index].transactionId ?? '',
                      name: status[index].name ?? '',
                      imageUrl: (status[index].imageUrls ?? []).isEmpty ? '' : status[index].imageUrls!.first,
                      subtitle: 'Busca ${(status[index].exchangeProducts ?? []).join(', ')}',
                      ownerName: status[index].sellerDisplayName ?? '',
                    ),
                  ),
                  if (status[index].imageUrls!.length > 1)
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
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                  Center(
                    child: Text(
                      user = '${status[index].sellerDisplayName}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 9,
                        overflow: TextOverflow.ellipsis,
                      ),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: Text(
                      'Busca\n${(status[index].exchangeProducts ?? []).join(', ')}',
                      style: const TextStyle(
                        fontSize: 11, 
                        color: Colors.black54,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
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
