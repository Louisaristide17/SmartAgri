import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../theme.dart';

/// Petit intitulé en capitales discrètes, au-dessus d'un titre ou d'une valeur.
class Kicker extends StatelessWidget {
  final String text;
  final Color color;
  const Kicker(this.text, {super.key, this.color = AppColors.muted});
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: color));
}

/// Carte blanche à bord fin, utilisée pour chaque bloc de contenu.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? border;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.border});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color ?? AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border ?? AppColors.line),
        ),
        padding: padding,
        child: child,
      );
}

/// En-tête d'un bloc : titre à gauche, action ou repère à droite.
class PanelHead extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const PanelHead(this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: Text(title, style: titleStyle(16))),
          if (trailing != null) trailing!,
        ]),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const Pill(this.text, {super.key, this.bg = AppColors.green100, this.fg = AppColors.green900});
  factory Pill.teinte(String text, Teinte t) => Pill(text, bg: t.fond, fg: t.texte);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
      );
}

class TagChip extends StatelessWidget {
  final String text;
  final Color bg;
  const TagChip(this.text, {super.key, this.bg = AppColors.surface3});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.line)),
        child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
      );
}

/// Pastille de couleur pour les légendes.
class Swatch extends StatelessWidget {
  final Color color;
  final double size;
  const Swatch(this.color, {super.key, this.size = 12});
  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3), border: Border.all(color: Colors.black12)));
}

class Fact extends StatelessWidget {
  final String label;
  final Widget value;
  const Fact(this.label, this.value, {super.key});
  factory Fact.text(String label, String value) =>
      Fact(label, Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Kicker(label), const SizedBox(height: 3), value]);
}

enum AlertTone { green, ochre, red }

/// Encadré d'information coloré, comme les alertes de l'interface web.
class AlertBox extends StatelessWidget {
  final AlertTone tone;
  final String title;
  final String? text;
  final IconData icon;
  const AlertBox({super.key, required this.tone, required this.title, this.text, this.icon = Icons.eco_outlined});

  factory AlertBox.verdict(Map<String, dynamic> verdict, {String? prefix}) {
    final code = verdict['code'] as String;
    return AlertBox(
      tone: code == 'favorable' ? AlertTone.green : (code == 'arrosage' ? AlertTone.ochre : AlertTone.red),
      title: '${prefix ?? ''}${verdict['libelle']}',
      text: verdict['explication'] as String?,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AlertTone.green => (AppColors.green100, AppColors.green900),
      AlertTone.ochre => (AppColors.ochre100, AppColors.ochre900),
      AlertTone.red => (AppColors.red100, AppColors.red700),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: fg),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: fg, fontSize: 14)),
            if (text != null) ...[
              const SizedBox(height: 3),
              Text(text!, style: TextStyle(color: fg, fontSize: 13, height: 1.4)),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Message centré quand une liste est vide ou qu'une donnée manque.
class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(10)),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
      );
}

/// Bloc grisé affiché pendant un chargement.
class Skeleton extends StatelessWidget {
  final double height;
  const Skeleton({super.key, this.height = 80});
  @override
  Widget build(BuildContext context) => Container(
      height: height, decoration: BoxDecoration(color: AppColors.line2, borderRadius: BorderRadius.circular(10)));
}

/// En-tête de page : repère, titre et texte d'introduction.
class PageHead extends StatelessWidget {
  final String kicker;
  final String title;
  final String? lead;
  final Widget? action;
  const PageHead({super.key, required this.kicker, required this.title, this.lead, this.action});
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final texts = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Kicker(kicker),
      const SizedBox(height: 6),
      Text(title, style: titleStyle(wide ? 28 : 24)),
      if (lead != null) ...[
        const SizedBox(height: 6),
        Text(lead!, style: const TextStyle(color: AppColors.ink2, fontSize: 14, height: 1.45)),
      ],
    ]);
    if (action == null) return texts;
    if (!wide) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [texts, const SizedBox(height: 14), action!]);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: texts), const SizedBox(width: 16), action!]);
  }
}

/// Logo SmartAgri : feuille stylisée sur fond clair.
class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 34});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _LogoPainter()));
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(9 * s)), Paint()..color = AppColors.bg);
    final stroke = Paint()
      ..color = AppColors.green900
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p = Path()
      ..moveTo(8 * s, 22 * s)
      ..cubicTo(14 * s, 22 * s, 18 * s, 19 * s, 20 * s, 12 * s)
      ..moveTo(8 * s, 22 * s)
      ..cubicTo(8 * s, 16 * s, 12 * s, 11 * s, 22 * s, 10 * s)
      ..cubicTo(21 * s, 18 * s, 17 * s, 22 * s, 8 * s, 22 * s)
      ..close();
    canvas.drawPath(p, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

void showToast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.red700 : AppColors.ink,
    ));
}

/// Champ de sélection avec libellé au-dessus, comme dans les formulaires web.
class LabeledDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;
  const LabeledDropdown({super.key, required this.label, required this.value, required this.items, required this.onChanged});
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: items.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
}

/// Bouton plein avec indicateur de chargement.
class BusyButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;
  const BusyButton({super.key, required this.label, required this.busy, this.onPressed, this.icon, this.outlined = false});
  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
            Text(label),
          ]);
    if (outlined) {
      return OutlinedButton(onPressed: busy ? null : onPressed, child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : child);
    }
    return FilledButton(onPressed: busy ? null : onPressed, child: child);
  }
}
