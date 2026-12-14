import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/svg.dart';
import 'package:paklan/core/configs/assets/app_vectors.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/presentation/exchange/bloc/search_exchange_posts_cubit.dart';

class SearchFieldExchange extends StatelessWidget {
  const SearchFieldExchange({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
       padding: const EdgeInsets.symmetric(
         horizontal: 16
       ),
      child: TextField(
        onChanged: (value){
          if (value.length > 2){
          context.read<SearchExchangePostsCubit>().searchExchangePosts(searchVal: value);
          }
          else if (value.length<3){
            context.read<SearchExchangePostsCubit>().resetSearch();
          } 
        },
        decoration: InputDecoration(
          fillColor: AppColors.secondBackground,
          contentPadding: const EdgeInsets.all(12),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(50)
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(50)
          ),
          prefixIcon: SvgPicture.asset(
            AppVectors.search,
            fit: BoxFit.none,
            colorFilter: ColorFilter.mode(Colors.black87, BlendMode.srcIn),
          ),
          hintText: 'Buscar productos'
        ),
      ),
    );
  }
}
