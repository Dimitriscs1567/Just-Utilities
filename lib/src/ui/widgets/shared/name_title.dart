import 'package:material_ui/material_ui.dart';

/// An app bar's title for a name that can be long, next to the currency
/// chip: on one line when it fits, else smaller, on two.
class NameTitle extends StatelessWidget {
  const NameTitle(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final line = TextPainter(
        text: TextSpan(text: name, style: DefaultTextStyle.of(context).style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = line.width <= constraints.maxWidth;
      line.dispose();
      return fits
          ? Text(name)
          : Text(
              name,
              // Two lines of it are as high as the app bar allows, larger
              // text sizes included.
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(height: 1.2),
              softWrap: true,
              maxLines: 2,
            );
    },
  );
}
