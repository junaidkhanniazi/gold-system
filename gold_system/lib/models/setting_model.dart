import '../core/json_parsers.dart';

class SettingsModel {
  final int? id;
  final int? serverId;
  final String? shopName;
  final String? shopPhone;
  final String? shopAddress;
  final String? currency;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  // ── Receipt customization (added in DB v3) ────────────────────────
  /// One-line note shown under the shop name on every receipt.
  /// e.g. "Trusted jewelers since 1995".
  final String? receiptHeader;

  /// Closing line under the items table. e.g. "Thank you for your visit!".
  final String? receiptFooter;

  /// Multi-line terms/policy printed at the bottom of every receipt.
  final String? receiptTerms;

  /// Tax rate as a percentage (0–100). `null` ⇒ tax line hidden.
  final double? taxRate;

  /// Label for the tax line. e.g. "GST", "VAT", "Sales tax".
  final String? taxLabel;

  /// Show the gold "A" wordmark (or uploaded logo) on the receipt header.
  /// Stored as 1/0 in SQLite, exposed as bool here.
  final bool showShopLogo;

  /// Absolute path to a user-uploaded logo image. When set and
  /// [showShopLogo] is true, the receipt renders this image instead of
  /// the default "A" wordmark.
  final String? shopLogoPath;

  SettingsModel({
    this.id,
    this.serverId,
    this.shopName,
    this.shopPhone,
    this.shopAddress,
    this.currency,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
    this.receiptHeader,
    this.receiptFooter,
    this.receiptTerms,
    this.taxRate,
    this.taxLabel,
    this.showShopLogo = true,
    this.shopLogoPath,
  });

  factory SettingsModel.fromJson(Map<String, dynamic> json) {
    return SettingsModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      shopName: parseString(json['shopName']),
      shopPhone: parseString(json['shopPhone']),
      shopAddress: parseString(json['shopAddress']),
      currency: parseString(json['currency']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
      receiptHeader: parseString(json['receiptHeader']),
      receiptFooter: parseString(json['receiptFooter']),
      receiptTerms: parseString(json['receiptTerms']),
      taxRate: parseDoubleOrNull(json['taxRate']),
      taxLabel: parseString(json['taxLabel']),
      showShopLogo: parseBool(json['showShopLogo'], fallback: true),
      shopLogoPath: parseString(json['shopLogoPath']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'shopName': shopName,
        'shopPhone': shopPhone,
        'shopAddress': shopAddress,
        'currency': currency,
        'createdOn': createdOn,
        'userId': userId,
        'isSynced': isSynced,
        'receiptHeader': receiptHeader,
        'receiptFooter': receiptFooter,
        'receiptTerms': receiptTerms,
        'taxRate': taxRate,
        'taxLabel': taxLabel,
        'showShopLogo': showShopLogo ? 1 : 0,
        'shopLogoPath': shopLogoPath,
      };

  SettingsModel copyWith({
    int? id,
    int? serverId,
    String? shopName,
    String? shopPhone,
    String? shopAddress,
    String? currency,
    String? createdOn,
    int? userId,
    int? isSynced,
    String? receiptHeader,
    String? receiptFooter,
    String? receiptTerms,
    double? taxRate,
    String? taxLabel,
    bool? showShopLogo,
    String? shopLogoPath,
    bool clearShopLogoPath = false,
  }) {
    return SettingsModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      shopName: shopName ?? this.shopName,
      shopPhone: shopPhone ?? this.shopPhone,
      shopAddress: shopAddress ?? this.shopAddress,
      currency: currency ?? this.currency,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
      receiptHeader: receiptHeader ?? this.receiptHeader,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      receiptTerms: receiptTerms ?? this.receiptTerms,
      taxRate: taxRate ?? this.taxRate,
      taxLabel: taxLabel ?? this.taxLabel,
      showShopLogo: showShopLogo ?? this.showShopLogo,
      shopLogoPath:
          clearShopLogoPath ? null : (shopLogoPath ?? this.shopLogoPath),
    );
  }

}
