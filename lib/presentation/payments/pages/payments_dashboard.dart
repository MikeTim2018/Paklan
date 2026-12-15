import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';

class _Payment {
  final String status;
  final String payoutStatus;
  final int amount;
  final int sellerAmount;
  final DateTime createdAt;
  final DateTime updatedAt;

  _Payment(Map<String, dynamic> data)
      : status = data['status'] ?? 'pending',
        payoutStatus = data['payoutStatus'] ?? 'held',
        amount = (data['amount'] as num?)?.toInt() ?? 0,
        sellerAmount = (data['sellerAmount'] as num?)?.toInt() ?? 0,
        createdAt = (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        updatedAt = (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
}

class PaymentsDashboard extends StatelessWidget {
  const PaymentsDashboard({super.key});

  Stream<List<_Payment>> _stream(String field) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return FirebaseFirestore.instance
        .collection('paymentTransactions')
        .where(field, isEqualTo: uid)
        .snapshots()
        .map((s) => s.docs.map((d) => _Payment(d.data())).toList());
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<_Payment>>(
      stream: _stream('buyerId'),
      builder: (context, sentSnap) {
        return StreamBuilder<List<_Payment>>(
          stream: _stream('sellerId'),
          builder: (context, receivedSnap) {
            if (sentSnap.hasError || receivedSnap.hasError) {
              return const Center(child: Text('No se pudo cargar el balance'));
            }
            if (!sentSnap.hasData || !receivedSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _Dashboard(
              sent: sentSnap.data!.where((p) => p.status == 'succeeded').toList(),
              received: receivedSnap.data!.where((p) => p.status == 'succeeded').toList(),
            );
          },
        );
      },
    );
  }
}

class _Dashboard extends StatelessWidget {
  static const _months = 6;
  final List<_Payment> sent;
  final List<_Payment> received;
  const _Dashboard({required this.sent, required this.received});

  static final _money = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

  List<DateTime> get _monthStarts {
    final now = DateTime.now();
    return List.generate(
      _months,
      (i) => DateTime(now.year, now.month - (_months - 1 - i)),
    );
  }

  List<double> _byMonth(Iterable<_Payment> payments, int Function(_Payment) cents, DateTime Function(_Payment) date) {
    final starts = _monthStarts;
    final totals = List<double>.filled(_months, 0);
    for (final p in payments) {
      final d = date(p);
      final index = starts.indexWhere((s) => s.year == d.year && s.month == d.month);
      if (index >= 0) totals[index] += cents(p) / 100;
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) {
    final sentTotal = sent.fold<int>(0, (total, p) => total + p.amount) / 100;
    final paidOut = received.where((p) => p.payoutStatus == 'transferred');
    final receivedTotal = paidOut.fold<int>(0, (total, p) => total + p.sellerAmount) / 100;
    final heldTotal = received
        .where((p) => p.payoutStatus != 'transferred')
        .fold<int>(0, (total, p) => total + p.sellerAmount) / 100;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: _SummaryTile(label: 'Enviado', value: _money.format(sentTotal), color: Colors.redAccent)),
            const SizedBox(width: 10),
            Expanded(child: _SummaryTile(label: 'Recibido', value: _money.format(receivedTotal), color: Colors.green)),
            const SizedBox(width: 10),
            Expanded(child: _SummaryTile(label: 'En resguardo', value: _money.format(heldTotal), color: Colors.orange)),
          ],
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: 'Pagos enviados',
          subtitle: 'Lo que has pagado como comprador',
          color: Colors.redAccent,
          months: _monthStarts,
          values: _byMonth(sent, (p) => p.amount, (p) => p.createdAt),
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: 'Pagos recibidos',
          subtitle: 'Lo que se te ha transferido como vendedor',
          color: Colors.green,
          months: _monthStarts,
          values: _byMonth(paidOut, (p) => p.sellerAmount, (p) => p.updatedAt),
        ),
        SizedBox(height: 35),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _SummaryTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final List<DateTime> months;
  final List<double> values;
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.months,
    required this.values,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<double>(0, (m, v) => v > m ? v : m);
    final maxY = maxValue == 0 ? 100.0 : maxValue * 1.25;
    final compact = NumberFormat.compactCurrency(locale: 'es_MX', symbol: '\$');
    final full = NumberFormat.currency(locale: 'es_MX', symbol: '\$');
    const monthLabels = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 4),
          Text(
            'Últimos 6 meses: ${full.format(values.fold<double>(0, (a, b) => a + b))}',
            style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: Colors.black12, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 46,
                      interval: maxY / 4,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.max) return const SizedBox.shrink();
                        return Text(compact.format(value), style: const TextStyle(fontSize: 10));
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= months.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(monthLabels[months[i].month - 1], style: const TextStyle(fontSize: 11)),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                      full.format(rod.toY),
                      const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < values.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: values[i],
                          color: color,
                          width: 18,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
