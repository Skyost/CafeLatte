import 'dart:async';

import 'package:cafe_latte/core/utils/background.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Subscription status and checkout for the authenticated notebook.
class SubscriptionPanel extends ConsumerStatefulWidget {
  /// Creates the subscription panel.
  const SubscriptionPanel({
    super.key,
    required this.session,
    required this.apiKey,
  });

  /// The authenticated notebook whose subscription is displayed.
  final Session session;

  /// Public native store key, available only for this distribution's own notebook.
  final String? apiKey;

  /// Only the distribution's own instance may assign an identity for native purchases.
  static String? keyFor(Session session) {
    if (session.local) {
      return null;
    }
    try {
      if (session.origin != normalizeOrigin(defaultInstance)) {
        return null;
      }
    } on FormatException {
      return null;
    }
    final String key = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => const String.fromEnvironment(
        'CAFELATTE_REVENUECAT_APPLE_KEY',
      ),
      TargetPlatform.android => const String.fromEnvironment(
        'CAFELATTE_REVENUECAT_GOOGLE_KEY',
      ),
      _ => '',
    };
    return key.isEmpty ? null : key;
  }

  @override
  ConsumerState<SubscriptionPanel> createState() => _SubscriptionPanelState();
}

class _SubscriptionPanelState extends ConsumerState<SubscriptionPanel> with WidgetsBindingObserver {
  bool? enabled;
  bool active = false;

  /// Whether this account receives complimentary access from its instance.
  bool exempt = false;
  bool busy = false;
  bool webAvailable = false;
  Future<void>? browserVisit;
  String? notice;

  /// Current store packages, including the localized amount charged at renewal.
  Offering? offering;

  /// Preferred interval when this storefront offers both packages.
  PackageType cycle = PackageType.monthly;

  /// Keep a single available package purchasable even if the other is unavailable.
  Package? get selectedPackage => cycle == PackageType.annual ? offering?.annual ?? offering?.monthly : offering?.monthly ?? offering?.annual;

  /// Web links in store builds depend on the storefront, independently of the server.
  Future<bool> permitsWebCheckout() async {
    if (widget.session.origin == normalizeOrigin(defaultInstance)) {
      return false;
    }
    if (kDebugMode || const bool.fromEnvironment('CAFELATTE_DIRECT_DISTRIBUTION')) {
      return true;
    }
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return false;
    }
    try {
      return await const MethodChannel('fr.cafelatte/storefront').invokeMethod<String>('countryCode') == 'USA';
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<Map<String, dynamic>> request(String path, {bool post = false}) {
    final Workspace w = ref.read(workspaceProvider);
    if (w.session != widget.session) {
      throw StateError(translations.common.notebookChanged);
    }
    return w.api.call(
      widget.session.origin,
      path,
      token: widget.session.token,
      method: post ? 'POST' : 'GET',
      body: post ? {} : null,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final Future<void>? visit = browserVisit;
    if (state != AppLifecycleState.resumed || visit == null) {
      return;
    }
    browserVisit = null;
    runInBackground(
      () async {
        await visit;
        if (mounted) {
          await load(refresh: true);
        }
      },
      name: 'subscription',
    );
  }

  Future<void> identify(String id) async {
    if (!await Purchases.isConfigured) {
      await Purchases.configure(
        PurchasesConfiguration(widget.apiKey!)..appUserID = id,
      );
    } else if (await Purchases.appUserID != id) {
      await Purchases.logIn(id);
    }
  }

  /// Apply the authenticated server's decision before showing any store actions.
  void applyStatus(Map<String, dynamic> status) {
    enabled = status['enabled'] == true;
    active = status['active'] == true;
    exempt = status['exempt'] == true;
  }

  Future<void> load({bool refresh = false}) async {
    await run(() async {
      final Map<String, dynamic> status = await request(
        refresh ? 'billing/refresh' : 'billing',
        post: refresh,
      );
      if (!mounted) {
        return;
      }
      final bool wasActive = active;
      applyStatus(status);
      if (refresh && active && !wasActive) {
        await ref.read(workspaceProvider).sync();
        if (!mounted) {
          return;
        }
      }
      if (enabled != true) {
        return;
      }
      if (widget.apiKey == null) {
        webAvailable = await permitsWebCheckout();
        return;
      }
      if (active) {
        return;
      }
      await identify(status['appUserId'] as String);
      offering = null;
      offering = (await Purchases.getOfferings()).current;
      if (selectedPackage == null) {
        notice = translations.subscription.plansUnavailable;
      }
    });
  }

  /// The browser authenticates the user on their instance before opening its RevenueCat checkout.
  void openWeb() {
    browserVisit = run(() async {
      webAvailable = await permitsWebCheckout();
      if (!mounted || !webAvailable) {
        return;
      }
      if (ref.read(workspaceProvider).session != widget.session) {
        throw StateError(translations.common.notebookChanged);
      }
      final String origin = normalizeOrigin(widget.session.origin);
      final Uri uri = active ? Uri.parse('$origin/connexion').replace(queryParameters: {'suivant': '/carnet/compte'}) : Uri.parse('$origin/inscription');
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } on PlatformException {
        // A missing or unavailable browser can also be reported as a platform error.
      }
      browserVisit = null;
      throw StateError(translations.subscription.browserFailed);
    });
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      await action();
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) != PurchasesErrorCode.purchaseCancelledError) {
        notice = translations.subscription.storeUnavailable;
      }
    } catch (e) {
      notice = message(e);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  /// Purchase the exact package displayed at the time of the tap, or restore previous purchases.
  Future<void> subscribe({Package? package}) => run(() async {
    final bool restore = package == null;
    final Map<String, dynamic> status = await request(
      restore ? 'billing' : 'billing/checkout',
      post: !restore,
    );
    if (!mounted) {
      return;
    }
    if (restore) {
      applyStatus(status);
      if (enabled != true) {
        await ref.read(workspaceProvider).sync();
        return;
      }
    }
    await identify(status['appUserId'] as String);
    if (!mounted) {
      return;
    }
    if (restore) {
      await Purchases.restorePurchases();
    } else {
      await Purchases.purchase(PurchaseParams.package(package));
    }
    if (!mounted) {
      return;
    }
    applyStatus(await request('billing/refresh', post: true));
    if (!mounted) {
      return;
    }
    if (active) {
      await ref.read(workspaceProvider).sync();
    } else {
      notice = restore ? translations.subscription.noActiveSubscription : translations.subscription.paymentPending;
    }
  });

  Future<void> manage() => run(() async {
    final Map<String, dynamic> result = await request('billing/portal', post: true);
    final Uri uri = Uri.parse(result['url'] as String);
    if (uri.scheme == 'https' && {'apps.apple.com', 'play.google.com'}.contains(uri.host)) {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError(translations.subscription.storeFailed);
      }
    } else {
      notice = translations.subscription.managedOnWeb;
    }
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: PaperPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(
            text: translations.subscription.title,
            icon: FLucideIcons.bookOpen,
          ),
          const SizedBox(height: 10),
          if (enabled == null && notice == null) Text(translations.subscription.checking),
          if (enabled == false) Text(exempt ? translations.subscription.complimentary : translations.subscription.freeOnServer),
          if (enabled == true)
            Text(
              active ? translations.subscription.active : translations.subscription.inactive,
            ),
          if (enabled == true && widget.apiKey == null) ...[
            if (webAvailable) ...[
              const SizedBox(height: 8),
              Text(
                translations.subscription.accountHint(authority: Uri.parse(widget.session.origin).authority, email: widget.session.email),
              ),
              const SizedBox(height: 12),
              FButton(
                onPress: busy ? null : openWeb,
                suffix: const Icon(FLucideIcons.externalLink),
                child: Text(
                  active ? translations.subscription.manageOnWeb : translations.subscription.subscribeOnWeb,
                ),
              ),
            ],
            const SizedBox(height: 8),
            FButton(
              variant: FButtonVariant.outline,
              onPress: busy ? null : () => load(refresh: true),
              child: Text(translations.subscription.check),
            ),
          ],
          if (selectedPackage case final Package package when enabled == true && !active) ...[
            const SizedBox(height: 12),
            if (offering?.monthly != null && offering?.annual != null) ...[
              Segmented<PackageType>(
                label: translations.subscription.interval,
                values: {
                  PackageType.monthly: translations.subscription.monthly,
                  PackageType.annual: translations.subscription.annual,
                },
                value: cycle,
                expand: true,
                onChanged: (value) => setState(() => cycle = value),
              ),
              const SizedBox(height: 8),
            ],
            FButton(
              onPress: busy ? null : () => subscribe(package: package),
              child: Text(
                package.packageType == PackageType.annual
                    ? translations.subscription.subscribeAnnually(priceString: package.storeProduct.priceString)
                    : translations.subscription.subscribeMonthly(priceString: package.storeProduct.priceString),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              translations.subscription.renewalHint,
            ),
            for (final link in {
              translations.subscription.terms: 'conditions',
              translations.subscription.privacy: 'confidentialite',
            }.entries)
              FButton(
                variant: FButtonVariant.ghost,
                onPress: () => run(() async {
                  if (!await launchUrl(
                    Uri.parse('${widget.session.origin}/${link.value}'),
                    mode: LaunchMode.externalApplication,
                  )) {
                    throw StateError(translations.subscription.pageFailed);
                  }
                }),
                child: Text(link.key),
              ),
          ],
          if (enabled == true && widget.apiKey != null) ...[
            const SizedBox(height: 8),
            FButton(
              variant: FButtonVariant.outline,
              onPress: busy
                  ? null
                  : active
                  ? manage
                  : subscribe,
              child: Text(active ? translations.subscription.manage : translations.subscription.restorePurchases),
            ),
          ],
          if (notice != null) ...[
            const SizedBox(height: 8),
            Text(notice!, style: TextStyle(color: context.palette.muted)),
            if (enabled != true || widget.apiKey != null) ...[
              const SizedBox(height: 8),
              FButton(
                variant: FButtonVariant.outline,
                onPress: busy ? null : load,
                child: Text(translations.subscription.refresh),
              ),
            ],
          ],
        ],
      ),
    ),
  );
}
