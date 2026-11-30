import 'dart:convert';
import 'dart:math';
import 'dart:io';
import 'dart:typed_data';

import 'listing_models.dart';
import 'chat_models.dart';
import 'offer_models.dart';
import 'order_intent_models.dart';
import 'video_feed_models.dart';
import 'creator_models.dart';
import '../demo/demo_catalog.dart';

import 'package:http_parser/http_parser.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Debug-only sample viewer; production binaries unconditionally disable it.
const bool animaDemoMode =
    bool.fromEnvironment('ANIMA_DEMO_MODE') &&
    !bool.fromEnvironment('dart.vm.product');

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

class ApiFailure implements Exception {
  const ApiFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class AnimalListing {
  const AnimalListing({
    required this.id,
    required this.title,
    required this.description,
    required this.speciesName,
    required this.animalName,
    required this.sellerName,
    this.sellerId = '',
    required this.region,
    required this.currency,
    required this.priceMinor,
    required this.photoUrls,
    this.isDemo = false,
  });

  final String id;
  final String title;
  final String description;
  final String speciesName;
  final String animalName;
  final String sellerName;
  final String sellerId;
  final String region;
  final String currency;
  final int priceMinor;
  final List<String> photoUrls;
  final bool isDemo;

  factory AnimalListing.fromJson(Map<String, dynamic> json) {
    final species = json['species'] as Map<String, dynamic>? ?? {};
    return AnimalListing(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      speciesName: species['name'] as String? ?? 'Animal',
      animalName: json['animal_name'] as String? ?? '',
      sellerName: json['seller_name'] as String? ?? '',
      sellerId: json['seller_id']?.toString() ?? '',
      region: json['region'] as String? ?? '',
      currency: json['currency'] as String? ?? 'NGN',
      priceMinor: (json['price_minor'] as num?)?.toInt() ?? 0,
      photoUrls: (json['photo_urls'] as List<dynamic>? ?? []).whereType<String>().toList(),
      isDemo: json['is_demo'] == true,
    );
  }

  String get displayPrice {
    final major = (priceMinor / 100).toStringAsFixed(2);
    return '${currency == 'NGN' ? '₦' : '$currency '}$major';
  }
}

class ApiClient {
  ApiClient({
    http.Client? client,
    FlutterSecureStorage? storage,
    String? baseUrl,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage(),
       _baseUrl = (baseUrl ?? apiBaseUrl).replaceFirst(RegExp(r'/$'), '');

  final http.Client _client;
  final FlutterSecureStorage _storage;
  final String _baseUrl;

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiFailure('Unexpected server response (${response.statusCode})');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = body['detail'];
      if (detail is String) { throw ApiFailure(detail); }
      final first = body.values.isEmpty ? 'Request failed' : body.values.first;
      throw ApiFailure(first is List ? first.join(', ') : first.toString());
    }
    return body;
  }

  Future<http.Response> _post(
    String path,
    Map<String, dynamic> data, {
    String? token,
  }) {
    return _client.post(
      _uri(path),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    ).timeout(const Duration(seconds: 15));
  }

  Future<void> register({
    required String email,
    required String displayName,
    required String password,
  }) async {
    _decode(await _post('/api/v1/auth/register', {
      'email': email,
      'display_name': displayName,
      'password': password,
    }));
  }

  Future<void> verifyEmail(String email, String token) async {
    _decode(await _post('/api/v1/auth/verify-email', {
      'email': email,
      'token': token,
    }));
  }

  /// Generic response whether an active account exists or not.
  Future<void> requestPasswordReset(String email) async {
    _decode(await _post('/api/v1/auth/password-reset/request', {
      'email': email.trim().toLowerCase(),
    }));
  }

  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _decode(await _post('/api/v1/auth/password-reset/confirm', {
      'email': email.trim().toLowerCase(),
      'token': code.trim(),
      'new_password': newPassword,
    }));
  }

  Future<void> resendVerification(String email) async {
    _decode(await _post('/api/v1/auth/resend-verification', {
      'email': email.trim().toLowerCase(),
    }));
  }

  Future<void> login(String email, String password) async {
    final result = _decode(await _post('/api/v1/auth/login', {
      'email': email,
      'password': password,
    }));
    await _storage.write(key: 'anima_access', value: result['access'] as String);
    await _storage.write(key: 'anima_refresh', value: result['refresh'] as String);
  }

  Future<String?> _refresh() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    if (refresh == null) { return null; }
    try {
      final body = _decode(await _post('/api/v1/auth/refresh', {
        'refresh': refresh,
      }));
      final access = body['access'] as String;
      await _storage.write(key: 'anima_access', value: access);
      if (body['refresh'] is String) {
        await _storage.write(key: 'anima_refresh', value: body['refresh'] as String);
      }
      return access;
    } catch (_) {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
      return null;
    }
  }

  Future<http.Response> _authorizedGet(String path) async {
    var access = await _storage.read(key: 'anima_access');
    if (access == null) { throw const ApiFailure('Sign in to continue'); }
    var response = await _client.get(
      _uri(path),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) { throw const ApiFailure('Session expired. Sign in again.'); }
      response = await _client.get(
        _uri(path),
        headers: {'Authorization': 'Bearer $access'},
      ).timeout(const Duration(seconds: 15));
    }
    return response;
  }

  Future<Map<String, dynamic>?> me() async {
    if (await _storage.read(key: 'anima_access') == null) { return null; }
    return _decode(await _authorizedGet('/api/v1/auth/me'));
  }

  Future<void> applyAsSeller(String businessName, {required bool adultAttested}) async {
    var access = await _storage.read(key: 'anima_access');
    if (access == null) { throw const ApiFailure('Sign in first'); }
    var response = await _post('/api/v1/auth/seller', {
      'business_name': businessName,
      'adult_attested': adultAttested,
    }, token: access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) { throw const ApiFailure('Session expired. Sign in again.'); }
      response = await _post('/api/v1/auth/seller', {
        'business_name': businessName,
        'adult_attested': adultAttested,
      }, token: access);
    }
    _decode(response);
  }


  /// Fetch every page, rather than silently showing only the first 20 drafts.
  Future<List<Map<String, dynamic>>> getMyListings() async {
    final all = <Map<String, dynamic>>[];
    for (var page = 1; page <= 100; page++) {
      final data = _decode(await _authorizedGet('/api/v1/listings/mine/?page=$page'));
      final rows = data['results'];
      if (rows is! List) {
        throw const ApiFailure('Unexpected listing response');
      }
      all.addAll(rows.cast<Map<String, dynamic>>());
      if (data['next'] == null) {
        return all;
      }
    }
    throw const ApiFailure('Too many listing pages. Narrow your search.');
  }

  Future<List<SpeciesOption>> getSpecies() async {
    final response = await _client.get(
      _uri('/api/v1/catalog/species'),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const ApiFailure('Could not load the animal catalogue');
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw const ApiFailure('Unexpected catalogue response');
    }
    if (decoded is! List) {
      throw const ApiFailure('Unexpected catalogue response');
    }
    return decoded.map((item) => SpeciesOption.fromJson(
      item as Map<String, dynamic>,
    )).toList();
  }

  Future<Map<String, dynamic>> saveListingDraft(
    Map<String, dynamic> values, {
    String? listingId,
  }) async {
    final patch = listingId != null;
    final path = patch ? '/api/v1/listings/$listingId/' : '/api/v1/listings/';

    Future<http.Response> send(String token) {
      return patch
          ? _client.patch(
              _uri(path),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode(values),
            ).timeout(const Duration(seconds: 15))
          : _post(path, values, token: token);
    }

    var token = await _storage.read(key: 'anima_access');
    if (token == null) {
      throw const ApiFailure('Please sign in to manage listings');
    }
    var response = await send(token);
    if (response.statusCode == 401) {
      token = await _refresh();
      if (token == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(token);
    }
    return _decode(response);
  }

  Future<Map<String, dynamic>> submitListing(String listingId) async {
    var token = await _storage.read(key: 'anima_access');
    if (token == null) {
      throw const ApiFailure('Please sign in');
    }
    final path = '/api/v1/listings/$listingId/submit/';
    var response = await _post(path, {}, token: token);
    if (response.statusCode == 401) {
      token = await _refresh();
      if (token == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await _post(path, {}, token: token);
    }
    return _decode(response);
  }

  Future<void> removeDraftPhoto(String assetId) async {
    Future<http.Response> send(String token) => _client.delete(
      _uri('/api/v1/media/$assetId/'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));

    var token = await _storage.read(key: 'anima_access');
    if (token == null) {
      throw const ApiFailure('Sign in to manage animal photos');
    }
    var response = await send(token);
    if (response.statusCode == 401) {
      token = await _refresh();
      if (token == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(token);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not remove this photograph');
    }
  }

  Future<Uint8List> readMyPhoto(String urlPath) async {
    if (!RegExp(r'^/api/v1/media/[0-9a-fA-F-]{36}/file/$').hasMatch(urlPath)) {
      throw const ApiFailure('Invalid photo reference');
    }
    final response = await _authorizedGet(urlPath);
    if (response.statusCode != 200) {
      _decode(response);
      throw const ApiFailure('Photo cannot be viewed');
    }
    return response.bodyBytes;
  }

  /// The owner can see upload status but never private storage keys or bucket details.
  Future<List<Map<String, dynamic>>> getMyMedia() async {
    final response = await _authorizedGet('/api/v1/media/mine/');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decode(response);
      throw const ApiFailure('Unable to load uploaded media');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const ApiFailure('Unexpected media response');
    }
    return decoded.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> uploadPrivateImage({
    required String path,
    required String mimeType,
    String? listingId,
    String? evidenceType,
    bool consent = false,
  }) async {
    if (mimeType != 'image/jpeg' && mimeType != 'image/png') {
      throw const ApiFailure('Only JPEG and PNG images can be uploaded');
    }
    final evidence = listingId == null;
    if (evidence && (evidenceType == null || !consent)) {
      throw const ApiFailure('Evidence category and consent are required');
    }
    if (!evidence && (listingId.isEmpty)) {
      throw const ApiFailure('Select an animal listing');
    }
    final endpoint = evidence
        ? '/api/v1/media/seller-evidence/'
        : '/api/v1/media/listing-photos/';

    Future<http.Response> send(String token) async {
      final request = http.MultipartRequest('POST', _uri(endpoint));
      request.headers['Authorization'] = 'Bearer $token';
      if (evidence) {
        request.fields['evidence_type'] = evidenceType!;
        request.fields['consent'] = 'true';
      } else {
        request.fields['listing_id'] = listingId;
      }
      request.files.add(await http.MultipartFile.fromPath(
        'file',
        path,
        contentType: MediaType.parse(mimeType),
      ));
      final streamed = await _client.send(request).timeout(
        const Duration(seconds: 45),
      );
      return http.Response.fromStream(streamed);
    }

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to upload images');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    return _decode(response);
  }

  /// Read-only operator switch; avoids opening a video picker when uploads are off.
  Future<Map<String, dynamic>> getVideoUploadCapabilities() async {
    final response = await _client.get(
      _uri('/api/v1/feed/videos/upload-capabilities/'),
    ).timeout(const Duration(seconds: 15));
    final data = _decode(response);
    if (data['enabled'] is! bool ||
        data['max_file_bytes'] is! int ||
        data['max_duration_seconds'] is! int) {
      throw const ApiFailure('Unexpected video upload configuration');
    }
    return data;
  }

  /// Creates a private Stream ticket. Never puts backend credentials in the app.
  Future<Map<String, dynamic>> requestVideoUploadTicket({
    required String caption,
    required bool rightsAttested,
    required bool animalTopicAttested,
  }) async {
    if (caption.trim().length < 4 || caption.trim().length > 400 ||
        !rightsAttested || !animalTopicAttested) {
      throw const ApiFailure('Please enter a caption and confirm video rights');
    }
    final data = <String, dynamic>{
      'caption': caption.trim(),
      'rights_attested': rightsAttested,
      'animal_topic_attested': animalTopicAttested,
    };
    var access = await _storage.read(key: 'anima_access');
    if (access == null) { throw const ApiFailure('Sign in to post animal videos'); }
    var response = await _post(
      '/api/v1/feed/videos/upload-ticket/', data, token: access,
    );
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) { throw const ApiFailure('Session expired. Sign in again.'); }
      response = await _post(
        '/api/v1/feed/videos/upload-ticket/', data, token: access,
      );
    }
    final ticket = _decode(response);
    final uploadUri = Uri.tryParse(ticket['upload_url']?.toString() ?? '');
    if (ticket['id'] is! String || uploadUri == null ||
        !_trustedStreamUploadUri(uploadUri)) {
      throw const ApiFailure('Untrusted provider upload destination');
    }
    return ticket;
  }

  /// Direct-to-provider upload; never forwards the user's bearer token.
  Future<void> uploadVideoToStream({
    required String uploadUrl,
    required String filePath,
    required String mimeType,
  }) async {
    final uri = Uri.tryParse(uploadUrl);
    if (uri == null || !_trustedStreamUploadUri(uri)) {
      throw const ApiFailure('Untrusted provider upload destination');
    }
    if (mimeType != 'video/mp4' && mimeType != 'video/quicktime') {
      throw const ApiFailure('Only MP4 or MOV videos are supported');
    }
    final request = http.MultipartRequest('POST', uri);
    request.files.add(await http.MultipartFile.fromPath(
      'file', filePath, contentType: MediaType.parse(mimeType),
    ));
    try {
      final streamed = await _client.send(request).timeout(
        const Duration(minutes: 5),
      );
      // Drain the response so the HTTP connection can be reused; do not log
      // provider content or embed upload URLs in errors.
      await streamed.stream.drain<void>();
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw const ApiFailure('Video transfer was not accepted. Select retry.');
      }
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const ApiFailure('Video upload failed. Check your connection.');
    }
  }

  bool _trustedStreamUploadUri(Uri uri) =>
      uri.scheme == 'https' &&
      uri.host == 'upload.videodelivery.net' &&
      !uri.hasPort &&
      uri.userInfo.isEmpty &&
      uri.fragment.isEmpty &&
      uri.pathSegments.isNotEmpty;

  Future<List<Map<String, dynamic>>> getMyVideos() async {
    final response = await _authorizedGet('/api/v1/feed/videos/mine/');
    final payload = _decode(response);
    final results = payload['results'];
    if (results is! List) {
      throw const ApiFailure('Unexpected creator video status response');
    }
    try {
      return results.cast<Map<String, dynamic>>();
    } on TypeError {
      throw const ApiFailure('Unexpected creator video status response');
    }
  }

  /// Generate an RFC 4122 version-4 nonce from the OS cryptographic RNG.
  /// Reuse this value when retrying one uncertain message delivery.
  static String newChatNonce() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) =>
        byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  Future<Map<String, dynamic>> _authorizedChatPost(
      String path, Map<String, dynamic> payload) async {
    var token = await _storage.read(key: 'anima_access');
    if (token == null) {
      throw const ApiFailure('Sign in to message animal sellers');
    }
    var response = await _post(path, payload, token: token);
    if (response.statusCode == 401) {
      token = await _refresh();
      if (token == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await _post(path, payload, token: token);
    }
    return _decode(response);
  }

  /// Returns only conversations that the currently signed-in user belongs to.
  Future<List<ChatConversation>> getMyConversations() async {
    final conversations = <ChatConversation>[];
    for (var page = 1; page <= 100; page++) {
      final response = await _authorizedGet(
        '/api/v1/chats/conversations/?page=$page',
      );
      final data = _decode(response);
      final rows = data['results'];
      if (rows is! List) {
        throw const ApiFailure('Unexpected chat inbox response');
      }
      try {
        conversations.addAll(rows.map((row) =>
            ChatConversation.fromJson(row as Map<String, dynamic>)));
      } on TypeError {
        throw const ApiFailure('Unexpected chat inbox response');
      }
      if (data['next'] == null) { return conversations; }
    }
    throw const ApiFailure('Too many conversations to load');
  }

  Future<ChatConversation> startChatForListing(String listingId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(listingId)) {
      throw const ApiFailure('Invalid animal listing');
    }
    final data = await _authorizedChatPost(
      '/api/v1/chats/conversations/', {'listing_id': listingId},
    );
    return ChatConversation.fromJson(data);
  }

  Future<ChatMessagePage> getConversationMessages(
      String conversationId, {int page = 1}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(conversationId) || page < 1) {
      throw const ApiFailure('Invalid conversation');
    }
    final response = await _authorizedGet(
      '/api/v1/chats/conversations/$conversationId/messages/?page=$page',
    );
    final data = _decode(response);
    final rows = data['results'];
    if (rows is! List) {
      throw const ApiFailure('Unexpected chat response');
    }
    try {
      return ChatMessagePage(
        messages: rows.map((row) =>
            ChatMessage.fromJson(row as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on TypeError {
      throw const ApiFailure('Unexpected chat response');
    }
  }

  Future<ChatMessage> sendChatMessage(
      String conversationId, String body, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(conversationId)) {
      throw const ApiFailure('Invalid conversation');
    }
    if (body.trim().isEmpty || body.trim().length > 2000) {
      throw const ApiFailure('Message must be 1–2000 characters');
    }
    final data = await _authorizedChatPost(
      '/api/v1/chats/conversations/$conversationId/messages/',
      {'body': body.trim(), 'client_nonce': clientNonce},
    );
    return ChatMessage.fromJson(data);
  }

  /// Server-side user blocking is idempotent and affects chat/feed access.
  Future<void> blockUser(String userId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(userId)) {
      throw const ApiFailure('Invalid account reference');
    }
    await _authorizedChatPost(
      '/api/v1/safety/blocks/', {'blocked_user_id': userId},
    );
  }

  Future<void> unblockUser(String userId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(userId)) {
      throw const ApiFailure('Invalid account reference');
    }
    Future<http.Response> send(String access) => _client.delete(
      _uri('/api/v1/safety/blocks/$userId/'),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Sign in to manage blocked accounts');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not unblock this account');
    }
  }

  Future<List<Map<String, dynamic>>> getBlockedUsers() async {
    final response = await _authorizedGet('/api/v1/safety/blocks/');
    final payload = _decode(response);
    final raw = payload['results'];
    if (raw is! List) { throw const ApiFailure('Unexpected blocked accounts response'); }
    try {
      return raw.cast<Map<String, dynamic>>();
    } on TypeError {
      throw const ApiFailure('Unexpected blocked accounts response');
    }
  }

  /// Reports stay in the staff moderation queue; a receipt never promises action.
  Future<String> reportContent({
    required String targetType,
    required String targetId,
    required String category,
    required String detail,
  }) async {
    if (!const {'video', 'listing', 'message', 'comment', 'user'}.contains(targetType) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(targetId) ||
        !const {'scam', 'harassment', 'welfare', 'illegal_trade',
                'copyright', 'other'}.contains(category) ||
        detail.trim().length < 20 || detail.trim().length > 1500) {
      throw const ApiFailure('Complete the report category and explanation');
    }
    final response = await _authorizedChatPost(
      '/api/v1/safety/reports/',
      {
        'target_type': targetType,
        'target_id': targetId,
        'category': category,
        'detail': detail.trim(),
      },
    );
    final id = response['id'];
    if (id is! String || id.isEmpty) {
      throw const ApiFailure('Report could not be confirmed');
    }
    return id;
  }

  /// Only conversation participants can see each quote and negotiation history.
  Future<List<AnimalOfferQuote>> getConversationOffers(
      String conversationId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(conversationId)) {
      throw const ApiFailure('Invalid animal conversation');
    }
    final all = <AnimalOfferQuote>[];
    for (var page = 1; page <= 100; page++) {
      final response = await _authorizedGet(
        '/api/v1/offers/conversations/$conversationId/?page=$page',
      );
      final data = _decode(response);
      final raw = data['results'];
      if (raw is! List) {
        throw const ApiFailure('Unexpected offer response');
      }
      try {
        all.addAll(raw.map((row) =>
            AnimalOfferQuote.fromJson(row as Map<String, dynamic>)));
      } on TypeError {
        throw const ApiFailure('Unexpected offer response');
      }
      if (data['next'] == null) { return all; }
    }
    throw const ApiFailure('Too many offers to load');
  }

  /// This records a price quote only; it NEVER authorizes or submits payment.
  Future<AnimalOfferQuote> proposeAnimalOffer(
      String conversationId, int amountMinor, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(conversationId) ||
        amountMinor < 1 || amountMinor > NairaMoney.maxMinor) {
      throw const ApiFailure('Enter a valid positive price');
    }
    final data = await _authorizedChatPost(
      '/api/v1/offers/conversations/$conversationId/',
      {'amount_minor': amountMinor, 'client_nonce': clientNonce},
    );
    return AnimalOfferQuote.fromJson(data);
  }

  Future<AnimalOfferQuote> decideAnimalOffer(
      String offerId, String decision) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(offerId) ||
        (decision != 'accept' && decision != 'decline')) {
      throw const ApiFailure('Invalid offer decision');
    }
    final data = await _authorizedChatPost(
      '/api/v1/offers/$offerId/decision/',
      {'decision': decision},
    );
    return AnimalOfferQuote.fromJson(data);
  }

  /// A private receipt, not a payment attempt or inventory reservation.
  Future<OrderIntentReceipt> createUnfundedOrderIntent(
    String acceptedOfferId, {required String requestNonce}
  ) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(acceptedOfferId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(requestNonce)) {
      throw const ApiFailure('Invalid accepted price agreement');
    }
    final data = await _authorizedChatPost(
      '/api/v1/orders/intents/',
      {
        'accepted_offer_id': acceptedOfferId,
        'request_nonce': requestNonce,
        'no_payment_acknowledged': true,
      },
    );
    return OrderIntentReceipt.fromJson(data);
  }

  Future<List<OrderIntentReceipt>> getMyOrderIntents() async {
    final all = <OrderIntentReceipt>[];
    for (var page = 1; page <= 100; page++) {
      final response = await _authorizedGet(
        '/api/v1/orders/intents/?page=$page',
      );
      final data = _decode(response);
      final raw = data['results'];
      if (raw is! List) {
        throw const ApiFailure('Unexpected checkout-request response');
      }
      try {
        all.addAll(raw.map((row) =>
            OrderIntentReceipt.fromJson(row as Map<String, dynamic>)));
      } on TypeError {
        throw const ApiFailure('Unexpected checkout-request response');
      }
      if (data['next'] == null) { return all; }
    }
    throw const ApiFailure('Too many checkout requests to load');
  }

  /// Cancellation never attempts a refund because no funds were collected.
  Future<OrderIntentReceipt> cancelUnfundedOrderIntent(
    String intentId, String reason,
  ) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(intentId) ||
        reason.trim().length < 20 || reason.trim().length > 240) {
      throw const ApiFailure('Explain the cancellation in 20–240 characters');
    }
    final data = await _authorizedChatPost(
      '/api/v1/orders/intents/$intentId/cancel/',
      {'reason': reason.trim()},
    );
    return OrderIntentReceipt.fromJson(data);
  }

  /// Mark only an actually loaded message, never an arbitrary timestamp.
  Future<void> markConversationRead(
      String conversationId, String messageId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(conversationId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(messageId)) {
      throw const ApiFailure('Invalid message to mark as read');
    }
    await _authorizedChatPost(
      '/api/v1/chats/conversations/$conversationId/read/',
      {'message_id': messageId},
    );
  }

  /// Obtain a 45-second participant-scoped ticket over authenticated HTTPS.
  /// Never put login JWTs or signed tickets into a URL or application logs.
  Future<WebSocket?> connectConversationUpdates(String conversationId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(conversationId)) {
      throw const ApiFailure('Invalid private conversation');
    }
    final issued = await _authorizedChatPost(
      '/api/v1/chats/conversations/$conversationId/socket-ticket/', {},
    );
    final ticket = issued['ticket'];
    if (ticket is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{30,1024}$').hasMatch(ticket)) {
      throw const ApiFailure('Could not establish a secure chat session');
    }
    final url = _uri('/ws/v1/chats/conversations/$conversationId/');
    final socketUri = url.replace(
      scheme: url.scheme == 'https' ? 'wss' : 'ws',
    );
    final socket = await WebSocket.connect(
      socketUri.toString(),
      protocols: ['anima.chat.v1', 'anima.ticket.$ticket'],
      compression: CompressionOptions.compressionOff,
    ).timeout(const Duration(seconds: 15));
    if (socket.protocol != 'anima.chat.v1') {
      await socket.close();
      throw const ApiFailure('Chat stream failed secure protocol negotiation');
    }
    socket.pingInterval = const Duration(seconds: 30);
    return socket;
  }

  /// Idempotent approved-video reaction; only update UI after server receipt.
  Future<VideoLikeResult> setVideoLiked(String videoId, bool liked) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId)) {
      throw const ApiFailure('Invalid video reference');
    }
    final uri = _uri('/api/v1/feed/videos/$videoId/like/');
    Future<http.Response> send(String token) {
      final headers = {'Authorization': 'Bearer $token'};
      if (liked) {
        return _client.put(uri, headers: headers)
            .timeout(const Duration(seconds: 15));
      }
      return _client.delete(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    }

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Sign in to like animal videos');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    try {
      return VideoLikeResult.fromJson(_decode(response));
    } on FormatException {
      throw const ApiFailure('Unexpected video reaction response');
    }
  }

  /// Guest-readable, reviewed-only public creator profile.
  Future<CreatorPublicProfile> getCreatorProfile(String creatorId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}
  /// Never silently fall back to anonymous visibility after an expired login.
  Future<http.Response> _optionalAuthGet(String path) async {
    var access = await _storage.read(key: 'anima_access');
    Future<http.Response> send(String? token) => _client.get(
      _uri(path),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    var response = await send(access);
    if (response.statusCode == 401 && access != null) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    return response;
  }

  Future<VideoCommentPage> getVideoComments(
      String videoId, {int page = 1}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) || page < 1) {
      throw const ApiFailure('Invalid comment page');
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/$videoId/comments/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected comment response');
    try {
      return VideoCommentPage(
        comments: raw.map((item) =>
          VideoComment.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unexpected comment response');
    } on TypeError {
      throw const ApiFailure('Unexpected comment response');
    }
  }

  Future<VideoCommentReceipt> postVideoComment(
      String videoId, String body, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(clientNonce) ||
        body.trim().length < 3 || body.trim().length > 500) {
      throw const ApiFailure('Write a comment of 3–500 characters');
    }
    final result = await _authorizedChatPost(
      '/api/v1/feed/videos/$videoId/comments/',
      {'body': body.trim(), 'client_nonce': clientNonce},
    );
    try {
      return VideoCommentReceipt.fromJson(result);
    } on FormatException {
      throw const ApiFailure('Unexpected comment submission response');
    }
  }

  Future<void> deleteVideoComment(String videoId, String commentId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(commentId)) {
      throw const ApiFailure('Invalid comment');
    }
    Future<http.Response> send(String access) => _client.delete(
      _uri('/api/v1/feed/videos/$videoId/comments/$commentId/'),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    var access = await _storage.read(key: 'anima_access');
    if (access == null) throw const ApiFailure('Sign in to manage comments');
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not withdraw comment');
    }
  }

  /// Public, paginated list of safety-reviewed videos.
  Future<AnimalVideoPage> getVideoFeed({
    int page = 1,
    String? creatorId,
    bool followingOnly = false,
  }) async {
    if (page < 1 || (creatorId != null &&
        !RegExp(r'^[0-9a-fA-F-]{36}
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected video response');
    try {
      return AnimalVideoPage(
        posts: raw.map((item) =>
            AnimalVideoPost.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unsupported video source');
    } on TypeError {
      throw const ApiFailure('Unexpected video response');
    }
  }

  Future<AnimalListing> getListing(String id) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ApiFailure('Invalid animal listing');
    }
    if (animaDemoMode) {
      for (final item in demoListingData) {
        if (item['id'] == id) {
          return AnimalListing.fromJson(item);
        }
      }
      throw const ApiFailure('Sample animal not found');
    }
    final response = await _client.get(
      _uri('/api/v1/listings/$id/'),
    ).timeout(const Duration(seconds: 15));
    return AnimalListing.fromJson(_decode(response));
  }

  Future<List<AnimalListing>> getListings() async {
    if (animaDemoMode) {
      return demoListingData.map(AnimalListing.fromJson).toList();
    }
    final response = await _client.get(
      _uri('/api/v1/listings/'),
    ).timeout(const Duration(seconds: 15));
    final payload = _decode(response);
    final raw = payload['results'] as List<dynamic>? ?? [];
    return raw.map((item) => AnimalListing.fromJson(item as Map<String, dynamic>)).toList();
  }

  /// Revoke every existing access and refresh session after password confirmation.
  /// Clear this phone only after the server confirms revocation; never report
  /// success on an HTTP error or network failure.
  Future<void> logoutAll(String currentPassword) async {
    Future<http.Response> send(String access) => _post(
      '/api/v1/auth/logout-all',
      {'current_password': currentPassword},
      token: access,
    );

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to manage account sessions');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not sign out other devices');
    }
    await _storage.delete(key: 'anima_access');
    await _storage.delete(key: 'anima_refresh');
  }

  Future<void> logout() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    final access = await _storage.read(key: 'anima_access');
    try {
      if (refresh != null && access != null) {
        await _post('/api/v1/auth/logout', {'refresh': refresh}, token: access);
      }
    } finally {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
    }
  }

  void dispose() => _client.close();
}
).hasMatch(creatorId)) {
      throw const ApiFailure('Invalid creator reference');
    }
    if (animaDemoMode) {
      if (creatorId != demoSellerId) {
        throw const ApiFailure('Sample creator not found');
      }
      return const CreatorPublicProfile(
        id: demoSellerId,
        displayName: 'Anima Demo Breeder',
        videosCount: 4,
        followersCount: 0,
        isFollowing: false,
        isSelf: false,
        isDemo: true,
      );
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/creators/$creatorId/',
    );
    try {
      return CreatorPublicProfile.fromJson(_decode(response));
    } on FormatException {
      throw const ApiFailure('Unexpected creator profile response');
    }
  }

  /// Idempotent follow/unfollow. Demo never simulates authenticated follows.
  Future<CreatorPublicProfile> setCreatorFollowing(
      String creatorId, bool follow) async {
    if (animaDemoMode) {
      throw const ApiFailure('Following is disabled in the sample preview');
    }
    if (!RegExp(r'^[0-9a-fA-F-]{36}
  /// Never silently fall back to anonymous visibility after an expired login.
  Future<http.Response> _optionalAuthGet(String path) async {
    var access = await _storage.read(key: 'anima_access');
    Future<http.Response> send(String? token) => _client.get(
      _uri(path),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    var response = await send(access);
    if (response.statusCode == 401 && access != null) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    return response;
  }

  Future<VideoCommentPage> getVideoComments(
      String videoId, {int page = 1}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) || page < 1) {
      throw const ApiFailure('Invalid comment page');
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/$videoId/comments/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected comment response');
    try {
      return VideoCommentPage(
        comments: raw.map((item) =>
          VideoComment.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unexpected comment response');
    } on TypeError {
      throw const ApiFailure('Unexpected comment response');
    }
  }

  Future<VideoCommentReceipt> postVideoComment(
      String videoId, String body, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(clientNonce) ||
        body.trim().length < 3 || body.trim().length > 500) {
      throw const ApiFailure('Write a comment of 3–500 characters');
    }
    final result = await _authorizedChatPost(
      '/api/v1/feed/videos/$videoId/comments/',
      {'body': body.trim(), 'client_nonce': clientNonce},
    );
    try {
      return VideoCommentReceipt.fromJson(result);
    } on FormatException {
      throw const ApiFailure('Unexpected comment submission response');
    }
  }

  Future<void> deleteVideoComment(String videoId, String commentId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(commentId)) {
      throw const ApiFailure('Invalid comment');
    }
    Future<http.Response> send(String access) => _client.delete(
      _uri('/api/v1/feed/videos/$videoId/comments/$commentId/'),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    var access = await _storage.read(key: 'anima_access');
    if (access == null) throw const ApiFailure('Sign in to manage comments');
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not withdraw comment');
    }
  }

  /// Public, paginated list of safety-reviewed videos.
  Future<AnimalVideoPage> getVideoFeed({int page = 1}) async {
    if (page < 1) throw const ApiFailure('Invalid video page');
    if (animaDemoMode) {
      return AnimalVideoPage(
        posts: page == 1
            ? demoVideoData.map(AnimalVideoPost.fromJson).toList()
            : const <AnimalVideoPost>[],
        hasMore: false,
      );
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected video response');
    try {
      return AnimalVideoPage(
        posts: raw.map((item) =>
            AnimalVideoPost.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unsupported video source');
    } on TypeError {
      throw const ApiFailure('Unexpected video response');
    }
  }

  Future<AnimalListing> getListing(String id) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ApiFailure('Invalid animal listing');
    }
    if (animaDemoMode) {
      for (final item in demoListingData) {
        if (item['id'] == id) {
          return AnimalListing.fromJson(item);
        }
      }
      throw const ApiFailure('Sample animal not found');
    }
    final response = await _client.get(
      _uri('/api/v1/listings/$id/'),
    ).timeout(const Duration(seconds: 15));
    return AnimalListing.fromJson(_decode(response));
  }

  Future<List<AnimalListing>> getListings() async {
    if (animaDemoMode) {
      return demoListingData.map(AnimalListing.fromJson).toList();
    }
    final response = await _client.get(
      _uri('/api/v1/listings/'),
    ).timeout(const Duration(seconds: 15));
    final payload = _decode(response);
    final raw = payload['results'] as List<dynamic>? ?? [];
    return raw.map((item) => AnimalListing.fromJson(item as Map<String, dynamic>)).toList();
  }

  /// Revoke every existing access and refresh session after password confirmation.
  /// Clear this phone only after the server confirms revocation; never report
  /// success on an HTTP error or network failure.
  Future<void> logoutAll(String currentPassword) async {
    Future<http.Response> send(String access) => _post(
      '/api/v1/auth/logout-all',
      {'current_password': currentPassword},
      token: access,
    );

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to manage account sessions');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not sign out other devices');
    }
    await _storage.delete(key: 'anima_access');
    await _storage.delete(key: 'anima_refresh');
  }

  Future<void> logout() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    final access = await _storage.read(key: 'anima_access');
    try {
      if (refresh != null && access != null) {
        await _post('/api/v1/auth/logout', {'refresh': refresh}, token: access);
      }
    } finally {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
    }
  }

  void dispose() => _client.close();
}
).hasMatch(creatorId)) {
      throw const ApiFailure('Invalid creator reference');
    }
    final uri = _uri('/api/v1/feed/creators/$creatorId/follow/');
    Future<http.Response> send(String token) {
      final headers = {'Authorization': 'Bearer $token'};
      return follow
          ? _client.put(uri, headers: headers).timeout(const Duration(seconds: 15))
          : _client.delete(uri, headers: headers).timeout(const Duration(seconds: 15));
    }

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Sign in and verify your email to follow creators');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    try {
      return CreatorPublicProfile.fromJson(_decode(response));
    } on FormatException {
      throw const ApiFailure('Unexpected follow response');
    }
  }

  /// Preserve blocked-user and own-reaction filtering for signed-in viewers.
  /// Never silently fall back to anonymous visibility after an expired login.
  Future<http.Response> _optionalAuthGet(String path) async {
    var access = await _storage.read(key: 'anima_access');
    Future<http.Response> send(String? token) => _client.get(
      _uri(path),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    var response = await send(access);
    if (response.statusCode == 401 && access != null) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    return response;
  }

  Future<VideoCommentPage> getVideoComments(
      String videoId, {int page = 1}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) || page < 1) {
      throw const ApiFailure('Invalid comment page');
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/$videoId/comments/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected comment response');
    try {
      return VideoCommentPage(
        comments: raw.map((item) =>
          VideoComment.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unexpected comment response');
    } on TypeError {
      throw const ApiFailure('Unexpected comment response');
    }
  }

  Future<VideoCommentReceipt> postVideoComment(
      String videoId, String body, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(clientNonce) ||
        body.trim().length < 3 || body.trim().length > 500) {
      throw const ApiFailure('Write a comment of 3–500 characters');
    }
    final result = await _authorizedChatPost(
      '/api/v1/feed/videos/$videoId/comments/',
      {'body': body.trim(), 'client_nonce': clientNonce},
    );
    try {
      return VideoCommentReceipt.fromJson(result);
    } on FormatException {
      throw const ApiFailure('Unexpected comment submission response');
    }
  }

  Future<void> deleteVideoComment(String videoId, String commentId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(commentId)) {
      throw const ApiFailure('Invalid comment');
    }
    Future<http.Response> send(String access) => _client.delete(
      _uri('/api/v1/feed/videos/$videoId/comments/$commentId/'),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    var access = await _storage.read(key: 'anima_access');
    if (access == null) throw const ApiFailure('Sign in to manage comments');
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not withdraw comment');
    }
  }

  /// Public, paginated list of safety-reviewed videos.
  Future<AnimalVideoPage> getVideoFeed({int page = 1}) async {
    if (page < 1) throw const ApiFailure('Invalid video page');
    if (animaDemoMode) {
      return AnimalVideoPage(
        posts: page == 1
            ? demoVideoData.map(AnimalVideoPost.fromJson).toList()
            : const <AnimalVideoPost>[],
        hasMore: false,
      );
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected video response');
    try {
      return AnimalVideoPage(
        posts: raw.map((item) =>
            AnimalVideoPost.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unsupported video source');
    } on TypeError {
      throw const ApiFailure('Unexpected video response');
    }
  }

  Future<AnimalListing> getListing(String id) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ApiFailure('Invalid animal listing');
    }
    if (animaDemoMode) {
      for (final item in demoListingData) {
        if (item['id'] == id) {
          return AnimalListing.fromJson(item);
        }
      }
      throw const ApiFailure('Sample animal not found');
    }
    final response = await _client.get(
      _uri('/api/v1/listings/$id/'),
    ).timeout(const Duration(seconds: 15));
    return AnimalListing.fromJson(_decode(response));
  }

  Future<List<AnimalListing>> getListings() async {
    if (animaDemoMode) {
      return demoListingData.map(AnimalListing.fromJson).toList();
    }
    final response = await _client.get(
      _uri('/api/v1/listings/'),
    ).timeout(const Duration(seconds: 15));
    final payload = _decode(response);
    final raw = payload['results'] as List<dynamic>? ?? [];
    return raw.map((item) => AnimalListing.fromJson(item as Map<String, dynamic>)).toList();
  }

  /// Revoke every existing access and refresh session after password confirmation.
  /// Clear this phone only after the server confirms revocation; never report
  /// success on an HTTP error or network failure.
  Future<void> logoutAll(String currentPassword) async {
    Future<http.Response> send(String access) => _post(
      '/api/v1/auth/logout-all',
      {'current_password': currentPassword},
      token: access,
    );

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to manage account sessions');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not sign out other devices');
    }
    await _storage.delete(key: 'anima_access');
    await _storage.delete(key: 'anima_refresh');
  }

  Future<void> logout() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    final access = await _storage.read(key: 'anima_access');
    try {
      if (refresh != null && access != null) {
        await _post('/api/v1/auth/logout', {'refresh': refresh}, token: access);
      }
    } finally {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
    }
  }

  void dispose() => _client.close();
}
).hasMatch(creatorId))) {
      throw const ApiFailure('Invalid video page or creator reference');
    }
    if (animaDemoMode) {
      final samples = demoVideoData.where((video) =>
          !followingOnly &&
          (creatorId == null || video['creator_id'] == creatorId));
      return AnimalVideoPage(
        posts: page == 1
            ? samples.map(AnimalVideoPost.fromJson).toList()
            : const <AnimalVideoPost>[],
        hasMore: false,
      );
    }
    final query = <String>[
      'page=$page',
      if (creatorId != null) 'creator_id=$creatorId',
      if (followingOnly) 'following=1',
    ].join('&');
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/?$query',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected video response');
    try {
      return AnimalVideoPage(
        posts: raw.map((item) =>
            AnimalVideoPost.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unsupported video source');
    } on TypeError {
      throw const ApiFailure('Unexpected video response');
    }
  }

  Future<AnimalListing> getListing(String id) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ApiFailure('Invalid animal listing');
    }
    if (animaDemoMode) {
      for (final item in demoListingData) {
        if (item['id'] == id) {
          return AnimalListing.fromJson(item);
        }
      }
      throw const ApiFailure('Sample animal not found');
    }
    final response = await _client.get(
      _uri('/api/v1/listings/$id/'),
    ).timeout(const Duration(seconds: 15));
    return AnimalListing.fromJson(_decode(response));
  }

  Future<List<AnimalListing>> getListings() async {
    if (animaDemoMode) {
      return demoListingData.map(AnimalListing.fromJson).toList();
    }
    final response = await _client.get(
      _uri('/api/v1/listings/'),
    ).timeout(const Duration(seconds: 15));
    final payload = _decode(response);
    final raw = payload['results'] as List<dynamic>? ?? [];
    return raw.map((item) => AnimalListing.fromJson(item as Map<String, dynamic>)).toList();
  }

  /// Revoke every existing access and refresh session after password confirmation.
  /// Clear this phone only after the server confirms revocation; never report
  /// success on an HTTP error or network failure.
  Future<void> logoutAll(String currentPassword) async {
    Future<http.Response> send(String access) => _post(
      '/api/v1/auth/logout-all',
      {'current_password': currentPassword},
      token: access,
    );

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to manage account sessions');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not sign out other devices');
    }
    await _storage.delete(key: 'anima_access');
    await _storage.delete(key: 'anima_refresh');
  }

  Future<void> logout() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    final access = await _storage.read(key: 'anima_access');
    try {
      if (refresh != null && access != null) {
        await _post('/api/v1/auth/logout', {'refresh': refresh}, token: access);
      }
    } finally {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
    }
  }

  void dispose() => _client.close();
}
).hasMatch(creatorId)) {
      throw const ApiFailure('Invalid creator reference');
    }
    if (animaDemoMode) {
      if (creatorId != demoSellerId) {
        throw const ApiFailure('Sample creator not found');
      }
      return const CreatorPublicProfile(
        id: demoSellerId,
        displayName: 'Anima Demo Breeder',
        videosCount: 4,
        followersCount: 0,
        isFollowing: false,
        isSelf: false,
        isDemo: true,
      );
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/creators/$creatorId/',
    );
    try {
      return CreatorPublicProfile.fromJson(_decode(response));
    } on FormatException {
      throw const ApiFailure('Unexpected creator profile response');
    }
  }

  /// Idempotent follow/unfollow. Demo never simulates authenticated follows.
  Future<CreatorPublicProfile> setCreatorFollowing(
      String creatorId, bool follow) async {
    if (animaDemoMode) {
      throw const ApiFailure('Following is disabled in the sample preview');
    }
    if (!RegExp(r'^[0-9a-fA-F-]{36}
  /// Never silently fall back to anonymous visibility after an expired login.
  Future<http.Response> _optionalAuthGet(String path) async {
    var access = await _storage.read(key: 'anima_access');
    Future<http.Response> send(String? token) => _client.get(
      _uri(path),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    var response = await send(access);
    if (response.statusCode == 401 && access != null) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    return response;
  }

  Future<VideoCommentPage> getVideoComments(
      String videoId, {int page = 1}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) || page < 1) {
      throw const ApiFailure('Invalid comment page');
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/$videoId/comments/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected comment response');
    try {
      return VideoCommentPage(
        comments: raw.map((item) =>
          VideoComment.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unexpected comment response');
    } on TypeError {
      throw const ApiFailure('Unexpected comment response');
    }
  }

  Future<VideoCommentReceipt> postVideoComment(
      String videoId, String body, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(clientNonce) ||
        body.trim().length < 3 || body.trim().length > 500) {
      throw const ApiFailure('Write a comment of 3–500 characters');
    }
    final result = await _authorizedChatPost(
      '/api/v1/feed/videos/$videoId/comments/',
      {'body': body.trim(), 'client_nonce': clientNonce},
    );
    try {
      return VideoCommentReceipt.fromJson(result);
    } on FormatException {
      throw const ApiFailure('Unexpected comment submission response');
    }
  }

  Future<void> deleteVideoComment(String videoId, String commentId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(commentId)) {
      throw const ApiFailure('Invalid comment');
    }
    Future<http.Response> send(String access) => _client.delete(
      _uri('/api/v1/feed/videos/$videoId/comments/$commentId/'),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    var access = await _storage.read(key: 'anima_access');
    if (access == null) throw const ApiFailure('Sign in to manage comments');
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not withdraw comment');
    }
  }

  /// Public, paginated list of safety-reviewed videos.
  Future<AnimalVideoPage> getVideoFeed({int page = 1}) async {
    if (page < 1) throw const ApiFailure('Invalid video page');
    if (animaDemoMode) {
      return AnimalVideoPage(
        posts: page == 1
            ? demoVideoData.map(AnimalVideoPost.fromJson).toList()
            : const <AnimalVideoPost>[],
        hasMore: false,
      );
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected video response');
    try {
      return AnimalVideoPage(
        posts: raw.map((item) =>
            AnimalVideoPost.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unsupported video source');
    } on TypeError {
      throw const ApiFailure('Unexpected video response');
    }
  }

  Future<AnimalListing> getListing(String id) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ApiFailure('Invalid animal listing');
    }
    if (animaDemoMode) {
      for (final item in demoListingData) {
        if (item['id'] == id) {
          return AnimalListing.fromJson(item);
        }
      }
      throw const ApiFailure('Sample animal not found');
    }
    final response = await _client.get(
      _uri('/api/v1/listings/$id/'),
    ).timeout(const Duration(seconds: 15));
    return AnimalListing.fromJson(_decode(response));
  }

  Future<List<AnimalListing>> getListings() async {
    if (animaDemoMode) {
      return demoListingData.map(AnimalListing.fromJson).toList();
    }
    final response = await _client.get(
      _uri('/api/v1/listings/'),
    ).timeout(const Duration(seconds: 15));
    final payload = _decode(response);
    final raw = payload['results'] as List<dynamic>? ?? [];
    return raw.map((item) => AnimalListing.fromJson(item as Map<String, dynamic>)).toList();
  }

  /// Revoke every existing access and refresh session after password confirmation.
  /// Clear this phone only after the server confirms revocation; never report
  /// success on an HTTP error or network failure.
  Future<void> logoutAll(String currentPassword) async {
    Future<http.Response> send(String access) => _post(
      '/api/v1/auth/logout-all',
      {'current_password': currentPassword},
      token: access,
    );

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to manage account sessions');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not sign out other devices');
    }
    await _storage.delete(key: 'anima_access');
    await _storage.delete(key: 'anima_refresh');
  }

  Future<void> logout() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    final access = await _storage.read(key: 'anima_access');
    try {
      if (refresh != null && access != null) {
        await _post('/api/v1/auth/logout', {'refresh': refresh}, token: access);
      }
    } finally {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
    }
  }

  void dispose() => _client.close();
}
).hasMatch(creatorId)) {
      throw const ApiFailure('Invalid creator reference');
    }
    final uri = _uri('/api/v1/feed/creators/$creatorId/follow/');
    Future<http.Response> send(String token) {
      final headers = {'Authorization': 'Bearer $token'};
      return follow
          ? _client.put(uri, headers: headers).timeout(const Duration(seconds: 15))
          : _client.delete(uri, headers: headers).timeout(const Duration(seconds: 15));
    }

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Sign in and verify your email to follow creators');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    try {
      return CreatorPublicProfile.fromJson(_decode(response));
    } on FormatException {
      throw const ApiFailure('Unexpected follow response');
    }
  }

  /// Preserve blocked-user and own-reaction filtering for signed-in viewers.
  /// Never silently fall back to anonymous visibility after an expired login.
  Future<http.Response> _optionalAuthGet(String path) async {
    var access = await _storage.read(key: 'anima_access');
    Future<http.Response> send(String? token) => _client.get(
      _uri(path),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    var response = await send(access);
    if (response.statusCode == 401 && access != null) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    return response;
  }

  Future<VideoCommentPage> getVideoComments(
      String videoId, {int page = 1}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) || page < 1) {
      throw const ApiFailure('Invalid comment page');
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/$videoId/comments/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected comment response');
    try {
      return VideoCommentPage(
        comments: raw.map((item) =>
          VideoComment.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unexpected comment response');
    } on TypeError {
      throw const ApiFailure('Unexpected comment response');
    }
  }

  Future<VideoCommentReceipt> postVideoComment(
      String videoId, String body, {required String clientNonce}) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(clientNonce) ||
        body.trim().length < 3 || body.trim().length > 500) {
      throw const ApiFailure('Write a comment of 3–500 characters');
    }
    final result = await _authorizedChatPost(
      '/api/v1/feed/videos/$videoId/comments/',
      {'body': body.trim(), 'client_nonce': clientNonce},
    );
    try {
      return VideoCommentReceipt.fromJson(result);
    } on FormatException {
      throw const ApiFailure('Unexpected comment submission response');
    }
  }

  Future<void> deleteVideoComment(String videoId, String commentId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(videoId) ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(commentId)) {
      throw const ApiFailure('Invalid comment');
    }
    Future<http.Response> send(String access) => _client.delete(
      _uri('/api/v1/feed/videos/$videoId/comments/$commentId/'),
      headers: {'Authorization': 'Bearer $access'},
    ).timeout(const Duration(seconds: 15));
    var access = await _storage.read(key: 'anima_access');
    if (access == null) throw const ApiFailure('Sign in to manage comments');
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not withdraw comment');
    }
  }

  /// Public, paginated list of safety-reviewed videos.
  Future<AnimalVideoPage> getVideoFeed({int page = 1}) async {
    if (page < 1) throw const ApiFailure('Invalid video page');
    if (animaDemoMode) {
      return AnimalVideoPage(
        posts: page == 1
            ? demoVideoData.map(AnimalVideoPost.fromJson).toList()
            : const <AnimalVideoPost>[],
        hasMore: false,
      );
    }
    final response = await _optionalAuthGet(
      '/api/v1/feed/videos/?page=$page',
    );
    final data = _decode(response);
    final raw = data['results'];
    if (raw is! List) throw const ApiFailure('Unexpected video response');
    try {
      return AnimalVideoPage(
        posts: raw.map((item) =>
            AnimalVideoPost.fromJson(item as Map<String, dynamic>)).toList(),
        hasMore: data['next'] != null,
      );
    } on FormatException {
      throw const ApiFailure('Unsupported video source');
    } on TypeError {
      throw const ApiFailure('Unexpected video response');
    }
  }

  Future<AnimalListing> getListing(String id) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ApiFailure('Invalid animal listing');
    }
    if (animaDemoMode) {
      for (final item in demoListingData) {
        if (item['id'] == id) {
          return AnimalListing.fromJson(item);
        }
      }
      throw const ApiFailure('Sample animal not found');
    }
    final response = await _client.get(
      _uri('/api/v1/listings/$id/'),
    ).timeout(const Duration(seconds: 15));
    return AnimalListing.fromJson(_decode(response));
  }

  Future<List<AnimalListing>> getListings() async {
    if (animaDemoMode) {
      return demoListingData.map(AnimalListing.fromJson).toList();
    }
    final response = await _client.get(
      _uri('/api/v1/listings/'),
    ).timeout(const Duration(seconds: 15));
    final payload = _decode(response);
    final raw = payload['results'] as List<dynamic>? ?? [];
    return raw.map((item) => AnimalListing.fromJson(item as Map<String, dynamic>)).toList();
  }

  /// Revoke every existing access and refresh session after password confirmation.
  /// Clear this phone only after the server confirms revocation; never report
  /// success on an HTTP error or network failure.
  Future<void> logoutAll(String currentPassword) async {
    Future<http.Response> send(String access) => _post(
      '/api/v1/auth/logout-all',
      {'current_password': currentPassword},
      token: access,
    );

    var access = await _storage.read(key: 'anima_access');
    if (access == null) {
      throw const ApiFailure('Please sign in to manage account sessions');
    }
    var response = await send(access);
    if (response.statusCode == 401) {
      access = await _refresh();
      if (access == null) {
        throw const ApiFailure('Session expired. Sign in again.');
      }
      response = await send(access);
    }
    if (response.statusCode != 204) {
      _decode(response);
      throw const ApiFailure('Could not sign out other devices');
    }
    await _storage.delete(key: 'anima_access');
    await _storage.delete(key: 'anima_refresh');
  }

  Future<void> logout() async {
    final refresh = await _storage.read(key: 'anima_refresh');
    final access = await _storage.read(key: 'anima_access');
    try {
      if (refresh != null && access != null) {
        await _post('/api/v1/auth/logout', {'refresh': refresh}, token: access);
      }
    } finally {
      await _storage.delete(key: 'anima_access');
      await _storage.delete(key: 'anima_refresh');
    }
  }

  void dispose() => _client.close();
}
