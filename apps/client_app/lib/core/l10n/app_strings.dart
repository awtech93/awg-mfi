import 'dart:ui' as ui show TextHeightBehavior;
import 'package:flutter/material.dart' as material;
import 'package:flutter/rendering.dart' as rendering show SelectionRegistrar;
import 'package:flutter/widgets.dart' as widgets;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../cache/local_cache_service.dart';
import 'fr_dictionary.dart';

final localeProvider = StateNotifierProvider<LocaleNotifier, String>((ref) {
  return LocaleNotifier();
});

class LocaleNotifier extends StateNotifier<String> {
  LocaleNotifier() : super(_initialLocale());

  static String _initialLocale() {
    final code = LocalCacheService.getPreferredLocale();
    AppStrings.currentLocale = code;
    return code;
  }

  Future<void> toggleLocale() async {
    final next = state == 'en' ? 'fr' : 'en';
    AppStrings.currentLocale = next;
    state = next;
    await LocalCacheService.setPreferredLocale(next);
  }

  Future<void> setLocale(String lang) async {
    final normalized = lang.toLowerCase().startsWith('fr') ? 'fr' : 'en';
    AppStrings.currentLocale = normalized;
    state = normalized;
    await LocalCacheService.setPreferredLocale(normalized);
  }
}

/// Propagates instant locale changes to every [Text], [RichText], and [Tooltip]
/// widget in the element tree (including `const` widgets).
class AppLocaleScope extends widgets.InheritedWidget {
  final String locale;

  const AppLocaleScope({
    super.key,
    required this.locale,
    required super.child,
  });

  static String? maybeOf(widgets.BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppLocaleScope>()
        ?.locale;
  }

  @override
  bool updateShouldNotify(covariant AppLocaleScope oldWidget) =>
      oldWidget.locale != locale;
}

/// Zero-Latency Hardcoded Bilingual Engine (English & French).
/// All translations resolve synchronously in memory (<1ms) with zero server calls.
class AppStrings {
  static String currentLocale = LocalCacheService.getPreferredLocale();

  static String of(String lang, String key) {
    final normalized = lang.toLowerCase().startsWith('fr') ? 'fr' : 'en';
    final map = normalized == 'fr' ? _fr : _en;
    return map[key] ?? _en[key] ?? key;
  }

  /// Synchronously translates any UI string into the active language.
  /// Returns [input] untouched when active language is `'en'`.
  static String tr(String input, [String? lang]) {
    final active = (lang ?? currentLocale).toLowerCase().startsWith('fr')
        ? 'fr'
        : 'en';
    if (active != 'fr' || input.isEmpty) return input;

    // Preserve surrounding whitespace if callers padded strings
    final leadingMatch = RegExp(r'^(\s*)').firstMatch(input)?.group(1) ?? '';
    final trailingMatch = RegExp(r'(\s*)$').firstMatch(input)?.group(1) ?? '';
    final core = input.trim();
    if (core.isEmpty) return input;

    final exact = lookupExactFrench(core);
    if (exact != null) return '$leadingMatch$exact$trailingMatch';

    // Handle multi-segment labels separated by " • " or " · " BEFORE
    // single-segment patterns so greedy prefix/suffix regexes cannot swallow segments.
    for (final sep in const [' • ', ' · ']) {
      if (core.contains(sep)) {
        final parts = core.split(sep);
        var changed = false;
        final translatedParts = <String>[];
        for (final part in parts) {
          final tPart = tr(part, 'fr');
          if (tPart != part) changed = true;
          translatedParts.add(tPart);
        }
        if (changed) {
          return '$leadingMatch${translatedParts.join(sep)}$trailingMatch';
        }
      }
    }

    final patternHit = translateDynamicFrenchPattern(core);
    if (patternHit != null) return '$leadingMatch$patternHit$trailingMatch';

    return input;
  }

  /// Recursively translates [widgets.TextSpan] subtrees for [RichText] & [Text.rich].
  static widgets.InlineSpan translateSpan(
    widgets.InlineSpan span, [
    String? lang,
  ]) {
    final active = (lang ?? currentLocale).toLowerCase().startsWith('fr')
        ? 'fr'
        : 'en';
    if (active != 'fr') return span;

    if (span is widgets.TextSpan) {
      final rawText = span.text;
      final translatedText = rawText == null ? null : tr(rawText, active);
      final translatedChildren = span.children
          ?.map((child) => translateSpan(child, active))
          .toList(growable: false);
      return widgets.TextSpan(
        text: translatedText,
        children: translatedChildren,
        style: span.style,
        recognizer: span.recognizer,
        mouseCursor: span.mouseCursor,
        onEnter: span.onEnter,
        onExit: span.onExit,
        semanticsLabel: span.semanticsLabel == null
            ? null
            : tr(span.semanticsLabel!, active),
        semanticsIdentifier: span.semanticsIdentifier,
        locale: span.locale,
        spellOut: span.spellOut,
      );
    }
    return span;
  }

  static const Map<String, String> _en = {
    'nav.financial_advisor': 'Financial Advisor',
    'nav.goals': 'Goals',
    'nav.markets': 'Markets',
    'nav.loans': 'Loans',
    'nav.insurance': 'Insurance',
    'nav.education': 'Education',
    'nav.subscription': 'Subscription',
    'nav.referral': 'Referral',
    'nav.settings': 'Settings',
    'nav.report': 'Report',
    'nav.wallet': 'Wallet',
    'nav.profile': 'Profile',
    'nav.notifications': 'Notifications',
    'nav.sign_out': 'Sign out',
    'advisor.hello': 'Hello',
    'advisor.hello_there': 'Hello there',
    'advisor.subtitle': 'How can I help you save or grow your money today?',
    'advisor.quick_suggestions': 'Quick suggestions',
    'advisor.prompt_1': 'Help me start saving and growing my money',
    'advisor.prompt_2': 'Review my active savings goals',
    'advisor.prompt_3': 'How do I save money automatically every month?',
    'goals.total_wealth': 'Total Goal Wealth',
    'goals.create_new': 'Create New Goal',
    'goals.active_goals': 'Active Goals',
    'goals.completed_goals': 'Completed Goals',
    'wallet.available_balance': 'Available Balance',
    'wallet.deposit': 'Deposit',
    'wallet.withdraw': 'Withdraw',
    'wallet.auto_sweep': 'Automated Goal Sweep',
  };

  static const Map<String, String> _fr = {
    'nav.financial_advisor': 'Conseiller Financier',
    'nav.goals': 'Objectifs',
    'nav.markets': 'Marchés',
    'nav.loans': 'Prêts',
    'nav.insurance': 'Assurance',
    'nav.education': 'Formation',
    'nav.subscription': 'Abonnement',
    'nav.referral': 'Parrainage',
    'nav.settings': 'Paramètres',
    'nav.report': 'Rapport',
    'nav.wallet': 'Portefeuille',
    'nav.profile': 'Profil',
    'nav.notifications': 'Notifications',
    'nav.sign_out': 'Se déconnecter',
    'advisor.hello': 'Bonjour',
    'advisor.hello_there': 'Bonjour',
    'advisor.subtitle':
        'Comment puis-je vous aider à épargner ou faire fructifier votre argent ?',
    'advisor.quick_suggestions': 'Suggestions rapides',
    'advisor.prompt_1': 'Aidez-moi à épargner et faire fructifier mon argent',
    'advisor.prompt_2': "Voir mes objectifs d'épargne actifs",
    'advisor.prompt_3': 'Comment épargner automatiquement chaque mois ?',
    'goals.total_wealth': 'Patrimoine Total des Objectifs',
    'goals.create_new': 'Créer un Objectif',
    'goals.active_goals': 'Objectifs Actifs',
    'goals.completed_goals': 'Objectifs Terminés',
    'wallet.available_balance': 'Solde Disponible',
    'wallet.deposit': 'Dépôt',
    'wallet.withdraw': 'Retrait',
    'wallet.auto_sweep': 'Transfert Automatique aux Objectifs',
  };
}

// =============================================================================
// DROP-IN REACTIVE NATIVE L10N WIDGETS (TRANSLATE ALL SCREENS IN <1MS)
// =============================================================================

/// Drop-in replacement for [widgets.Text] that translates strings natively
/// on-device via [AppStrings.tr] and rebuilds in the same frame on locale swap.
class Text extends widgets.Text {
  const Text(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  });

  const Text.rich(
    super.textSpan, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  }) : super.rich();

  @override
  String? get data {
    final raw = super.data;
    return raw == null ? null : AppStrings.tr(raw);
  }

  @override
  widgets.InlineSpan? get textSpan {
    final raw = super.textSpan;
    return raw == null ? null : AppStrings.translateSpan(raw);
  }

  @override
  String? get semanticsLabel {
    final raw = super.semanticsLabel;
    return raw == null ? null : AppStrings.tr(raw);
  }

  @override
  widgets.Widget build(widgets.BuildContext context) {
    final scopeLocale = AppLocaleScope.maybeOf(context);
    if (scopeLocale != null) {
      AppStrings.currentLocale = scopeLocale;
    }
    return super.build(context);
  }
}

/// Drop-in replacement for [widgets.RichText] that translates all nested
/// [widgets.TextSpan] elements natively on-device.
class RichText extends widgets.StatelessWidget {
  final widgets.InlineSpan text;
  final widgets.TextAlign textAlign;
  final widgets.TextDirection? textDirection;
  final bool softWrap;
  final widgets.TextOverflow overflow;
  final widgets.TextScaler textScaler;
  final int? maxLines;
  final widgets.Locale? locale;
  final widgets.StrutStyle? strutStyle;
  final widgets.TextWidthBasis textWidthBasis;
  final ui.TextHeightBehavior? textHeightBehavior;
  final rendering.SelectionRegistrar? selectionRegistrar;
  final widgets.Color? selectionColor;

  const RichText({
    super.key,
    required this.text,
    this.textAlign = widgets.TextAlign.start,
    this.textDirection,
    this.softWrap = true,
    this.overflow = widgets.TextOverflow.clip,
    this.textScaler = widgets.TextScaler.noScaling,
    this.maxLines,
    this.locale,
    this.strutStyle,
    this.textWidthBasis = widgets.TextWidthBasis.parent,
    this.textHeightBehavior,
    this.selectionRegistrar,
    this.selectionColor,
  });

  @override
  widgets.Widget build(widgets.BuildContext context) {
    final lang = AppLocaleScope.maybeOf(context) ?? AppStrings.currentLocale;
    return widgets.RichText(
      text: AppStrings.translateSpan(text, lang),
      textAlign: textAlign,
      textDirection: textDirection,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      locale: locale,
      strutStyle: strutStyle,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionRegistrar: selectionRegistrar,
      selectionColor: selectionColor,
    );
  }
}

/// Drop-in replacement for [material.InputDecoration] translating labels,
/// hints, helper text, prefixes, suffixes, and error text on-device.
@material.immutable
class InputDecoration extends material.InputDecoration {
  const InputDecoration({
    super.icon,
    super.iconColor,
    super.label,
    super.labelText,
    super.labelStyle,
    super.floatingLabelStyle,
    super.helper,
    super.helperText,
    super.helperStyle,
    super.helperMaxLines,
    super.hintText,
    super.hint,
    super.hintStyle,
    super.hintTextDirection,
    super.hintMaxLines,
    super.hintFadeDuration,
    super.maintainHintSize = true,
    super.maintainLabelSize = false,
    super.error,
    super.errorText,
    super.errorStyle,
    super.errorMaxLines,
    super.floatingLabelBehavior,
    super.floatingLabelAlignment,
    super.isCollapsed,
    super.isDense,
    super.contentPadding,
    super.prefixIcon,
    super.prefixIconConstraints,
    super.prefix,
    super.prefixText,
    super.prefixStyle,
    super.prefixIconColor,
    super.suffixIcon,
    super.suffix,
    super.suffixText,
    super.suffixStyle,
    super.suffixIconColor,
    super.suffixIconConstraints,
    super.counter,
    super.counterText,
    super.counterStyle,
    super.filled,
    super.fillColor,
    super.focusColor,
    super.hoverColor,
    super.errorBorder,
    super.focusedBorder,
    super.focusedErrorBorder,
    super.disabledBorder,
    super.enabledBorder,
    super.border,
    super.enabled = true,
    super.semanticCounterText,
    super.alignLabelWithHint,
    super.constraints,
    super.visualDensity,
  });

  @override
  String? get labelText =>
      super.labelText == null ? null : AppStrings.tr(super.labelText!);

  @override
  String? get hintText =>
      super.hintText == null ? null : AppStrings.tr(super.hintText!);

  @override
  String? get helperText =>
      super.helperText == null ? null : AppStrings.tr(super.helperText!);

  @override
  String? get errorText =>
      super.errorText == null ? null : AppStrings.tr(super.errorText!);

  @override
  String? get prefixText =>
      super.prefixText == null ? null : AppStrings.tr(super.prefixText!);

  @override
  String? get suffixText =>
      super.suffixText == null ? null : AppStrings.tr(super.suffixText!);

  @override
  String? get counterText =>
      super.counterText == null ? null : AppStrings.tr(super.counterText!);

  @override
  String? get semanticCounterText => super.semanticCounterText == null
      ? null
      : AppStrings.tr(super.semanticCounterText!);
}

/// Drop-in replacement for [material.Tooltip] translating tooltip messages on-device.
class Tooltip extends widgets.StatelessWidget {
  final String? message;
  final widgets.InlineSpan? richMessage;
  final widgets.BoxConstraints? constraints;
  final widgets.EdgeInsetsGeometry? padding;
  final widgets.EdgeInsetsGeometry? margin;
  final double? verticalOffset;
  final bool? preferBelow;
  final bool? excludeFromSemantics;
  final widgets.Decoration? decoration;
  final widgets.TextStyle? textStyle;
  final widgets.TextAlign? textAlign;
  final Duration? waitDuration;
  final Duration? showDuration;
  final Duration? exitDuration;
  final bool enableTapToDismiss;
  final material.TooltipTriggerMode? triggerMode;
  final bool? enableFeedback;
  final material.TooltipTriggeredCallback? onTriggered;
  final widgets.MouseCursor? mouseCursor;
  final bool? ignorePointer;
  final material.TooltipPositionDelegate? positionDelegate;
  final widgets.Widget? child;

  const Tooltip({
    super.key,
    this.message,
    this.richMessage,
    this.constraints,
    this.padding,
    this.margin,
    this.verticalOffset,
    this.preferBelow,
    this.excludeFromSemantics,
    this.decoration,
    this.textStyle,
    this.textAlign,
    this.waitDuration,
    this.showDuration,
    this.exitDuration,
    this.enableTapToDismiss = true,
    this.triggerMode,
    this.enableFeedback,
    this.onTriggered,
    this.mouseCursor,
    this.ignorePointer,
    this.positionDelegate,
    this.child,
  });

  @override
  widgets.Widget build(widgets.BuildContext context) {
    final lang = AppLocaleScope.maybeOf(context) ?? AppStrings.currentLocale;
    return material.Tooltip(
      message: message == null ? null : AppStrings.tr(message!, lang),
      richMessage: richMessage == null
          ? null
          : AppStrings.translateSpan(richMessage!, lang),
      constraints: constraints,
      padding: padding,
      margin: margin,
      verticalOffset: verticalOffset,
      preferBelow: preferBelow,
      excludeFromSemantics: excludeFromSemantics,
      decoration: decoration,
      textStyle: textStyle,
      textAlign: textAlign,
      waitDuration: waitDuration,
      showDuration: showDuration,
      exitDuration: exitDuration,
      enableTapToDismiss: enableTapToDismiss,
      triggerMode: triggerMode,
      enableFeedback: enableFeedback,
      onTriggered: onTriggered,
      mouseCursor: mouseCursor,
      ignorePointer: ignorePointer,
      positionDelegate: positionDelegate,
      child: child,
    );
  }
}
