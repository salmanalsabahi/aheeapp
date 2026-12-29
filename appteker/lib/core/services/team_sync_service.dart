import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum TeamRole {
  none,
  owner,
  cashier,
  rep,
  secretary;

  String get id => switch (this) {
        TeamRole.none => 'none',
        TeamRole.owner => 'owner',
        TeamRole.cashier => 'cashier',
        TeamRole.rep => 'rep',
        TeamRole.secretary => 'secretary',
      };

  String get arabicLabel => switch (this) {
        TeamRole.none => 'حساب فردي',
        TeamRole.owner => 'المدير / صاحب الحساب الرئيسي',
        TeamRole.cashier => 'موظف كاشير (بيع وطباعة فقط)',
        TeamRole.rep => 'مندوب توزيع ميداني',
        TeamRole.secretary => 'سكرتيرة العيادة',
      };

  bool get canViewProfits => this == TeamRole.none || this == TeamRole.owner;
  bool get canAccessSettings => this == TeamRole.none || this == TeamRole.owner;
  bool get canManageTeam => this == TeamRole.owner;

  static TeamRole fromId(String? raw) {
    return switch (raw) {
      'owner' => TeamRole.owner,
      'cashier' => TeamRole.cashier,
      'rep' => TeamRole.rep,
      'secretary' => TeamRole.secretary,
      _ => TeamRole.none,
    };
  }
}

class TeamMemberSummary {
  final String id;
  final String name;
  final String phone;
  final TeamRole role;
  final DateTime createdAt;
  final DateTime lastSeenAt;

  const TeamMemberSummary({
    required this.id,
    required this.name,
    this.phone = '',
    required this.role,
    required this.createdAt,
    required this.lastSeenAt,
  });

  factory TeamMemberSummary.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return TeamMemberSummary(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      role: TeamRole.fromId(json['role'] as String?),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      lastSeenAt: DateTime.tryParse(json['lastSeenAt'] as String? ?? '') ?? now,
    );
  }
}

class TeamInviteItem {
  final String id;
  final String code;
  final String memberName;
  final String phone;
  final TeamRole role;
  final DateTime expiresAt;
  final String inviteLink;

  const TeamInviteItem({
    required this.id,
    required this.code,
    required this.memberName,
    this.phone = '',
    required this.role,
    required this.expiresAt,
    this.inviteLink = '',
  });

  factory TeamInviteItem.fromJson(Map<String, dynamic> json) {
    return TeamInviteItem(
      id: json['id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      memberName: json['memberName'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      role: TeamRole.fromId(json['role'] as String?),
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? '') ??
          DateTime.now().add(const Duration(hours: 72)),
      inviteLink: json['inviteLink'] as String? ?? '',
    );
  }
}

class TeamEventRecord {
  final int seq;
  final String id;
  final String type;
  final String actorId;
  final String actorName;
  final TeamRole actorRole;
  final DateTime createdAt;
  final Map<String, dynamic> payload;

  const TeamEventRecord({
    required this.seq,
    required this.id,
    required this.type,
    required this.actorId,
    required this.actorName,
    required this.actorRole,
    required this.createdAt,
    required this.payload,
  });

  factory TeamEventRecord.fromJson(Map<String, dynamic> json) {
    return TeamEventRecord(
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? '',
      actorId: json['actorId'] as String? ?? '',
      actorName: json['actorName'] as String? ?? '',
      actorRole: TeamRole.fromId(json['actorRole'] as String?),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'] as Map)
          : const {},
    );
  }
}

class TeamSessionState {
  final String teamId;
  final String businessName;
  final String ownerName;
  final String memberId;
  final String memberName;
  final TeamRole role;
  final String token;
  final int lastSeq;
  final bool isConnected;
  final String? lastBannerMessage;
  final List<TeamEventRecord> recentEvents;

  const TeamSessionState({
    this.teamId = '',
    this.businessName = '',
    this.ownerName = '',
    this.memberId = '',
    this.memberName = '',
    this.role = TeamRole.none,
    this.token = '',
    this.lastSeq = 0,
    this.isConnected = false,
    this.lastBannerMessage,
    this.recentEvents = const [],
  });

  bool get isInTeam =>
      teamId.isNotEmpty && token.isNotEmpty && role != TeamRole.none;
  bool get isOwner => role == TeamRole.owner;
  bool get isCashier => role == TeamRole.cashier;
  bool get isRep => role == TeamRole.rep;
  bool get isSecretary => role == TeamRole.secretary;
  bool get canViewProfits => role.canViewProfits;
  bool get canAccessSettings => role.canAccessSettings;

  TeamSessionState copyWith({
    String? teamId,
    String? businessName,
    String? ownerName,
    String? memberId,
    String? memberName,
    TeamRole? role,
    String? token,
    int? lastSeq,
    bool? isConnected,
    String? lastBannerMessage,
    bool clearBanner = false,
    List<TeamEventRecord>? recentEvents,
  }) {
    return TeamSessionState(
      teamId: teamId ?? this.teamId,
      businessName: businessName ?? this.businessName,
      ownerName: ownerName ?? this.ownerName,
      memberId: memberId ?? this.memberId,
      memberName: memberName ?? this.memberName,
      role: role ?? this.role,
      token: token ?? this.token,
      lastSeq: lastSeq ?? this.lastSeq,
      isConnected: isConnected ?? this.isConnected,
      lastBannerMessage:
          clearBanner ? null : (lastBannerMessage ?? this.lastBannerMessage),
      recentEvents: recentEvents ?? this.recentEvents,
    );
  }

  Map<String, dynamic> toSessionJson() => {
        'teamId': teamId,
        'businessName': businessName,
        'ownerName': ownerName,
        'memberId': memberId,
        'memberName': memberName,
        'role': role.id,
        'token': token,
        'lastSeq': lastSeq,
      };

  factory TeamSessionState.fromSessionJson(Map<String, dynamic> json) {
    return TeamSessionState(
      teamId: json['teamId'] as String? ?? '',
      businessName: json['businessName'] as String? ?? '',
      ownerName: json['ownerName'] as String? ?? '',
      memberId: json['memberId'] as String? ?? '',
      memberName: json['memberName'] as String? ?? '',
      role: TeamRole.fromId(json['role'] as String?),
      token: json['token'] as String? ?? '',
      lastSeq: (json['lastSeq'] as num?)?.toInt() ?? 0,
    );
  }
}

class TeamSyncException implements Exception {
  final String message;
  const TeamSyncException(this.message);
  @override
  String toString() => message;
}

class TeamSyncService {
  static const String _sessionPrefsKey = 'munazzam_team_session_v1';
  static const String _baseUrl = String.fromEnvironment(
    'AI_API_BASE_URL',
    defaultValue:
        'https://ais-pre-d3hlzxv5hgaae6cex74rc4-179686310005.europe-west2.run.app',
  );

  final SharedPreferences _prefs;

  TeamSyncService(this._prefs);

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  TeamSessionState loadSavedSession() {
    final raw = _prefs.getString(_sessionPrefsKey);
    if (raw == null || raw.isEmpty) return const TeamSessionState();
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return TeamSessionState.fromSessionJson(map);
      }
    } catch (_) {}
    return const TeamSessionState();
  }

  Future<void> saveSession(TeamSessionState session) async {
    if (!session.isInTeam) {
      await _prefs.remove(_sessionPrefsKey);
      return;
    }
    await _prefs.setString(_sessionPrefsKey, jsonEncode(session.toSessionJson()));
  }

  Future<void> clearSession() async {
    await _prefs.remove(_sessionPrefsKey);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    try {
      late http.Response res;
      final uri = _uri(path);
      if (method == 'POST') {
        res = await http
            .post(uri, headers: headers, body: jsonEncode(body ?? const {}))
            .timeout(const Duration(seconds: 20));
      } else if (method == 'DELETE') {
        res = await http
            .delete(uri, headers: headers)
            .timeout(const Duration(seconds: 20));
      } else {
        res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 20));
      }

      final text = utf8.decode(res.bodyBytes).trim();
      Map<String, dynamic>? parsed;
      if (text.isNotEmpty) {
        try {
          final raw = jsonDecode(text);
          if (raw is Map<String, dynamic>) parsed = raw;
        } catch (_) {}
      }

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return parsed ?? <String, dynamic>{};
      }
      final err = parsed?['error'] as String?;
      throw TeamSyncException(
        (err != null && err.isNotEmpty)
            ? err
            : 'تعذر مزامنة الفريق (رمز ${res.statusCode}).',
      );
    } on TeamSyncException {
      rethrow;
    } on TimeoutException {
      throw const TeamSyncException('انتهت مهلة الاتصال بخادم الفريق.');
    } catch (_) {
      throw const TeamSyncException('تعذر الاتصال بخادم المزامنة اللحظية.');
    }
  }

  Future<TeamSessionState> createTeam({
    required String businessName,
    required String ownerName,
    String phone = '',
  }) async {
    final json = await _request('POST', '/api/team/create', body: {
      'businessName': businessName.trim(),
      'ownerName': ownerName.trim(),
      'phone': phone.trim(),
    });
    final session = TeamSessionState(
      teamId: json['teamId'] as String? ?? '',
      businessName: json['businessName'] as String? ?? businessName,
      ownerName: json['ownerName'] as String? ?? ownerName,
      memberId: json['memberId'] as String? ?? '',
      memberName: ownerName.trim(),
      role: TeamRole.owner,
      token: json['token'] as String? ?? '',
      lastSeq: (json['latestSeq'] as num?)?.toInt() ?? 0,
      isConnected: true,
    );
    await saveSession(session);
    return session;
  }

  Future<TeamInviteItem> createInvite({
    required String token,
    required String memberName,
    required TeamRole role,
    String phone = '',
  }) async {
    final json = await _request(
      'POST',
      '/api/team/invites',
      token: token,
      body: {
        'memberName': memberName.trim(),
        'role': role.id,
        'phone': phone.trim(),
      },
    );
    final invMap = json['invite'] is Map
        ? Map<String, dynamic>.from(json['invite'] as Map)
        : <String, dynamic>{};
    return TeamInviteItem.fromJson(invMap);
  }

  Future<({TeamSessionState session, Map<String, dynamic> snapshot})> joinTeam({
    required String codeOrLink,
    String deviceName = '',
  }) async {
    final json = await _request('POST', '/api/team/join', body: {
      'code': codeOrLink.trim(),
      if (deviceName.trim().isNotEmpty) 'deviceName': deviceName.trim(),
    });
    final session = TeamSessionState(
      teamId: json['teamId'] as String? ?? '',
      businessName: json['businessName'] as String? ?? '',
      ownerName: json['ownerName'] as String? ?? '',
      memberId: json['memberId'] as String? ?? '',
      memberName: json['memberName'] as String? ?? '',
      role: TeamRole.fromId(json['role'] as String?),
      token: json['token'] as String? ?? '',
      lastSeq: (json['latestSeq'] as num?)?.toInt() ?? 0,
      isConnected: true,
    );
    await saveSession(session);
    final snapshot = json['snapshot'] is Map
        ? Map<String, dynamic>.from(json['snapshot'] as Map)
        : <String, dynamic>{};
    return (session: session, snapshot: snapshot);
  }

  Future<({List<TeamMemberSummary> members, List<TeamInviteItem> invites, int latestSeq})>
      fetchRoster(String token) async {
    final json = await _request('GET', '/api/team/members', token: token);
    final members = (json['members'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => TeamMemberSummary.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final invites = (json['invites'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => TeamInviteItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final latestSeq = (json['latestSeq'] as num?)?.toInt() ?? 0;
    return (members: members, invites: invites, latestSeq: latestSeq);
  }

  Future<void> revokeMember(String token, String memberId) async {
    await _request('DELETE', '/api/team/members/$memberId', token: token);
  }

  Future<int> pushEvent({
    required String token,
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    final json = await _request(
      'POST',
      '/api/team/events',
      token: token,
      body: {'type': type, 'payload': payload},
    );
    return (json['seq'] as num?)?.toInt() ?? 0;
  }

  Future<({int latestSeq, List<TeamEventRecord> events, Map<String, dynamic> snapshot})>
      fetchEvents({
    required String token,
    required int since,
  }) async {
    final json = await _request(
      'GET',
      '/api/team/events?since=$since',
      token: token,
    );
    final events = (json['events'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => TeamEventRecord.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final snapshot = json['snapshot'] is Map
        ? Map<String, dynamic>.from(json['snapshot'] as Map)
        : <String, dynamic>{};
    return (
      latestSeq: (json['latestSeq'] as num?)?.toInt() ?? since,
      events: events,
      snapshot: snapshot,
    );
  }

  /// Opens a real-time Server-Sent Events (SSE) stream with Bearer auth header.
  Stream<TeamEventRecord> connectStream({
    required String token,
    required int since,
    required void Function(bool connected) onStatus,
  }) {
    late StreamController<TeamEventRecord> controller;
    http.Client? client;
    bool closed = false;

    controller = StreamController<TeamEventRecord>(
      onCancel: () {
        closed = true;
        client?.close();
      },
    );

    unawaited(() async {
      try {
        client = http.Client();
        final req = http.Request('GET', _uri('/api/team/stream?since=$since'));
        req.headers['Authorization'] = 'Bearer $token';
        req.headers['Accept'] = 'text/event-stream';

        final streamed = await client!.send(req).timeout(const Duration(seconds: 20));
        if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
          onStatus(false);
          if (!closed) await controller.close();
          return;
        }
        onStatus(true);

        final lineStream = streamed.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());

        await for (final line in lineStream) {
          if (closed) break;
          if (line.startsWith('data:')) {
            final jsonText = line.substring(5).trim();
            if (jsonText.isEmpty) continue;
            try {
              final raw = jsonDecode(jsonText);
              if (raw is Map<String, dynamic>) {
                controller.add(TeamEventRecord.fromJson(raw));
              }
            } catch (_) {}
          }
        }
      } catch (_) {
        // Stream disconnects are handled by periodic reconnect
      } finally {
        onStatus(false);
        client?.close();
        if (!closed) {
          await controller.close();
        }
      }
    }());

    return controller.stream;
  }
}
