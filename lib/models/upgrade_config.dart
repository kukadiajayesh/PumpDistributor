class UpgradeConfig {
  final String versionName;
  final int versionCode;
  final bool forceUpdate;
  final String title;
  final String message;
  final String actionText;

  UpgradeConfig({
    required this.versionName,
    required this.versionCode,
    required this.forceUpdate,
    required this.title,
    required this.message,
    required this.actionText,
  });

  factory UpgradeConfig.fromJson(Map<String, dynamic> json) {
    return UpgradeConfig(
      versionName: json['versionName'] ?? '',
      versionCode: json['versionCode'] ?? 0,
      forceUpdate: json['forceUpdate'] ?? false,
      title: json['title'] ?? 'Update Available',
      message: json['message'] ?? 'A new version of the app is available.',
      actionText: json['actionText'] ?? 'Update',
    );
  }
}
