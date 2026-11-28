// Was duplicated verbatim in both layouts. Visuals are unchanged.
import 'package:flutter/material.dart';
import '../app_scope.dart';
import '../theme/app_tokens.dart';

class PrintButton extends StatelessWidget {
  final VoidCallback onPrint;

  const PrintButton({super.key, required this.onPrint});

  @override
  Widget build(BuildContext context) {
    // Subscribes only this widget: printer progress ticks (~66/s during transfer)
    // rebuild the button alone, not the whole screen.
    final printer = PrinterScope.of(context);
    final state = AppStateScope.of(context);

    final t = context.tokens;

    if (printer.isTransmitting) {
      return _ProgressButton(
        progress: printer.printProgress,
        color: t.onErrorContainer,
        fillColor: t.errorContainer,
        //color: Colors.red,
        //fillColor: Colors.red[100]!,
        label: 'ОТПРАВКА',
        suffix: '(СТОП)',
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        onPressed: printer.cancelPrint,
      );
    }

    if (printer.isPrinterPrinting) {
      return _ProgressButton(
        progress: printer.printProgress,
        color: t.onInfoContainer,
        fillColor: t.infoContainer,
        //color: Colors.blue,
        //fillColor: Colors.blue[100]!,
        label: 'ПЕЧАТЬ',
        suffix: '(ЖДИТЕ...)',
        duration: const Duration(milliseconds: 100),
        curve: Curves.linear,
        onPressed: () {}, // physical printing cannot be cancelled after 0xAD
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: (state.packedData == null || !printer.isConnected) ? null : onPrint,
        icon: const Icon(Icons.print),
        label: const Text('РАСПЕЧАТАТЬ'),
      ),
    );
  }
}

class _ProgressButton extends StatelessWidget {
  final double progress;
  final Color color;
  final Color fillColor;
  final String label;
  final String suffix;
  final Duration duration;
  final Curve curve;
  final VoidCallback onPressed;

  const _ProgressButton({
    required this.progress,
    required this.color,
    required this.fillColor,
    required this.label,
    required this.suffix,
    required this.duration,
    required this.curve,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color, width: 2),
          padding: EdgeInsets.zero,
        ),
        onPressed: onPressed,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: progress),
          duration: duration,
          curve: curve,
          builder: (context, value, child) {
            return Stack(
              alignment: Alignment.center,
              children: [
                FractionallySizedBox(
                  widthFactor: value.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: fillColor,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                Text(
                  '$label: ${(value * 100).toInt()}% $suffix',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: 16,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}