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

  // Google-provided test ad units are used until the NOIRIX ad flow is
  // verified. Production ad-unit IDs must only be enabled for release.
  static const String _rewardedTestAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _interstitialTestAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  RewardedAd? _rewardedAd;
  Future<RewardedAd?>? _rewardedLoadFuture;
  InterstitialAd? _interstitialAd;
  bool _interstitialLoading = false;
  bool _initialized = false;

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
      // Global settings are applied before SDK initialization and before any
      // rewarded or interstitial ad request is made.
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          ageRestrictedTreatment: ageTreatment,
          maxAdContentRating:
              isUnder18 ? MaxAdContentRating.g : null,
        ),
      );
      await MobileAds.instance.initialize();
      _initialized = true;
      unawaited(_loadRewardedAd().then<void>((_) {}));
      _loadInterstitialAd();
    } catch (_) {
      // Ads must never prevent NOIRIX from opening if SDK setup fails.
    }
  }

  Future<RewardedAd?> _loadRewardedAd() {
    if (!_initialized) {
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
      adUnitId: _rewardedTestAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _rewardedLoadFuture = null;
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
    if (!_initialized || _interstitialAd != null || _interstitialLoading) {
      return;
    }

    _interstitialLoading = true;
    InterstitialAd.load(
      adUnitId: _interstitialTestAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _interstitialLoading = false;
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
    if (!_initialized) return;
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
