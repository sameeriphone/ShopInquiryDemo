import 'package:flutter/material.dart';

/// Possible outcomes recorded for a shop visit.
enum VisitOutcome {
  orderPlaced('Order Placed', Color(0xFF15803D), Color(0xFFDCFCE7), Icons.shopping_bag_outlined),
  interested('Interested', Color(0xFF0369A1), Color(0xFFE0F2FE), Icons.thumb_up_outlined),
  followUp('Follow-up', Color(0xFFB45309), Color(0xFFFEF3C7), Icons.schedule_outlined),
  notInterested('Not Interested', Color(0xFF6B7280), Color(0xFFF3F4F6), Icons.thumb_down_outlined),
  closed('Shop Closed', Color(0xFFB91C1C), Color(0xFFFEE2E2), Icons.store_mall_directory_outlined);

  const VisitOutcome(this.label, this.foregroundColor, this.backgroundColor, this.icon);

  final String label;
  final Color foregroundColor;
  final Color backgroundColor;
  final IconData icon;

  static VisitOutcome fromJson(String? value) {
    return VisitOutcome.values.firstWhere(
      (outcome) => outcome.name == value,
      orElse: () => VisitOutcome.followUp,
    );
  }
}

/// Local synchronization state for a persisted visit.
enum SyncStatus {
  pending,
  syncing,
  synced,
  failed;

  static SyncStatus fromJson(String? value) {
    return SyncStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => SyncStatus.pending,
    );
  }
}

/// A field-rep shop visit saved locally on the device.
class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.photoPath,
    this.syncStatus = SyncStatus.pending,
    this.syncAttempts = 0,
    this.syncedAt,
    this.nextRetryAt,
    this.lastError,
    this.remoteId,
  });

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String note;
  final String? photoPath;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final int syncAttempts;
  final DateTime? syncedAt;
  final DateTime? nextRetryAt;
  final String? lastError;
  final String? remoteId;

  bool isSameDay(DateTime date) {
    final localCreated = createdAt.toLocal();
    final localDate = date.toLocal();
    return localCreated.year == localDate.year &&
        localCreated.month == localDate.month &&
        localCreated.day == localDate.day;
  }

  Visit copyWith({
    String? id,
    String? shopName,
    VisitOutcome? outcome,
    String? note,
    String? photoPath,
    bool clearPhotoPath = false,
    DateTime? createdAt,
    SyncStatus? syncStatus,
    int? syncAttempts,
    DateTime? syncedAt,
    bool clearSyncedAt = false,
    DateTime? nextRetryAt,
    bool clearNextRetryAt = false,
    String? lastError,
    bool clearLastError = false,
    String? remoteId,
  }) {
    return Visit(
      id: id ?? this.id,
      shopName: shopName ?? this.shopName,
      outcome: outcome ?? this.outcome,
      note: note ?? this.note,
      photoPath: clearPhotoPath ? null : (photoPath ?? this.photoPath),
      createdAt: createdAt ?? this.createdAt,
      syncStatus: syncStatus ?? this.syncStatus,
      syncAttempts: syncAttempts ?? this.syncAttempts,
      syncedAt: clearSyncedAt ? null : (syncedAt ?? this.syncedAt),
      nextRetryAt: clearNextRetryAt ? null : (nextRetryAt ?? this.nextRetryAt),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      remoteId: remoteId ?? this.remoteId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'shopName': shopName,
      'outcome': outcome.name,
      'note': note,
      'photoPath': photoPath,
      'createdAt': createdAt.toIso8601String(),
      'syncStatus': syncStatus.name,
      'syncAttempts': syncAttempts,
      'syncedAt': syncedAt?.toIso8601String(),
      'nextRetryAt': nextRetryAt?.toIso8601String(),
      'lastError': lastError,
      'remoteId': remoteId,
    };
  }

  factory Visit.fromJson(Map<String, dynamic> json) {
    return Visit(
      id: json['id'] as String,
      shopName: json['shopName'] as String,
      outcome: VisitOutcome.fromJson(json['outcome'] as String?),
      note: (json['note'] as String?) ?? '',
      photoPath: json['photoPath'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      syncStatus: SyncStatus.fromJson(json['syncStatus'] as String?),
      syncAttempts: (json['syncAttempts'] as int?) ?? 0,
      syncedAt: json['syncedAt'] != null ? DateTime.parse(json['syncedAt'] as String) : null,
      nextRetryAt: json['nextRetryAt'] != null ? DateTime.parse(json['nextRetryAt'] as String) : null,
      lastError: json['lastError'] as String?,
      remoteId: json['remoteId'] as String?,
    );
  }
}

