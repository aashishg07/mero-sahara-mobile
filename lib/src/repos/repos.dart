import '../core/api_client.dart';
import '../models/models.dart';

class AuthRepository {
  AuthRepository(this.api);
  final ApiClient api;

  Future<void> _saveTokens(J r) async {
    final t = r['tokens'] is Map ? Map<String, dynamic>.from(r['tokens']) : r;
    await api.tokens.save(
        access: t['access'] as String?, refresh: t['refresh'] as String?);
  }

  Future<Account> signup({
    required String userType,
    required String fullName,
    required String password,
    String? phoneNumber,
    String? email,
    String language = 'en',
    String? qualifications,
    int? yearsOfExperience,
    List<String>? specialties,
  }) async {
    final r = await api.postMap('/auth/signup/', auth: false, body: {
      if (qualifications != null) 'qualifications': qualifications,
      if (yearsOfExperience != null) 'years_of_experience': yearsOfExperience,
      if (specialties != null) 'specialties': specialties,
      'preferred_language': language,
      'user_type': userType,
      'full_name': fullName,
      'password': password,
      if (phoneNumber != null) 'phone_number': phoneNumber,
      if (email != null) 'email': email,
    });
    await _saveTokens(r);
    return me();
  }

  Future<void> verifyContact(String identifier, String code) =>
      api.postMap('/auth/otp/verify/', body: {
        'identifier': identifier,
        'code': code,
        'purpose': 'verify',
      });

  Future<Account> login(String identifier, String password,
      {String? deviceName, String? platform}) async {
    final r = await api.postMap('/auth/login/', auth: false, body: {
      'identifier': identifier,
      'password': password,
      if (deviceName != null) 'device_name': deviceName,
      if (platform != null) 'platform': platform,
    });
    await _saveTokens(r);
    return me();
  }

  Future<void> sendOtp(String identifier, String purpose) =>
      api.postMap('/auth/otp/send/',
          auth: false, body: {'identifier': identifier, 'purpose': purpose});

  Future<void> requestPasswordReset(String identifier) => api
      .postMap('/auth/password/reset/', auth: false, body: {'identifier': identifier});

  Future<void> resetPassword(String id, String code, String newPassword) =>
      api.postMap('/auth/password/reset/confirm/', auth: false, body: {
        'identifier': id,
        'code': code,
        'new_password': newPassword,
      });

  Future<Account> loginWithOtp(String phone, String code) async {
    final r = await api.postMap('/auth/otp/verify/', auth: false, body: {
      'identifier': phone,
      'code': code,
      'purpose': 'login',
    });
    await _saveTokens(r);
    return me();
  }

  Future<Account> activateParent(String phone, String code,
      {String? password}) async {
    final r = await api.postMap('/auth/parent/activate/', auth: false, body: {
      'identifier': phone,
      'code': code,
      if (password != null && password.isNotEmpty) 'password': password,
    });
    await _saveTokens(r);
    return me();
  }

  Future<Account> me() async => Account(await api.getMap('/auth/me/'));

  Future<Account> updateMe(J patch) async =>
      Account(await api.patchMap('/auth/me/', body: patch));

  Future<void> logout() async {
    final refresh = api.tokens.refresh;
    try {
      if (refresh != null) {
        await api.postMap('/auth/session/logout/', body: {'refresh': refresh});
      }
    } catch (_) {}
    await api.tokens.clear();
  }

  Future<void> registerPushToken(String token, String platform) =>
      api.postMap('/notifications/devices/',
          body: {'token': token, 'platform': platform});

  Future<void> unregisterPushToken(String token) =>
      api.delete('/notifications/devices/', body: {'token': token});
}

class FamiliesRepository {
  FamiliesRepository(this.api);
  final ApiClient api;

  Future<List<Family>> families() async =>
      (await api.getList('/families/')).map((e) => Family(Map.from(e))).toList();

  Future<Family> createFamily(String name) async =>
      Family(await api.postMap('/families/', body: {'name': name}));

  Future<Paged<Parent>> parents({String? family, int page = 1}) async =>
      Paged.from(
          await api.getMap('/parents/', q: {'family': family, 'page': page}),
          Parent.new);

  Future<Parent> parent(String id) async =>
      Parent(await api.getMap('/parents/$id/'));

  Future<Parent> registerParent(J body) async =>
      Parent(await api.postMap('/parents/', body: body));

  Future<Parent> updateParent(String id, J body) async =>
      Parent(await api.patchMap('/parents/$id/', body: body));

  Future<List<J>> emergencyContacts(String parentId) async =>
      (await api.getList('/parents/$parentId/emergency-contacts/'))
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  Future<J> addEmergencyContact(String parentId, J body) => api.postMap(
      '/parents/$parentId/emergency-contacts/',
      body: {'priority': 1, ...body});

  Future<J> grantParentAccess(String parentId, String phone,
          {String? fullName,
          bool canRequest = false,
          bool canApprove = false,
          bool canPay = false}) =>
      api.postMap('/parents/$parentId/access/', body: {
        'phone_number': phone,
        if (fullName != null && fullName.isNotEmpty) 'full_name': fullName,
        'can_request_services': canRequest,
        'can_view_tasks': true,
        'can_confirm_arrival': true,
        'can_confirm_completion': true,
        'can_approve_quotations': canApprove,
        'can_make_payments': canPay,
      });

  Future<List<J>> members(String familyId) async =>
      (await api.getList('/families/$familyId/members/'))
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  Future<J> invite(String familyId,
          {required String email, required String role, J? permissions}) =>
      api.postMap('/families/$familyId/invitations/', body: {
        'email': email,
        'role': role,
        if (permissions != null) 'permissions': permissions,
      });

  Future<List<dynamic>> invitations() => api.getList('/families/invitations/');

  Future<J> acceptInvitation(String token) =>
      api.postMap('/families/invitations/accept/', body: {'token': token});

  Future<List<J>> timeline(String parentId, {String? from, String? to}) async =>
      (await api.getList('/parents/$parentId/timeline/',
              q: {'from': from, 'to': to}))
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
}

class RequestsRepository {
  RequestsRepository(this.api);
  final ApiClient api;

  Future<List<ServiceItem>> services({String? category, String? search}) async =>
      (await api.getList('/services/',
              q: {'category': category, 'search': search}))
          .map((e) => ServiceItem(Map.from(e)))
          .toList();

  Future<Paged<ServiceRequest>> list({String? status, int page = 1}) async =>
      Paged.from(
          await api.getMap('/requests/', q: {'status': status, 'page': page}),
          ServiceRequest.new);

  Future<ServiceRequest> get(String id) async =>
      ServiceRequest(await api.getMap('/requests/$id/'));

  Future<ServiceRequest> create({
    required String parent,
    required String service,
    required String description,
    required String date,
    String? time,
    String? duration,
    String? address,
    String? family,
    double? latitude,
    double? longitude,
    String? offeredAmount,
    bool submit = true,
  }) async =>
      ServiceRequest(await api.postMap('/requests/', body: {
        'parent': parent,
        'service': service,
        'description': description,
        'preferred_date': date,
        if (time != null) 'preferred_time': time,
        if (duration != null && duration.isNotEmpty)
          'expected_duration_minutes': int.tryParse(duration) ?? duration,
        if (address != null && address.isNotEmpty) 'location_address': address,
        if (family != null) 'family': family,
        if (latitude != null && longitude != null) ...{
          'latitude': latitude,
          'longitude': longitude,
        },
        if (offeredAmount != null && offeredAmount.isNotEmpty)
          'offered_amount': offeredAmount,
        'submit': submit,
      }));

  /// Suggested price (catalog rate × duration) and the counter-offer cap.
  Future<J> estimate(String service, int minutes) =>
      api.getMap('/requests/estimate/', q: {'service': service, 'minutes': minutes});

  Future<ServiceRequest> changeOffer(String id, String amount) async =>
      ServiceRequest(await api.postMap('/requests/$id/offer/', body: {'amount': amount}));

  Future<ServiceRequest> acceptOffer(String id, String offerId) async =>
      ServiceRequest(await api.postMap('/requests/$id/offers/$offerId/accept/'));

  Future<ServiceRequest> declineOffer(String id, String offerId, String reason) async =>
      ServiceRequest(await api.postMap('/requests/$id/offers/$offerId/decline/',
          body: {'reason': reason}));

  Future<ServiceRequest> update(String id, J body) async =>
      ServiceRequest(await api.patchMap('/requests/$id/', body: body));

  Future<ServiceRequest> submit(String id) async =>
      ServiceRequest(await api.postMap('/requests/$id/submit/'));

  Future<ServiceRequest> cancel(String id) async =>
      ServiceRequest(await api.postMap('/requests/$id/cancel/'));

  Future<ServiceRequest> approveQuotation(String id) async =>
      ServiceRequest(await api.postMap('/requests/$id/approve-quotation/'));

  Future<ServiceRequest> rejectQuotation(String id, String reason) async =>
      ServiceRequest(await api.postMap('/requests/$id/reject-quotation/',
          body: {'reason': reason}));
}

class TasksRepository {
  TasksRepository(this.api);
  final ApiClient api;

  Future<Paged<Task>> list({String? status, bool? active, int page = 1}) async =>
      Paged.from(
          await api.getMap('/tasks/', q: {
            'status': status,
            'active': active == null ? null : '$active',
            'page': page,
          }),
          Task.new);

  Future<Task> get(String id) async => Task(await api.getMap('/tasks/$id/'));

  Future<List<J>> events(String id) async =>
      (await api.getList('/tasks/$id/events/'))
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  Future<Task> _post(String p, [J? body]) async =>
      Task(await api.postMap(p, body: body));

  // Family / parent
  Future<Task> confirmArrival(String id) => _post('/tasks/$id/confirm-arrival/');
  Future<Task> confirmCompletion(String id) => _post('/tasks/$id/confirm/');
  Future<Task> cancel(String id, {required String reason}) =>
      _post('/tasks/$id/cancel/', {'reason': reason});
  Future<Task> dispute(String id, String reason) =>
      _post('/tasks/$id/dispute/', {'reason': reason});
  Future<J> confirmHours(String id) =>
      api.postMap('/tasks/$id/working-hours/confirm/', body: {'confirm': true});
  Future<J> review(String id, {required int rating, String? feedback}) =>
      api.postMap('/tasks/$id/reviews/',
          body: {'rating': rating, if (feedback != null) 'feedback': feedback});

  // Assistant
  Future<Task> acknowledge(String id) => _post('/assistant/tasks/$id/acknowledge/');
  Future<Task> decline(String id, String reason) =>
      _post('/assistant/tasks/$id/decline/', {'reason': reason});
  Future<Task> arrive(String id, {double? lat, double? lng}) =>
      _post('/tasks/$id/arrive/', _coords(lat, lng));
  Future<Task> start(String id, {double? lat, double? lng}) =>
      _post('/tasks/$id/start/', _coords(lat, lng));

  // Live trip: assistant shares position from "Start trip" until arrival.
  Future<Task> startTrip(String id, {required double lat, required double lng}) =>
      _post('/tasks/$id/start-trip/', _coords(lat, lng));
  Future<void> sendLocation(String id, double lat, double lng) =>
      api.postMap('/tasks/$id/location/', body: {'latitude': lat, 'longitude': lng});
  Future<J> tracking(String id) => api.getMap('/tasks/$id/tracking/');
  Future<Task> pause(String id) => _post('/tasks/$id/pause/');
  Future<Task> resume(String id) => _post('/tasks/$id/resume/');
  Future<Task> complete(String id,
          {required String report, double? lat, double? lng}) =>
      _post('/tasks/$id/complete/',
          {'report': report, 'submit_hours': true, ..._coords(lat, lng)});
  Future<J> workingHours(String id) => api.getMap('/tasks/$id/working-hours/');

  Future<J> uploadEvidence(String id, String path) =>
      api.upload('/tasks/$id/attachments/', {'attachment_type': 'evidence'},
          files: {'file': path});

  Future<J> submitExpense(String id,
          {required String category,
          required String description,
          required String amount,
          String? receiptPath}) =>
      api.upload(
          '/tasks/$id/expenses/',
          {'category': category, 'description': description, 'amount': amount},
          files: {if (receiptPath != null) 'receipt': receiptPath});

  Future<List<dynamic>> expenseCategories() =>
      api.getList('/expenses/categories/');

  J _coords(double? lat, double? lng) => {
        if (lat != null && lng != null) 'latitude': lat,
        if (lat != null && lng != null) 'longitude': lng,
      };
}

class BillingRepository {
  BillingRepository(this.api);
  final ApiClient api;

  Future<Paged<Invoice>> invoices({int page = 1}) async =>
      Paged.from(await api.getMap('/invoices/', q: {'page': page}), Invoice.new);

  Future<Invoice> invoice(String id) async =>
      Invoice(await api.getMap('/invoices/$id/'));

  Future<List<int>> invoicePdf(String id) => api.getBytes('/invoices/$id/download/');

  Future<List<Provider>> providers() async =>
      (await api.getList('/payments/providers/'))
          .map((e) => Provider(Map.from(e)))
          .toList();

  Future<Payment> initiate(String invoiceId, String provider,
      {String? amount, required String idempotencyKey}) async {
    return Payment(await api.postMap('/payments/initiate/',
        body: {
          'invoice': invoiceId,
          'provider': provider,
          if (amount != null) 'amount': amount,
          'idempotency_key': idempotencyKey,
        }));
  }

  Future<Payment> verify(String paymentId) async =>
      Payment(await api.postMap('/payments/verify/', body: {'payment': paymentId}));

  Future<Payment> payment(String id) async =>
      Payment(await api.getMap('/payments/$id/'));

  Future<List<int>> receiptPdf(String id) => api.getBytes('/payments/$id/receipt/');

  Future<J> requestRefund(String paymentId, String reason) =>
      api.postMap('/payments/$paymentId/refund/', body: {'reason': reason});
}

class AssistantRepository {
  AssistantRepository(this.api);
  final ApiClient api;

  Future<J> register() => api.postMap('/assistants/register/');

  // Open job board
  Future<List<OpenJob>> openJobs() async =>
      (await api.getList('/assistant/open-requests/'))
          .whereType<Map>()
          .map((e) => OpenJob(Map<String, dynamic>.from(e)))
          .toList();
  Future<OpenJob> openJob(String id) async =>
      OpenJob(await api.getMap('/assistant/open-requests/$id/'));
  Future<J> acceptJob(String id) => api.postMap('/assistant/open-requests/$id/accept/');
  Future<OpenJob> counterJob(String id, String amount, {String note = ''}) async =>
      OpenJob(await api.postMap('/assistant/open-requests/$id/counter/',
          body: {'amount': amount, if (note.isNotEmpty) 'note': note}));
  Future<OpenJob> withdrawCounter(String id) async =>
      OpenJob(await api.postMap('/assistant/open-requests/$id/withdraw/'));
  Future<J> profile() => api.getMap('/assistants/profile/');
  Future<J> updateProfile(J body) => api.patchMap('/assistants/profile/', body: body);

  /// Saves qualifications / experience / specialties; returns the profile as
  /// the server normalized it (render `specialty_tags`).
  Future<J> updateWork({
    String? qualifications,
    int? yearsOfExperience,
    List<String>? specialties,
  }) =>
      updateProfile({
        if (qualifications != null) 'qualifications': qualifications,
        if (yearsOfExperience != null) 'years_of_experience': yearsOfExperience,
        if (specialties != null) 'specialties': specialties,
      });

  /// Live suggestion vocabulary (operations' per-service keywords). Needs login.
  Future<List<String>> specialtySuggestions() async {
    try {
      final r = await api.getList('/services/');
      final out = <String>{};
      for (final e in r.whereType<Map>()) {
        out.addAll(splitTags(e['specialty_tags']?.toString()));
      }
      return out.toList();
    } on ApiError {
      return const [];
    }
  }
  Future<J> uploadPhoto(String path) =>
      api.patchForm('/assistants/profile/', {}, files: {'profile_photo': path});
  Future<J> submitForVerification() => api.postMap('/assistants/submit/');
  Future<J> verification() => api.getMap('/assistants/verification/');
  Future<List<dynamic>> documents() => api.getList('/assistants/documents/');
  Future<J> uploadDocument(String type, String path) =>
      api.upload('/assistants/documents/', {'document_type': type},
          files: {'file': path});
  Future<J> setAvailability(String status) =>
      api.patchMap('/assistants/availability/', body: {'status': status});
  Future<List<dynamic>> areas() => api.getList('/services/areas/');
  Future<List<dynamic>> categories() => api.getList('/services/categories/');
  Future<J> earnings() => api.getMap('/assistant/earnings/');
  Future<List<dynamic>> compensations() => api.getList('/assistant/compensations/');
  Future<List<dynamic>> payouts() => api.getList('/assistant/payouts/');
}

class CommonRepository {
  CommonRepository(this.api);
  final ApiClient api;

  Future<Paged<AppNotification>> notifications(
          {bool unreadOnly = false, int page = 1}) async =>
      Paged.from(
          await api.getMap('/notifications/', q: {
            'unread': unreadOnly ? 'true' : null,
            'page': page,
          }),
          AppNotification.new);

  Future<void> markRead(String id) => api.postMap('/notifications/$id/read/');
  Future<void> markAllRead() => api.postMap('/notifications/read-all/');

  Future<String> emergencyDisclaimer() async {
    final r = await api.getMap('/emergencies/disclaimer/');
    return (r['disclaimer'] ?? r['text'] ?? r['message'] ?? '').toString();
  }

  Future<J> reportEmergency({
    String? parent,
    String? task,
    required String category,
    required String description,
    double? lat,
    double? lng,
  }) =>
      api.postMap('/emergencies/', body: {
        if (parent != null) 'parent': parent,
        if (task != null) 'task': task,
        'category': category,
        'description': description,
        if (lat != null && lng != null) 'latitude': lat,
        if (lat != null && lng != null) 'longitude': lng,
      });

  Future<J> createTicket({required String subject, required String message}) =>
      api.postMap('/support/tickets/',
          body: {'category': 'other', 'subject': subject, 'description': message});
}
