import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../models/audience_age.dart';

enum RewardedAdResult {
  earned,
  notEarned,
  unavailable,
}

class AdsService {
  AdsService._();

  static final AdsService instance = AdsService._();

  // CI and device-testing builds use Google's test ad units by default.
  // Enable the NOIRIX production units only for the final Play Store build
  // with --dart-define=NOIRIX_USE_PRODUCTION_ADS=true.
  static const bool _useProductionAds = bool.fromEnvironment(
    'NOIRIX_USE_PRODUCTION_ADS',
    defaultValue: false,
  );
  static const String _rewardedTestAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _interstitialTestAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _rewardedProductionAdUnitId =
      'ca-app-pub-7210078349726085/8500004093';
  static const String _interstitialProductionAdUnitId =
      'ca-app-pub-7210078349726085/3746370864';

  static String get _rewardedAdUnitId => _useProductionAds
      ? _rewardedProductionAdUnitId
      : _rewardedTestAdUnitId;
  static String get _interstitialAdUnitId => _useProductionAds
      ? _interstitialProductionAdUnitId
      : _interstitialTestAdUnitId;

  RewardedAd? _rewardedAd;
  Future<RewardedAd?>? _rewardedLoadFuture;
  InterstitialAd? _interstitialAd;
  bool _interstitialLoading = false;
  bool _initialized = false;
  bool _canRequestAds = false;
  bool _privacyOptionsRequired = false;

  bool get isPrivacyOptionsRequired => _privacyOptionsRequired;

  int _closedPreviewCount = 0;
  DateTime? _lastInterstitialShownAt;

  Future<void> initializeForAudience(AudienceAgeGroup audience) async {
    if (_initialized) return;

    final ageTreatment = switch (audience) {
      AudienceAgeGroup.child || AudienceAgeGroup.unknown =>
        AgeRestrictedTreatment.child,
      AudienceAgeGroup.teen => AgeRestrictedTreatment.teen,
      AudienceAgeGroup.adult => AgeRestrictedTreatment.unspecified,
    };
    final isUnder18 = audience != AudienceAgeGroup.adult;

    try {
      // Refresh consent on every app launch and show Google's consent form
      // when required. Ads remain disabled unless UMP permits ad requests.
      _canRequestAds = await _gatherConsent(
        underAgeOfConsent: audience == AudienceAgeGroup.child ||
            audience == AudienceAgeGroup.unknown,
      );
      if (!_canRequestAds) return;

      // Apply age treatment before initializing the Mobile Ads SDK.
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          ageRestrictedTreatment: ageTreatment,
          maxAdContentRating: isUnder18 ? MaxAdContentRating.g : null,
        ),
      );
      await MobileAds.instance.initialize();
      _initialized = true;
      unawaited(_loadRewardedAd().then<void>((_) {}));
      _loadInterstitialAd();
    } catch (_) {
      // Browsing must remain available if consent or ad setup fails.
      _canRequestAds = false;
    }
  }

  Future<bool> _gatherConsent({required bool underAgeOfConsent}) async {
    final completer = Completer<void>();

    Future<void> refreshPrivacyOptions() async {
      try {
        _privacyOptionsRequired =
            await ConsentInformation.instance
                .getPrivacyOptionsRequirementStatus() ==
            PrivacyOptionsRequirementStatus.required;
      } catch (_) {
        _privacyOptionsRequired = false;
      }
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(
        tagForUnderAgeOfConsent: underAgeOfConsent,
      ),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        } catch (_) {
          // Check the SDK's current consent state below.
        }
        await refreshPrivacyOptions();
        if (!completer.isCompleted) completer.complete();
      },
      (_) async {
        // UMP can retain a valid previous consent decision after a network
        // error. canRequestAds() below decides whether ads may still load.
        await refreshPrivacyOptions();
        if (!completer.isCompleted) completer.complete();
      },
    );

    await completer.future;
    try {
      return await ConsentInformation.instance.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  Future<void> showPrivacyOptionsForm() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((_) {});
      _canRequestAds = await ConsentInformation.instance.canRequestAds();
      _privacyOptionsRequired =
          await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;

      if (!_canRequestAds) {
        _rewardedAd?.dispose();
        _rewardedAd = null;
        _interstitialAd?.dispose();
        _interstitialAd = null;
      } else if (_initialized) {
        unawaited(_loadRewardedAd().then<void>((_) {}));
        _loadInterstitialAd();
      }
    } catch (_) {
      // Keep the app usable if the privacy options form cannot be shown.
    }
  }

  Future<RewardedAd?> _loadRewardedAd() {
    if (!_initialized || !_canRequestAds) {
      return Future<RewardedAd?>.value(null);
    }

    final existingAd = _rewardedAd;
    if (existingAd != null) {
      return Future<RewardedAd?>.value(existingAd);
    }

    final existingLoad = _rewardedLoadFuture;
    if (existingLoad != null) {
      return existingLoad;
    }

    final completer = Completer<RewardedAd?>();
    _rewardedLoadFuture = completer.future;

    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedLoadFuture = null;
          if (!_canRequestAds) {
            ad.dispose();
            completer.complete(null);
            return;
          }
          _rewardedAd = ad;
          completer.complete(ad);
        },
        onAdFailedToLoad: (_) {
          _rewardedLoadFuture = null;
          completer.complete(null);
        },
      ),
    );

    return completer.future;
  }

  Future<RewardedAdResult> showRewardedAd() async {
    if (!_initialized || !_canRequestAds) {
      return RewardedAdResult.unavailable;
    }
    RewardedAd? ad;
    try {
      ad = await _loadRewardedAd();
    } catch (_) {
      return RewardedAdResult.unavailable;
    }

    if (ad == null) {
      return RewardedAdResult.unavailable;
    }

    if (identical(_rewardedAd, ad)) {
      _rewardedAd = null;
    }
    unawaited(_loadRewardedAd().then<void>((_) {}));

    final completer = Completer<RewardedAdResult>();
    var rewardEarned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissedAd) {
        dismissedAd.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            rewardEarned
                ? RewardedAdResult.earned
                : RewardedAdResult.notEarned,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (failedAd, _) {
        failedAd.dispose();
        if (!completer.isCompleted) {
          completer.complete(RewardedAdResult.unavailable);
        }
      },
    );

    try {
      ad.show(
        onUserEarnedReward: (_, _) {
          rewardEarned = true;
        },
      );
    } catch (_) {
      ad.dispose();
      if (!completer.isCompleted) {
        completer.complete(RewardedAdResult.unavailable);
      }
    }

    return completer.future;
  }

  void _loadInterstitialAd() {
    if (!_initialized || !_canRequestAds || _interstitialAd != null || _interstitialLoading) {
      return;
    }

    _interstitialLoading = true;
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialLoading = false;
          if (!_canRequestAds) {
            ad.dispose();
            return;
          }
          _interstitialAd = ad;
        },
        onAdFailedToLoad: (_) {
          _interstitialLoading = false;
        },
      ),
    );
  }

  // A deliberately conservative placement: never on app launch or while a
  // wallpaper is being viewed. Only consider an ad after 8 previews have
  // been closed, and no more than once every 15 minutes.
  void onWallpaperPreviewClosed() {
    if (!_initialized || !_canRequestAds) return;
    _closedPreviewCount += 1;

    if (_closedPreviewCount < 8) {
      return;
    }

    final lastShown = _lastInterstitialShownAt;
    if (lastShown != null &&
        DateTime.now().difference(lastShown) < const Duration(minutes: 15)) {
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      _loadInterstitialAd();
      return;
    }

    _interstitialAd = null;
    _closedPreviewCount = 0;
    _lastInterstitialShownAt = DateTime.now();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissedAd) {
        dismissedAd.dispose();
        _loadInterstitialAd();
      },
      onAdFailedToShowFullScreenContent: (failedAd, _) {
        failedAd.dispose();
        _loadInterstitialAd();
      },
    );

    ad.show();
  }
}
