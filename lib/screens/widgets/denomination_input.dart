import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';

/// Tap-to-count input for cash denominations.
///
/// Each tap adds one note/coin of that value to the total. The total is pinned
/// at the top so it stays visible while the denomination grid scrolls.
class DenominationInput extends StatefulWidget {
  final void Function(int total) onTotalChanged;

  const DenominationInput({super.key, required this.onTotalChanged});

  @override
  State<DenominationInput> createState() => _DenominationInputState();
}

class _DenominationInputState extends State<DenominationInput> {
  static final _f = NumberFormat('#,###', 'id');

  static const List<int> _values = [
    100000,
    50000,
    20000,
    10000,
    5000,
    2000,
    1000,
    500,
    200,
    100,
  ];

  /// value -> jumlah lembar/keping
  final Map<int, int> _counts = {};

  int get _total =>
      _values.fold(0, (sum, value) => sum + value * (_counts[value] ?? 0));

  int get _pieces => _counts.values.fold(0, (sum, count) => sum + count);

  String _format(int value) => _f.format(value);

  void _bump(int value, int delta) {
    final next = (_counts[value] ?? 0) + delta;
    setState(() {
      if (next <= 0) {
        _counts.remove(value);
      } else {
        _counts[value] = next;
      }
    });
    HapticFeedback.selectionClick();
    widget.onTotalChanged(_total);
  }

  void _reset() {
    if (_counts.isEmpty) return;
    setState(_counts.clear);
    HapticFeedback.mediumImpact();
    widget.onTotalChanged(0);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTotalHeader(),
        const SizedBox(height: 12),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 420 ? 3 : 2;
              return GridView.builder(
                padding: EdgeInsets.zero,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 78,
                ),
                itemCount: _values.length,
                itemBuilder: (context, index) => _buildTile(_values[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTotalHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.posBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.reserve.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Rp ${_format(_total)}',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$_pieces lembar/keping',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: _counts.isEmpty ? null : _reset,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Reset'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.reserve,
              disabledForegroundColor: Colors.white24,
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(int value) {
    final count = _counts[value] ?? 0;
    final hasCount = count > 0;

    return Semantics(
      button: true,
      label: 'Tambah pecahan ${_format(value)}',
      child: Material(
        color: hasCount
            ? AppColors.reserve.withValues(alpha: 0.16)
            : AppColors.posCardBg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: ValueKey('denom_$value'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => _bump(value, 1),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasCount ? AppColors.reserve : Colors.white24,
                width: hasCount ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _format(value),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (hasCount)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.reserve,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'x$count',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hasCount
                            ? 'Rp ${_format(value * count)}'
                            : 'Ketuk untuk tambah',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hasCount ? AppColors.accent : Colors.white38,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (hasCount)
                      GestureDetector(
                        key: ValueKey('denom_minus_$value'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _bump(value, -1),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.remove,
                            size: 16,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
