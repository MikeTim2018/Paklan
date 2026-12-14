import 'package:flutter/material.dart';
import 'package:paklan/core/configs/assets/app_images.dart';

class ImageGallery extends StatefulWidget {
  final List<String> images;
  final double? height;
  final bool expandable;

  const ImageGallery({super.key, required this.images, this.height, this.expandable = false});

  @override
  State<ImageGallery> createState() => _ImageGalleryState();
}

class _ImageGalleryState extends State<ImageGallery> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openFullScreen() {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Stack(
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.6,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: PageView.builder(
                  itemCount: widget.images.length,
                  controller: PageController(initialPage: _page),
                  itemBuilder: (_, i) => InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Image.network(widget.images[i], fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            const Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.zoom_in, size: 16, color: Colors.white60),
                    SizedBox(width: 6),
                    Text('Pellizca para hacer zoom', style: TextStyle(color: Colors.white60, fontSize: 13)),
                    SizedBox(width: 12),
                    Icon(Icons.swipe_left, size: 16, color: Colors.white60),
                    Icon(Icons.swipe_right, size: 16, color: Colors.white60),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: GestureDetector(
                onTap: () => Navigator.of(ctx).pop(),
                child: const CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, size: 22, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final imgs = widget.images;
    Widget content = imgs.isEmpty
        ? const Image(image: AssetImage(AppImages.userLogo), fit: BoxFit.cover)
        : PageView.builder(
            controller: _controller,
            itemCount: imgs.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Image.network(imgs[i], fit: BoxFit.cover, width: double.infinity),
          );
    if (widget.expandable && imgs.isNotEmpty) {
      content = GestureDetector(onTap: _openFullScreen, child: content);
    }
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned.fill(child: content),
          if (imgs.length > 1)
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.swipe_right_alt, size: 15, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text('${_page + 1}/${imgs.length}',
                      style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
