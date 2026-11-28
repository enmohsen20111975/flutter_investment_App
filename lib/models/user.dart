// ============================================================================
// مساعد الاستثمار Flutter - User & Auth Types
// ============================================================================

import 'json_helpers.dart';

class User {
  final String id;
  final String email;
  final String? username;
  final String? name;
  final String? image;
  final bool? isAdmin;
  final String? subscriptionTier;
  final String? defaultRiskTolerance;
  final String? phone;
  final bool? isActive;
  final bool? emailVerified;
  final String? lastLogin;
  final String? createdAt;
  
  User({
    required this.id,
    required this.email,
    this.username,
    this.name,
    this.image,
    this.isAdmin,
    this.subscriptionTier,
    this.defaultRiskTolerance,
    this.phone,
    this.isActive,
    this.emailVerified,
    this.lastLogin,
    this.createdAt
  });
  
  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] ?? '',
        email: json['email'] ?? '',
        username: json['username'] ?? json['display_name'] ?? json['displayname'],
        name: json['name'] ?? json['full_name'] ?? json['fullname'] ?? json['display_name'] ?? json['displayname'],
        image: json['image'] ?? json['photo_url'] ?? json['photoUrl'],
        isAdmin: parseBool(json['is_admin'] ?? json['isAdmin']),
        subscriptionTier: json['subscription_tier'] ?? json['subscriptionTier'] ?? json['tier'],
        defaultRiskTolerance: json['default_risk_tolerance'] ?? json['defaultRiskTolerance'],
        phone: json['phone'],
        isActive: parseBool(json['is_active'] ?? json['isActive']),
        emailVerified: parseBool(json['email_verified'] ?? json['emailVerified']),
        lastLogin: json['last_login'] ?? json['lastLogin'],
        createdAt: json['created_at'] ?? json['createdAt'],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'username': username,
        'name': name,
        'image': image,
        'is_admin': isAdmin,
        'subscription_tier': subscriptionTier,
        'default_risk_tolerance': defaultRiskTolerance,
        'phone': phone,
        'is_active': isActive,
        'email_verified': emailVerified,
        'last_login': lastLogin,
        'created_at': createdAt,
      };
}

class AuthResponse {
  final bool success;
  final String message;
  final String? messageAr;
  final User? user;
  final String? token;
  final String? tokenType;
  final int? expiresIn;
  final String? apiKey;
  final bool? isNewUser;
  
  AuthResponse({
    required this.success,
    required this.message,
    this.messageAr,
    this.user,
    this.token,
    this.tokenType,
    this.expiresIn,
    this.apiKey,
    this.isNewUser
  });
  
  factory AuthResponse.fromJson(Map<String, dynamic> json) => AuthResponse(
        success: json['success'] ?? false,
        message: json['message'] ?? '',
        messageAr: json['message_ar'],
        user: json['user'] != null ? User.fromJson(json['user']) : null,
        token: json['token'],
        tokenType: json['token_type'],
        expiresIn: parseInt(json['expires_in']),
        apiKey: json['api_key'],
        isNewUser: parseBool(json['is_new_user']),
      );
}

// Subscription Plan