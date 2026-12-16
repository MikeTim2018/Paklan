import 'package:flutter/material.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';
import 'package:paklan/data/wishlist/source/wishlist_service.dart';

/// Heart that fills with a pop animation and toggles the post in the wishlist.
class WishlistButton extends StatefulWidget {
  final PostKind kind;
  final String postId;
  final String name;
  final String imageUrl;
  final String subtitle;
  final String ownerName;
  final double size;

  const WishlistButton({
    super.key,
    required this.kind,
    required this.postId,
    required this.name,
    required this.imageUrl,
    required this.subtitle,
    required this.ownerName,
    this.size = 20,
  });

  @override
  State<WishlistButton> createState() => _WishlistButtonState();
}

class _WishlistButtonState extends State<WishlistButton> {
  final _service = WishlistService.instance;

  @override
  void initState() {
    super.initState();
    _service.ensureStarted();
  }

  Future<void> _toggle(bool saved) async {
    final id = WishlistService.docId(widget.kind, widget.postId);
    try {
      if (saved) {
        await _service.remove(id);
      } else {
        await _service.add(
          kind: widget.kind,
          postId: widget.postId,
          name: widget.name,
          imageUrl: widget.imageUrl,
          subtitle: widget.subtitle,
          ownerName: widget.ownerName,
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No pudimos actualizar tu lista de deseos'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.postId.isEmpty) return const SizedBox.shrink();
    final id = WishlistService.docId(widget.kind, widget.postId);
    return ValueListenableBuilder<Set<String>>(
      valueListenable: _service.ids,
      builder: (context, ids, _) {
        final saved = ids.contains(id);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggle(saved),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white70),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.elasticOut,
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
              child: Icon(
                saved ? Icons.favorite : Icons.favorite_border,
                key: ValueKey(saved),
                size: widget.size,
                color: saved ? Colors.red : Colors.black54,
              ),
            ),
          ),
        );
      },
    );
  }
}
