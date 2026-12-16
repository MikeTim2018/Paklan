import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

typedef PostDoc = QueryDocumentSnapshot<Object?>;

/// Loads further pages of a live Firestore query. The first page is the
/// existing snapshot stream; each extra page is its own snapshot listener that
/// starts after the last document of the previous page (`startAfterDocument`),
/// so every page keeps updating in real time.
class PostsPager extends ChangeNotifier {
  PostsPager({required this.pageSize, required this.loadPage});

  final int pageSize;
  final Stream<QuerySnapshot<Object?>> Function(DocumentSnapshot after) loadPage;

  final List<StreamSubscription<QuerySnapshot<Object?>>> _subs = [];
  final List<List<PostDoc>> _pages = [];
  bool loading = false;
  bool _disposed = false;

  List<PostDoc> merge(List<PostDoc> firstPage) {
    final seen = <String>{};
    return [
      for (final doc in [...firstPage, ..._pages.expand((p) => p)])
        if (seen.add(doc.id)) doc,
    ];
  }

  bool hasMore(List<PostDoc> firstPage) {
    final last = _pages.isEmpty ? firstPage : _pages.last;
    return last.length >= pageSize;
  }

  void loadMore(List<PostDoc> firstPage) {
    final last = _pages.isEmpty ? firstPage : _pages.last;
    if (loading || last.length < pageSize) return;
    final index = _pages.length;
    _pages.add([]);
    loading = true;
    notifyListeners();
    late final StreamSubscription<QuerySnapshot<Object?>> sub;
    sub = loadPage(last.last).listen(
      (snap) {
        _pages[index] = snap.docs;
        loading = false;
        _notify();
      },
      onError: (_) {
        if (index == _pages.length - 1 && _pages[index].isEmpty) _pages.removeAt(index);
        _subs.remove(sub);
        sub.cancel();
        loading = false;
        _notify();
      },
    );
    _subs.add(sub);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final sub in _subs) {
      sub.cancel();
    }
    super.dispose();
  }
}
