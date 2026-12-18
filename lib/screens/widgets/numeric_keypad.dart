import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Keypad angka di layar untuk input nominal, pengganti keyboard sistem.
/// Dipakai di pembayaran cash supaya dialog tidak bergeser saat IME muncul.
class NumericKeypad extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;

  /// Batas digit supaya nominal tidak merusak layout.
  final int maxDigits;

  const NumericKeypad({
    super.key,
    required this.value,
    required this.onChanged,
    this.maxDigits = 9,
  });

  @override
  State<NumericKeypad> createState() => _NumericKeypadState();
}

class _NumericKeypadState extends State<NumericKeypad> {
  // Nilai lokal supaya tap beruntun tetap terakumulasi walau parent belum
  // sempat rebuild di frame berikutnya.
  late int _value = widget.value;

  @override
  void didUpdateWidget(NumericKeypad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _value) _value = widget.value;
  }

  void _emit(int next) {
    if (next == _value) return;
    setState(() => _value = next);
    widget.onChanged(next);
  }

  void _appendDigit(int digit) {
    final current = _value == 0 ? '' : '$_value';
    if (current.length >= widget.maxDigits) return;
    final next = int.tryParse('$current$digit');
    if (next != null) _emit(next);
  }

  void _appendZeros() {
    final current = _value == 0 ? '' : '$_value';
    final room = widget.maxDigits - current.length;
    if (room <= 0) return;
    final zeros = '0' * (room < 3 ? room : 3);
    final next = int.tryParse('$current$zeros');
    if (next != null) _emit(next);
  }

  void _backspace() {
    if (_value == 0) return;
    _emit(_value ~/ 10);
  }

  void _clear() {
    if (_value == 0) return;
    HapticFeedback.mediumImpact();
    _emit(0);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _row([1, 2, 3]),
        _row([4, 5, 6]),
        _row([7, 8, 9]),
        Row(
          children: [
            _key(
              child: Text('000', style: _digitStyle(16)),
              onTap: _appendZeros,
              semanticsLabel: 'tiga nol',
            ),
            _key(
              child: Text('0', style: _digitStyle(20)),
              onTap: () => _appendDigit(0),
            ),
            _key(
              child: const Icon(Icons.backspace_outlined, size: 20),
              onTap: _backspace,
              onLongPress: _clear,
              semanticsLabel: 'Hapus, tekan lama untuk reset',
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(List<int> digits) {
    return Row(
      children: [
        for (final digit in digits)
          _key(
            child: Text('$digit', style: _digitStyle(20)),
            onTap: () => _appendDigit(digit),
            semanticsLabel: 'angka $digit',
          ),
      ],
    );
  }

  Widget _key({
    required Widget child,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    String? semanticsLabel,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Semantics(
          button: true,
          label: semanticsLabel,
          child: Material(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 40,
                child: Center(
                  child: IconTheme(
                    data: const IconThemeData(color: Colors.black87),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.black87),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _digitStyle(double size) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: Colors.black87,
    );
  }
}
