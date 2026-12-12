import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'l_text.dart';

/// Valve Oil's product palette, mapped onto Material roles (no generated tint).
abstract final class VoDesign {
  static const page = Color(0xFF0B0F15);
  static const canvas = Color(0xFF0D1117);
  static const surface = Color(0xFF161C25);
  static const inset = Color(0xFF1D2530);
  static const line = Color(0xFF2B3440);
  static const ink = Color(0xFFF0F0F0);
  static const secondary = Color(0xFFA3ADBA);
  static const amber = Color(0xFFF2B05A);
  static const rose = Color(0xFFF08A97);

  static ThemeData get theme {
    const scheme = ColorScheme.dark(
      primary: amber,
      onPrimary: Color(0xFF14100A),
      primaryContainer: Color(0xFF382A1B),
      onPrimaryContainer: amber,
      secondary: amber,
      onSecondary: Color(0xFF14100A),
      secondaryContainer: inset,
      onSecondaryContainer: ink,
      tertiary: amber,
      onTertiary: Color(0xFF14100A),
      error: rose,
      onError: Color(0xFF250A10),
      errorContainer: Color(0xFF3A1D29),
      onErrorContainer: rose,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: secondary,
      surfaceContainerLowest: page,
      surfaceContainerLow: canvas,
      surfaceContainer: surface,
      surfaceContainerHigh: inset,
      surfaceContainerHighest: inset,
      outline: Color(0xFF3A4553),
      outlineVariant: line,
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Montserrat',
      scaffoldBackgroundColor: canvas,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return base.copyWith(
      textTheme: base.textTheme
          .copyWith(
            headlineSmall: const TextStyle(
              fontSize: 24,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
            titleLarge: const TextStyle(
              fontSize: 21,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
            titleMedium: const TextStyle(
              fontSize: 16,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
            titleSmall: const TextStyle(
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
            bodyLarge: const TextStyle(fontSize: 15, height: 1.5),
            bodyMedium: const TextStyle(fontSize: 14, height: 1.5),
            bodySmall: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: secondary,
            ),
            labelLarge: const TextStyle(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          )
          .apply(fontFamily: 'Montserrat', bodyColor: ink, displayColor: ink),
      appBarTheme: const AppBarTheme(
        backgroundColor: page,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF11161E),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: amber, width: 2),
        ),
        labelStyle: const TextStyle(color: secondary),
        floatingLabelStyle: const TextStyle(color: amber),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: line),
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          shape: WidgetStatePropertyAll(shape),
          side: const WidgetStatePropertyAll(BorderSide(color: line)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primaryContainer
                : surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? amber : secondary,
          ),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: amber,
        unselectedLabelColor: secondary,
        indicatorColor: amber,
        dividerColor: line,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: page,
        indicatorColor: scheme.primaryContainer,
        height: 76,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? amber : secondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? amber : secondary,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: page,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: const IconThemeData(color: amber),
        selectedLabelTextStyle: const TextStyle(color: amber),
        unselectedLabelTextStyle: const TextStyle(color: secondary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: line),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        space: 24,
        thickness: 1,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        iconColor: secondary,
        selectedColor: amber,
        selectedTileColor: Color(0xFF382A1B),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: inset,
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: inset,
        contentTextStyle: const TextStyle(fontFamily: 'Montserrat', color: ink),
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: amber),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: secondary,
        collapsedIconColor: secondary,
        tilePadding: EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
    );
  }
}

/// Scrollable form measure stays readable on landscape and larger windows.
class VoList extends StatelessWidget {
  const VoList({
    required this.children,
    this.padding = const EdgeInsets.all(20),
    super.key,
  });
  final List<Widget> children;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final extra = ((constraints.maxWidth - 680) / 2).clamp(
        0.0,
        double.infinity,
      );
      return ListView(
        padding: padding.add(EdgeInsets.symmetric(horizontal: extra)),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: children,
      );
    },
  );
}

class VoHeading extends StatelessWidget {
  const VoHeading(this.title, {this.subtitle, super.key});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LText(title, style: Theme.of(context).textTheme.titleLarge),
      if (subtitle != null) ...[
        const SizedBox(height: 6),
        LText(subtitle!, style: Theme.of(context).textTheme.bodySmall),
      ],
    ],
  );
}

class VoNotice extends StatelessWidget {
  const VoNotice(this.text, {this.error = false, this.busy = false, super.key});
  final String text;
  final bool error;
  final bool busy;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: error
            ? Theme.of(context).colorScheme.errorContainer
            : VoDesign.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: VoDesign.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (busy)
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(
              error ? Icons.error_outline : Icons.info_outline,
              size: 20,
              color: error ? VoDesign.rose : VoDesign.secondary,
            ),
          const SizedBox(width: 10),
          Expanded(
            child: LText(
              text,
              style: TextStyle(
                color: error ? VoDesign.rose : VoDesign.secondary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class VoDataRow extends StatelessWidget {
  const VoDataRow({
    required this.label,
    required this.value,
    this.leading,
    super.key,
  });
  final String label;
  final String value;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 300 ||
            MediaQuery.textScalerOf(context).scale(14) > 20;
        final content = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(child: LText(value)),
          ],
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LText(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 3),
              content,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 124,
              child: LText(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            Expanded(child: content),
          ],
        );
      },
    ),
  );
}

/// Paired numeric fields become a vertical group instead of truncating labels.
class VoFieldPair extends StatelessWidget {
  const VoFieldPair({required this.first, required this.second, super.key});
  final Widget first;
  final Widget second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 340 ||
          MediaQuery.textScalerOf(context).scale(14) > 19) {
        return Column(children: [first, const SizedBox(height: 12), second]);
      }
      return Row(
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    },
  );
}

class VoTechnical extends StatelessWidget {
  const VoTechnical({required this.title, required this.text, super.key});
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: ExpansionTile(
      title: LText(title, style: Theme.of(context).textTheme.titleSmall),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SelectableText(
            text,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Oil-can family mark adapted from Valve Oil's Logo.tsx, without old text.
class VoMark extends StatelessWidget {
  const VoMark({this.size = 32, super.key});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size(size, size), painter: _OilMarkPainter()),
  );
}

class _OilMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * .27, size.height * .04);
    canvas.scale(size.width / 470, size.height / 510);
    final ink = Paint()..color = VoDesign.ink;
    final amber = Paint()..color = VoDesign.amber;
    final crimson = Paint()..color = const Color(0xFFC84A5A);
    canvas.drawRect(const Rect.fromLTWH(0, 150, 200, 190), ink);
    canvas.drawOval(const Rect.fromLTWH(0, 308, 200, 64), ink);
    canvas.drawOval(const Rect.fromLTWH(0, 118, 200, 64), amber);
    canvas.drawRect(const Rect.fromLTWH(86, 70, 28, 82), ink);
    canvas.drawRect(const Rect.fromLTWH(38, 34, 124, 38), crimson);
    canvas.drawOval(const Rect.fromLTWH(38, 15, 124, 38), crimson);
    canvas.drawOval(const Rect.fromLTWH(38, 53, 124, 38), crimson);
    final stroke = Paint()
      ..color = VoDesign.amber
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    for (final y in [190.0, 300.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(100, y + 30, 200, y),
        stroke,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(100, 392)
        ..cubicTo(114, 412, 130, 428, 130, 444)
        ..cubicTo(130, 482, 70, 482, 70, 444)
        ..cubicTo(70, 428, 86, 412, 100, 392),
      amber,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
