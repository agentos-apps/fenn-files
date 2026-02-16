part of 'home_page.dart';

enum _ListSortColumn { name, createdTime, updatedTime, size }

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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: maxLines,
          textDirection: Directionality.of(context),
        )..layout(minWidth: 0, maxWidth: constraints.maxWidth);

        final truncated = painter.didExceedMaxLines;
        final textWidget = Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style,
        );

        if (!truncated) {
          return textWidget;
        }

        return Tooltip(message: text, child: textWidget);
      },
    );
  }
}
