import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/data/in_search_of/models/in_search_of.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/data/wishlist/source/wishlist_service.dart';
import 'package:paklan/presentation/exchange/pages/exchange_detail.dart';
import 'package:paklan/presentation/in_search_of/pages/in_search_of_detail.dart';
import 'package:paklan/presentation/sell/pages/sell_detail.dart';
import 'package:paklan/presentation/wishlist/widgets/wishlist_button.dart';

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  late final Stream<List<WishlistItem>> _stream = WishlistService.instance.watch();

  Future<void> _open(WishlistItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final doc = await FirebaseFirestore.instance
          .collection(item.kind.collection)
          .doc(item.postId)
          .get();
      if (!doc.exists) {
        await _askRemoveMissing(item);
        return;
      }
      final data = {...doc.data()!, 'transactionId': doc.id};
      final Widget page = switch (item.kind) {
        PostKind.sell => SellDetail(sellEntity: SellModel.fromMap(data).toEntity()),
        PostKind.iso => InSearchOfDetail(isoEntity: InSearchOfModel.fromMap(data).toEntity()),
        PostKind.trade => ExchangeDetail(exchangeEntity: ExchangeModel.fromMap(data).toEntity()),
      };
      if (!mounted) return;
      await Navigator.of(context).push(
        CupertinoSheetRoute<void>(
          scrollableBuilder: (context, controller) => page,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('No pudimos abrir la publicación'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _askRemoveMissing(WishlistItem item) async {
    if (!mounted) return;
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publicación no disponible'),
        content: const Text('Esta publicación ya no existe. ¿Quieres quitarla de tu lista de deseos?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (remove == true) await WishlistService.instance.remove(item.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(height: 80, title: Text('Lista de deseos')),
      body: StreamBuilder<List<WishlistItem>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('No pudimos cargar tu lista de deseos'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data!;
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aún no tienes publicaciones guardadas.\nToca el corazón en una publicación para guardarla.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _WishlistCard(item: items[index], onTap: () => _open(items[index])),
          );
        },
      ),
    );
  }
}

class _WishlistCard extends StatelessWidget {
  final WishlistItem item;
  final VoidCallback onTap;

  const _WishlistCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: item.imageUrl.isEmpty
                  ? const ColoredBox(color: Colors.black12, child: Icon(Icons.image_outlined))
                  : Image.network(
                      item.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image_outlined)),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.kind.label,
                      style: const TextStyle(fontSize: 11, color: Colors.black45, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
                    ),
                    if (item.subtitle.isNotEmpty)
                      Text(
                        item.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    if (item.ownerName.isNotEmpty)
                      Text(item.ownerName, style: const TextStyle(fontSize: 11, color: Colors.black45)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: WishlistButton(
                kind: item.kind,
                postId: item.postId,
                name: item.name,
                imageUrl: item.imageUrl,
                subtitle: item.subtitle,
                ownerName: item.ownerName,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
