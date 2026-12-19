import 'package:dio/dio.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';

/// Unified client for the NestJS `/trainers/console/*` endpoints.
class TrainerConsoleService {
  TrainerConsoleService._();

  static final TrainerConsoleService instance = TrainerConsoleService._();

  Dio get _dio => ApiClient.instance.dio;

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }

  List<Map<String, dynamic>> _asList(Object? data) {
    if (data is! List) return const <Map<String, dynamic>>[];
    return data.map(_asMap).toList();
  }

  Future<TrainerDashboardSummary> getDashboardSummary() async {
    final res = await _dio.get<Object?>('/trainers/console/summary');
    return TrainerDashboardSummary.fromJson(_asMap(res.data));
  }

  Future<TrainerClientRosterResponse> getClients({
    String? search,
    String segment = 'all',
  }) async {
    final res = await _dio.get<Object?>(
      '/trainers/console/clients',
      queryParameters: <String, dynamic>{
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'segment': segment,
      },
    );
    return TrainerClientRosterResponse.fromJson(_asMap(res.data));
  }

  Future<Client360Overview> getClientOverview(String athleteId) async {
    final res = await _dio.get<Object?>(
      '/trainers/console/clients/$athleteId/overview',
    );
    return Client360Overview.fromJson(_asMap(res.data));
  }

  Future<TrainerOrderDeskResponse> getOrdersDesk({String filter = 'all'}) async {
    final res = await _dio.get<Object?>(
      '/trainers/console/orders',
      queryParameters: <String, dynamic>{'filter': filter},
    );
    return TrainerOrderDeskResponse.fromJson(_asMap(res.data));
  }

  Future<void> respondToClientRequest(
    String athleteId, {
    required bool accept,
  }) async {
    await _dio.post<Object?>(
      '/trainers/requests/$athleteId/respond',
      data: <String, dynamic>{'status': accept ? 'ACCEPTED' : 'REJECTED'},
    );
  }

  Future<TrainerClientNoteModel> createClientNote({
    required String athleteId,
    required String content,
    String category = 'general',
    List<String> tags = const <String>[],
    bool isPinned = false,
  }) async {
    final res = await _dio.post<Object?>(
      '/trainers/console/clients/$athleteId/notes',
      data: <String, dynamic>{
        'category': category,
        'content': content,
        'tags': tags,
        'isPinned': isPinned,
      },
    );
    return TrainerClientNoteModel.fromJson(_asMap(res.data));
  }

  Future<TrainerClientNoteModel> updateClientNote({
    required String noteId,
    String? content,
    String? category,
    List<String>? tags,
    bool? isPinned,
  }) async {
    final res = await _dio.patch<Object?>(
      '/trainers/console/notes/$noteId',
      data: <String, dynamic>{
        if (content != null) 'content': content,
        if (category != null) 'category': category,
        if (tags != null) 'tags': tags,
        if (isPinned != null) 'isPinned': isPinned,
      },
    );
    return TrainerClientNoteModel.fromJson(_asMap(res.data));
  }

  Future<void> deleteClientNote(String noteId) async {
    await _dio.delete<Object?>('/trainers/console/notes/$noteId');
  }

  Future<List<TrainerCheckInModel>> getCheckIns({String? status}) async {
    final res = await _dio.get<Object?>(
      '/trainers/console/check-ins',
      queryParameters: <String, dynamic>{
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return _asList(res.data).map(TrainerCheckInModel.fromJson).toList();
  }

  Future<TrainerCheckInModel> createCheckInForClient({
    required String athleteId,
    double? weightKg,
    int? sleepQuality,
    int? energyLevel,
    int? sorenessLevel,
    int? adherenceScore,
    String? notes,
  }) async {
    final res = await _dio.post<Object?>(
      '/trainers/console/clients/$athleteId/check-ins',
      data: <String, dynamic>{
        if (weightKg != null) 'weightKg': weightKg,
        if (sleepQuality != null) 'sleepQuality': sleepQuality,
        if (energyLevel != null) 'energyLevel': energyLevel,
        if (sorenessLevel != null) 'sorenessLevel': sorenessLevel,
        if (adherenceScore != null) 'adherenceScore': adherenceScore,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return TrainerCheckInModel.fromJson(_asMap(res.data));
  }

  Future<TrainerCheckInModel> reviewCheckIn({
    required String checkInId,
    String? feedback,
    String status = 'reviewed',
  }) async {
    final res = await _dio.patch<Object?>(
      '/trainers/console/check-ins/$checkInId/review',
      data: <String, dynamic>{
        if (feedback != null) 'trainerFeedback': feedback,
        'status': status,
      },
    );
    return TrainerCheckInModel.fromJson(_asMap(res.data));
  }

  Future<List<TrainerProgramTemplateModel>> getTemplates({String? kind}) async {
    final res = await _dio.get<Object?>(
      '/trainers/console/templates',
      queryParameters: <String, dynamic>{
        if (kind != null && kind.isNotEmpty) 'kind': kind,
      },
    );
    return _asList(res.data).map(TrainerProgramTemplateModel.fromJson).toList();
  }

  Future<TrainerProgramTemplateModel> createTemplate({
    required String kind,
    required String title,
    required Map<String, dynamic> payload,
    String? description,
    String? goalTag,
    String? levelTag,
    int durationWeeks = 4,
  }) async {
    final res = await _dio.post<Object?>(
      '/trainers/console/templates',
      data: <String, dynamic>{
        'kind': kind,
        'title': title,
        'payload': payload,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (goalTag != null && goalTag.trim().isNotEmpty) 'goalTag': goalTag.trim(),
        if (levelTag != null && levelTag.trim().isNotEmpty) 'levelTag': levelTag.trim(),
        'durationWeeks': durationWeeks,
      },
    );
    return TrainerProgramTemplateModel.fromJson(_asMap(res.data));
  }

  Future<TrainerProgramTemplateModel> updateTemplate({
    required String templateId,
    String? title,
    String? description,
    String? goalTag,
    String? levelTag,
    int? durationWeeks,
    Map<String, dynamic>? payload,
  }) async {
    final res = await _dio.patch<Object?>(
      '/trainers/console/templates/$templateId',
      data: <String, dynamic>{
        if (title != null) 'title': title.trim(),
        if (description != null) 'description': description.trim(),
        if (goalTag != null) 'goalTag': goalTag.trim(),
        if (levelTag != null) 'levelTag': levelTag.trim(),
        if (durationWeeks != null) 'durationWeeks': durationWeeks,
        if (payload != null) 'payload': payload,
      },
    );
    return TrainerProgramTemplateModel.fromJson(_asMap(res.data));
  }

  Future<void> deleteTemplate(String templateId) async {
    await _dio.delete<Object?>('/trainers/console/templates/$templateId');
  }

  Future<Map<String, dynamic>> assignTemplate({
    required String templateId,
    required String athleteId,
    String? customTitle,
    String? subscriptionId,
  }) async {
    final res = await _dio.post<Object?>(
      '/trainers/console/templates/$templateId/assign',
      data: <String, dynamic>{
        'athleteId': athleteId,
        if (customTitle != null && customTitle.trim().isNotEmpty)
          'customTitle': customTitle.trim(),
        if (subscriptionId != null && subscriptionId.trim().isNotEmpty)
          'subscriptionId': subscriptionId.trim(),
      },
    );
    return _asMap(res.data);
  }

  Future<TrainerLedgerResponse> getLedger({int limit = 50, int offset = 0}) async {
    final res = await _dio.get<Object?>(
      '/trainers/console/ledger',
      queryParameters: <String, dynamic>{'limit': limit, 'offset': offset},
    );
    return TrainerLedgerResponse.fromJson(_asMap(res.data));
  }

  Future<TrainerReviewsSummary> getMyReviews() async {
    final res = await _dio.get<Object?>('/trainers/console/reviews');
    return TrainerReviewsSummary.fromJson(_asMap(res.data));
  }

  /// Athlete submits a weekly check-in to their trainer.
  Future<TrainerCheckInModel> submitCheckInAsAthlete({
    required String trainerId,
    double? weightKg,
    int? sleepQuality,
    int? energyLevel,
    int? sorenessLevel,
    int? adherenceScore,
    String? notes,
    List<String>? photos,
  }) async {
    final res = await _dio.post<Object?>(
      '/trainers/$trainerId/check-ins',
      data: <String, dynamic>{
        if (weightKg != null) 'weightKg': weightKg,
        if (sleepQuality != null) 'sleepQuality': sleepQuality,
        if (energyLevel != null) 'energyLevel': energyLevel,
        if (sorenessLevel != null) 'sorenessLevel': sorenessLevel,
        if (adherenceScore != null) 'adherenceScore': adherenceScore,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (photos != null && photos.isNotEmpty) 'photos': photos,
      },
    );
    return TrainerCheckInModel.fromJson(_asMap(res.data));
  }

  /// Athlete fetches their own submitted check-ins and trainer feedback.
  Future<List<TrainerCheckInModel>> getMyCheckIns({String? trainerId}) async {
    final res = await _dio.get<Object?>(
      '/trainers/my/check-ins',
      queryParameters: <String, dynamic>{
        if (trainerId != null && trainerId.isNotEmpty) 'trainerId': trainerId,
      },
    );
    return _asList(res.data)
        .map((e) => TrainerCheckInModel.fromJson(_asMap(e)))
        .toList();
  }
}
