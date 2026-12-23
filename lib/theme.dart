import 'package:material_ui/material_ui.dart';

/// Mir Arab design: deep emerald night header, warm paper background, gold accents.
const brand = Color(0xFF0F7A64);
const brandDark = Color(0xFF0B2E28);
const brandDeep = Color(0xFF0F4A3F);
const brandGold = Color(0xFFE0B33A);
const paper = Color(0xFFF6F4EE);
const paperDark = Color(0xFF0C1311);

const headerGradient = LinearGradient(
  colors: [brandDark, brandDeep],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: brand,
    brightness: b,
    primary: dark ? const Color(0xFF4FD1B0) : brand,
    secondary: brandGold,
    surface: dark ? const Color(0xFF151E1B) : Colors.white,
  );
  final surface = dark ? const Color(0xFF151E1B) : Colors.white;
  final r16 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: dark ? paperDark : paper,
    cardTheme: CardThemeData(
      elevation: dark ? 0 : 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      color: surface,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: dark ? const BorderSide(color: Colors.white10) : BorderSide.none,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: brandDark,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE4E0D5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: brandGold,
      foregroundColor: brandDark,
      elevation: 3,
      extendedTextStyle: const TextStyle(fontWeight: FontWeight.w800),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: r16,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: r16)),
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    bottomSheetTheme: const BottomSheetThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      side: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE4E0D5)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brandDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    listTileTheme: ListTileThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    dividerTheme: DividerThemeData(color: dark ? Colors.white10 : const Color(0xFFECE8DE)),
  );
}

/// Bottom menu for phones: a dark floating pill.
class PillNavItem {
  final IconData icon, selectedIcon;
  final String label;
  final String? badge;
  const PillNavItem(this.icon, this.selectedIcon, this.label, {this.badge});
}

class PillNavBar extends StatelessWidget {
  final List<PillNavItem> items;
  final int selected;
  final ValueChanged<int> onTap;
  const PillNavBar({super.key, required this.items, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          height: 66,
          decoration: BoxDecoration(
            gradient: headerGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onTap(i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: i == selected ? brandGold.withValues(alpha: 0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Badge(
                        isLabelVisible: items[i].badge != null,
                        label: Text(items[i].badge ?? ''),
                        child: Icon(i == selected ? items[i].selectedIcon : items[i].icon,
                            color: i == selected ? brandGold : Colors.white70, size: 24),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(items[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == selected ? FontWeight.w800 : FontWeight.w500,
                            color: i == selected ? Colors.white : Colors.white60)),
                  ]),
                ),
              ),
          ]),
        ),
      );
}

/// Page body sitting on the dark header like a sheet with rounded top corners.
class SheetBody extends StatelessWidget {
  final Widget child;
  const SheetBody({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: brandDark,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: child),
        ),
      );
}
