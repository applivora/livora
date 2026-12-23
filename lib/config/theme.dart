import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';

class BuddyTheme {
  // Primary colors
  static const Color primaryColor = Color(
    0xFF3D82F2,
  ); // Blue color from the app images
  static const Color secondaryColor = Color(
    0xFF6BBBF7,
  ); // Lighter blue for secondary elements
  static const Color accentColor = Color(
    0xFF2D9CDB,
  ); // Accent color for highlights

  // Text colors
  static const Color textPrimaryColor = Color(
    0xFF2C3A47,
  ); // Dark color for primary text
  static const Color textSecondaryColor = Color(
    0xFF7F8C8D,
  ); // Gray for secondary text
  static const Color textLightColor = Color(
    0xFFFFFFFF,
  ); // White text for dark backgrounds

  // Background colors
  static const Color backgroundPrimaryColor = Color(
    0xFFFFFFFF,
  ); // White for primary background
  static const Color backgroundSecondaryColor = Color(
    0xFFF5F6FA,
  ); // Light gray for secondary background
  static const Color cardColor = Color(0xFFFFFFFF); // White for cards

  // Status colors
  static const Color successColor = Color(
    0xFF2ECC71,
  ); // Green for success states
  static const Color warningColor = Color(
    0xFFF1C40F,
  ); // Yellow for warning states
  static const Color errorColor = Color(0xFFE74C3C); // Red for error states
  static const Color infoColor = Color(
    0xFF3498DB,
  ); // Blue for information states

  // Border and divider colors
  static const Color borderColor = Color(0xFFE0E0E0); // Light gray for borders
  static const Color dividerColor = Color(
    0xFFECECEC,
  ); // Lighter gray for dividers

  // Button colors
  static const Color buttonPrimaryColor = primaryColor;
  static const Color buttonTextColor = textLightColor;

  // Spacing values
  static const double spacingXxs = 4.0;
  static const double spacingXs = 8.0;
  static const double spacingSm = 12.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;
  static const double spacingXxl = 48.0;

  // Border radius values
  static const double borderRadiusXs = 4.0;
  static const double borderRadiusSm = 8.0;
  static const double borderRadiusMd = 12.0;
  static const double borderRadiusLg = 16.0;
  static const double borderRadiusXl = 24.0;
  static const double borderRadiusXxl = 32.0;
  static const double borderRadiusCircular = 100.0;

  // Elevation values
  static const double elevationXs = 2.0;
  static const double elevationSm = 4.0;
  static const double elevationMd = 8.0;
  static const double elevationLg = 16.0;
  static const double elevationXl = 24.0;

  // Font sizes
  static const double fontSizeXs = 12.0;
  static const double fontSizeSm = 14.0;
  static const double fontSizeMd = 16.0;
  static const double fontSizeLg = 18.0;
  static const double fontSizeXl = 20.0;
  static const double fontSizeXxl = 24.0;
  static const double fontSizeDisplay = 32.0;

  // Icon sizes
  static const double iconSizeSm = 16.0;
  static const double iconSizeMd = 24.0;
  static const double iconSizeLg = 32.0;
  static const double iconSizeXl = 48.0;

  // Validation colors
  static const Color validationSuccessColor = Color(
    0xFF27AE60,
  ); // Darker green for success
  static const Color validationErrorColor = Color(0xFFE74C3C); // Red for errors
  static const Color validationWarningColor = Color(
    0xFFF39C12,
  ); // Orange for warnings
  static const Color validationInfoColor = Color(0xFF3498DB); // Blue for info
  static const Color validationNeutralColor = Color(
    0xFF95A5A6,
  ); // Gray for neutral states

  // Validation background colors
  static const Color validationSuccessBgColor = Color(
    0xFFD5F4E6,
  ); // Light green background
  static const Color validationErrorBgColor = Color(
    0xFFFADBD8,
  ); // Light red background
  static const Color validationWarningBgColor = Color(
    0xFFFDEAA7,
  ); // Light orange background
  static const Color validationInfoBgColor = Color(
    0xFFD6EAF8,
  ); // Light blue background

  // Validation border colors
  static const Color validationSuccessBorderColor = Color(0xFFA9DFBF);
  static const Color validationErrorBorderColor = Color(0xFFF5B7B1);
  static const Color validationWarningBorderColor = Color(0xFFF8C471);
  static const Color validationInfoBorderColor = Color(0xFFA9CCE3);

  // Validation text colors
  static const Color validationSuccessTextColor = Color(0xFF1E8449);
  static const Color validationErrorTextColor = Color(0xFFC0392B);
  static const Color validationWarningTextColor = Color(0xFFD68910);
  static const Color validationInfoTextColor = Color(0xFF2874A6);

  static ThemeData get lightTheme =>
      _build(LivoraTokens.light, Brightness.light);
  static ThemeData get darkTheme => _build(LivoraTokens.dark, Brightness.dark);

  static ThemeData _build(LivoraTokens t, Brightness brightness) {
    TextStyle text(double size, [FontWeight? weight, Color? color]) =>
        TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color ?? t.textPrimary,
        );
    final small = text(fontSizeSm, FontWeight.w600);
    final corner = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadiusSm),
    );
    const padding = EdgeInsets.symmetric(
      vertical: spacingSm,
      horizontal: spacingMd,
    );
    OutlineInputBorder field(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(borderRadiusSm),
      borderSide: side,
    );
    final scheme =
        brightness == Brightness.dark
            ? const ColorScheme.dark()
            : const ColorScheme.light();

    return ThemeData(
      brightness: brightness,
      extensions: [t],
      primaryColor: primaryColor,
      colorScheme: scheme.copyWith(
        primary: brightness == Brightness.dark ? primaryColor : t.primaryFill,
        onPrimary: t.onPrimary,
        secondary: secondaryColor,
        error: t.danger,
        surface: t.bg,
        onSurface: t.textPrimary,
        onSurfaceVariant: t.textSecondary,
        outline: t.border,
        outlineVariant: t.border,
      ),
      scaffoldBackgroundColor: t.bg,
      fontFamily: 'Roboto',
      textTheme: TextTheme(
        displayLarge: text(fontSizeDisplay, FontWeight.bold),
        displayMedium: text(fontSizeXxl, FontWeight.bold),
        displaySmall: text(fontSizeXl, FontWeight.bold),
        headlineMedium: text(fontSizeLg, FontWeight.w600),
        headlineSmall: text(fontSizeMd, FontWeight.w600),
        titleLarge: text(fontSizeMd, FontWeight.w600),
        titleMedium: small,
        titleSmall: text(fontSizeXs, FontWeight.w600),
        bodyLarge: text(fontSizeMd),
        bodyMedium: text(fontSizeSm),
        bodySmall: text(fontSizeXs, null, t.textSecondary),
        labelLarge: text(fontSizeSm, FontWeight.w600, t.primaryText),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: t.bg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: t.textPrimary),
        titleTextStyle: text(fontSizeLg, FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: elevationXs,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadiusMd),
        ),
        margin: const EdgeInsets.all(spacingXs),
      ),
      dialogTheme: DialogThemeData(backgroundColor: t.surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: t.surface),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.primaryFill,
          foregroundColor: t.onPrimary,
          elevation: elevationXs,
          shape: corner,
          padding: padding,
          textStyle: small,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.primaryText,
          side: BorderSide(color: t.primaryText),
          shape: corner,
          padding: padding,
          textStyle: small,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.primaryText,
          shape: corner,
          padding: const EdgeInsets.symmetric(
            vertical: spacingXs,
            horizontal: spacingSm,
          ),
          textStyle: small,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.surface,
        contentPadding: padding,
        border: field(BorderSide(color: t.border)),
        enabledBorder: field(BorderSide(color: t.border)),
        focusedBorder: field(BorderSide(color: t.primaryText, width: 1.5)),
        errorBorder: field(BorderSide(color: t.danger, width: 1.5)),
        hintStyle: text(fontSizeSm, null, t.textSecondary),
        labelStyle: text(fontSizeSm, null, t.textSecondary),
        errorStyle: text(fontSizeXs, null, t.danger),
      ),
      dividerTheme: DividerThemeData(
        color: t.border,
        space: spacingMd,
        thickness: 1,
      ),
      iconTheme: IconThemeData(color: t.textPrimary, size: iconSizeMd),
      tabBarTheme: TabBarThemeData(
        labelColor: t.primaryText,
        unselectedLabelColor: t.textSecondary,
        indicatorColor: t.primaryText,
        labelStyle: small,
        unselectedLabelStyle: small,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.primaryFill,
        foregroundColor: t.onPrimary,
        elevation: elevationSm,
        highlightElevation: elevationMd,
      ),
    );
  }

  // Card decorations
  static BoxDecoration get cardDecoration => BoxDecoration(
    color: cardColor,
    borderRadius: BorderRadius.circular(borderRadiusMd),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.05),
        blurRadius: 10,
        offset: const Offset(0, 2),
      ),
    ],
  );

  static BoxDecoration get featuredCardDecoration => BoxDecoration(
    color: cardColor,
    borderRadius: BorderRadius.circular(borderRadiusMd),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.1),
        blurRadius: 10,
        offset: const Offset(0, 4),
      ),
    ],
  );

  static BoxDecoration get fabShadowDecoration => BoxDecoration(
    color: Colors.transparent,
    shape: BoxShape.circle,
    boxShadow: [
      BoxShadow(
        color: primaryColor.withOpacity(0.3),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );

  // Custom search field decoration based on the images
  static InputDecoration searchInputDecoration({required String hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        color: textSecondaryColor.withOpacity(0.7),
        fontSize: fontSizeMd,
      ),
      prefixIcon: const Icon(Icons.search, color: textSecondaryColor),
      filled: true,
      fillColor: Colors.grey.shade100,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadiusMd),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(
        vertical: spacingSm,
        horizontal: spacingMd,
      ),
    );
  }

  // Room card decoration based on image 1
  static BoxDecoration get roomCardDecoration {
    return BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(borderRadiusMd),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  // Room available tag decoration based on image 1
  static BoxDecoration get roomAvailableTagDecoration {
    return BoxDecoration(
      color: successColor,
      borderRadius: BorderRadius.circular(borderRadiusXs),
    );
  }
  // Post ad button style based on image 2

  // Post ad button style based on image 2
  static ButtonStyle get postAdButtonStyle {
    return ElevatedButton.styleFrom(
      backgroundColor: primaryColor,
      foregroundColor: textLightColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadiusSm),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: spacingSm,
        horizontal: spacingMd,
      ),
    );
  }

  // Floating action button style based on both images
  static BoxDecoration get fabDecoration {
    return const BoxDecoration(shape: BoxShape.circle, color: primaryColor);
  }
}
