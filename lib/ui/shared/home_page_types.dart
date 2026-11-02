part of 'home_page.dart';

class _DragPayload {
  const _DragPayload({required this.paths});

  final List<String> paths;
}

class _EllipsisTooltipText extends StatelessWidget {
  const _EllipsisTooltipText(
    this.text, {
    required this.style,
    this.maxLines = 1,
  });

  final String text;
  final TextStyle style;
  final int maxLines;

  bool _isTruncated({
    required BuildContext context,
    required double maxWidth,
  }) {
    if (!maxWidth.isFinite || maxWidth <= 0) {
      return false;
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: maxLines,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(minWidth: 0, maxWidth: maxWidth);
    return painter.didExceedMaxLines || painter.size.width > maxWidth;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textWidget = Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
        final truncated = _isTruncated(
          context: context,
          maxWidth: constraints.maxWidth,
        );
        final aligned = Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: textWidget,
        );
        if (!truncated) {
          return aligned;
        }
        return Tooltip(
          message: text,
          waitDuration: const Duration(milliseconds: 350),
          showDuration: const Duration(seconds: 5),
          child: SizedBox(
            width: double.infinity,
            child: aligned,
          ),
        );
      },
    );
  }
}
