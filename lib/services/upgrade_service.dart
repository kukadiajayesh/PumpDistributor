import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/upgrade_config.dart';
import '../firebase_options.dart';

class UpgradeService {
  static const _remoteConfigKey = 'app_upgrade_config'; // Make sure this matches your Firebase key
  static const _ignoreVersionKey = 'ignored_upgrade_version_code';
  static const _ignoreTimestampKey = 'ignored_upgrade_timestamp';
  static const _ignoreDurationDays = 3;

  /// Initializes Firebase and Remote Config, fetches the latest config,
  /// compares versions, and returns the applicable UpgradeConfig if an update is needed.
  static Future<UpgradeConfig?> checkForUpgrade() async {
    try {
      debugPrint('UpgradeService: Starting check for upgrade...');
      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
        debugPrint('UpgradeService: Running in tests, skipping upgrade check.');
        return null;
      }
      if (Firebase.apps.isEmpty) {
        debugPrint('UpgradeService: Initializing Firebase...');
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      final remoteConfig = FirebaseRemoteConfig.instance;
      // Set to 0 during debugging so it always fetches the latest JSON from Firebase
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(seconds: 0),
        ),
      );

      final activated = await remoteConfig.fetchAndActivate();
      debugPrint('UpgradeService: fetchAndActivate returned $activated');

      final configString = remoteConfig.getString(_remoteConfigKey);
      debugPrint(
        'UpgradeService: Fetched config string for key "$_remoteConfigKey": $configString',
      );

      if (configString.isEmpty) {
        debugPrint('UpgradeService: Config string is empty. Returning null.');
        return null;
      }

      final dynamic decoded = jsonDecode(configString);
      if (decoded is! List) {
        debugPrint(
          'UpgradeService: Decoded JSON is not a List. Returning null.',
        );
        return null;
      }

      final configs = decoded
          .map((e) => UpgradeConfig.fromJson(e as Map<String, dynamic>))
          .toList();
      debugPrint('UpgradeService: Parsed ${configs.length} configurations.');

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 0;
      debugPrint(
        'UpgradeService: Current app versionCode is $currentVersionCode',
      );

      UpgradeConfig? highestApplicableConfig;
      for (final config in configs) {
        debugPrint(
          'UpgradeService: Evaluating remote version ${config.versionCode} (current is $currentVersionCode)',
        );
        if (config.versionCode > currentVersionCode) {
          if (highestApplicableConfig == null ||
              config.versionCode > highestApplicableConfig.versionCode) {
            highestApplicableConfig = config;
          }
        }
      }

      if (highestApplicableConfig != null) {
        debugPrint(
          'UpgradeService: Highest applicable version found: ${highestApplicableConfig.versionCode} (force: ${highestApplicableConfig.forceUpdate})',
        );

        if (!highestApplicableConfig.forceUpdate) {
          final prefs = await SharedPreferences.getInstance();
          final ignoredVersion = prefs.getInt(_ignoreVersionKey);
          final ignoredTimestampMs = prefs.getInt(_ignoreTimestampKey);

          debugPrint(
            'UpgradeService: Ignored version is $ignoredVersion, timestamp $ignoredTimestampMs',
          );

          if (ignoredVersion == highestApplicableConfig.versionCode &&
              ignoredTimestampMs != null) {
            final ignoredDate = DateTime.fromMillisecondsSinceEpoch(
              ignoredTimestampMs,
            );
            final daysIgnored = DateTime.now().difference(ignoredDate).inDays;
            debugPrint(
              'UpgradeService: This version was ignored $daysIgnored days ago (limit $_ignoreDurationDays)',
            );

            if (daysIgnored < _ignoreDurationDays) {
              debugPrint(
                'UpgradeService: Still within the ignore duration. Skipping upgrade prompt.',
              );
              return null;
            }
          }
        }
      } else {
        debugPrint('UpgradeService: No applicable higher version found.');
      }

      return highestApplicableConfig;
    } catch (e, stack) {
      debugPrint('Upgrade check failed: $e\n$stack');
      return null;
    }
  }

  /// Records the user's choice to ignore an optional update for a few days.
  static Future<void> ignoreUpgrade(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_ignoreVersionKey, versionCode);
      await prefs.setInt(
        _ignoreTimestampKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {
      debugPrint('Failed to save ignore upgrade preference: $e');
    }
  }

  /// Opens the store listing for the app.
  static Future<void> openStoreListing() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final packageName = packageInfo.packageName;

      if (kIsWeb) return;

      late Uri url;
      if (defaultTargetPlatform == TargetPlatform.android) {
        url = Uri.parse('market://details?id=$packageName');
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        // Ideally we need the App Store ID, but as a fallback:
        url = Uri.parse(
          'itms-apps://itunes.apple.com/app/idYOUR_APP_ID_HERE',
        ); // TODO: Configure if needed, or fallback to generic store link
      } else {
        return;
      }

      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        // Fallback for Android
        if (defaultTargetPlatform == TargetPlatform.android) {
          final webUrl = Uri.parse(
            'https://play.google.com/store/apps/details?id=$packageName',
          );
          if (await canLaunchUrl(webUrl)) {
            await launchUrl(webUrl, mode: LaunchMode.externalApplication);
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to open store: $e');
    }
  }
}
