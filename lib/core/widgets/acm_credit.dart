import 'package:material_ui/material_ui.dart';

class AcmMark extends StatelessWidget {
  const AcmMark({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/acm.png',
        width: size,
        height: size,
        excludeFromSemantics: true,
      );
}

class AcmCredit extends StatelessWidget {
  const AcmCredit({super.key, this.stacked = false});
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = theme.textTheme.bodySmall;
    final name = (stacked ? theme.textTheme.titleSmall : label)?.copyWith(
        fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      AcmMark(size: stacked ? 38 : 27),
      const SizedBox(width: 9),
      Flexible(
        child: stacked
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text('Developed by', style: label),
                    Text('ACM VNIT', style: name)
                  ])
            : Text.rich(
                TextSpan(text: 'Developed by ', style: label, children: [
                TextSpan(text: 'ACM VNIT', style: name),
              ])),
      ),
    ]);
  }
}
