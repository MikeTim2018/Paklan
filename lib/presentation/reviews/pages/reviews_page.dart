import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating/flutter_rating.dart';
import 'package:intl/intl.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';

class ReviewsPage extends StatelessWidget {
  const ReviewsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const BasicAppbar(height: 80, title: Text('Reseñas')),
        body: uid == null
            ? const Center(child: Text('Inicia sesión para ver tus reseñas'))
            : Column(
                children: [
                  const TabBar(
                    tabs: [
                      Tab(text: 'Como vendedor'),
                      Tab(text: 'Como comprador'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _ReviewsTab(uid: uid, collection: 'sellers', emptyText: 'Aún no tienes reseñas como vendedor'),
                        _ReviewsTab(uid: uid, collection: 'buyers', emptyText: 'Aún no tienes reseñas como comprador'),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ReviewsTab extends StatefulWidget {
  final String uid;
  final String collection;
  final String emptyText;
  const _ReviewsTab({required this.uid, required this.collection, required this.emptyText});

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> with AutomaticKeepAliveClientMixin {
  static const _pageSize = 30;
  late final DocumentReference<Map<String, dynamic>> _profileRef =
      FirebaseFirestore.instance.collection(widget.collection).doc(widget.uid);
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> _reviews = [];
  bool _loading = true;
  bool _hasMore = false;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      var query = _profileRef.collection('reviews').orderBy('createdAt', descending: true).limit(_pageSize);
      if (_reviews.isNotEmpty) query = query.startAfterDocument(_reviews.last);
      final snap = await query.get();
      if (!mounted) return;
      setState(() {
        _reviews.addAll(snap.docs);
        _hasMore = snap.docs.length == _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _summary(),
        const SizedBox(height: 12),
        if (_reviews.isEmpty && !_loading && !_failed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text(widget.emptyText)),
          ),
        for (final r in _reviews) _ReviewTile(data: r.data()),
        if (_failed)
          Center(
            child: TextButton(onPressed: _load, child: const Text('No se pudieron cargar. Reintentar')),
          ),
        if (_loading)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (_hasMore)
          Center(child: OutlinedButton(onPressed: _load, child: const Text('Ver más'))),
      ],
    );
  }

  Widget _summary() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileRef.snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? const <String, dynamic>{};
        final average = (data['averageRating'] as num?)?.toDouble() ?? 0.0;
        final count = ((data['ratingCount'] ?? data['totalRatingCount']) as num?)?.toInt() ?? 0;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(average.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                    Text('$count ${count == 1 ? 'reseña' : 'reseñas'}',
                        style: const TextStyle(color: Colors.black54)),
                  ],
                ),
                StarRating(rating: average, size: 30, allowHalfRating: true, borderColor: Colors.amberAccent),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final Map<String, dynamic> data;
  const _ReviewTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final rating = (data['rating'] as num?)?.toDouble() ?? 0;
    final messages = ((data['messages'] as List?) ?? const []).map((e) => e.toString()).toList();
    final created = data['createdAt'];
    final date = created is Timestamp ? DateFormat('dd/MM/yyyy').format(created.toDate()) : '';
    final raterName = (data['raterName'] as String?)?.trim() ?? '';
    final dealName = (data['dealName'] as String?) ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                StarRating(rating: rating, size: 20, borderColor: Colors.amberAccent),
                Text(date, style: const TextStyle(color: Colors.black54, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 6),
            Text(raterName.isEmpty ? 'Usuario de Paklan' : raterName,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (dealName.isNotEmpty)
              Text(dealName, style: const TextStyle(color: Colors.black54, fontSize: 13)),
            if (messages.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in messages)
                    Chip(
                      label: Text(m, style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
