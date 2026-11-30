import '../core/api_client.dart';

/// Thin, tolerant wrappers over server JSON. Unknown fields never break parsing.
class Obj {
  Obj(this.j);
  final J j;

  String? str(String k) {
    final v = j[k];
    return v == null ? null : '$v';
  }

  String get id => str('id') ?? '';
  List<J> list(String k) => ((j[k] as List?) ?? const [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
  J? map(String k) =>
      j[k] is Map ? Map<String, dynamic>.from(j[k] as Map) : null;
  DateTime? date(String k) {
    final s = str(k);
    return s == null ? null : DateTime.tryParse(s);
  }
}

mixin Perms on Obj {
  Set<String> get myPermissions {
    final p = j['my_permissions'];
    if (p is List) return p.map((e) => '$e').toSet();
    if (p is Map) {
      return p.entries.where((e) => e.value == true).map((e) => '${e.key}').toSet();
    }
    return {};
  }

  bool can(String code) => myPermissions.contains(code);
}

/// Permission codes. Verify against GET /families/permission-catalog/.
class P {
  static const requestService = 'request_services';
  static const approveQuotation = 'approve_quotations';
  static const makePayment = 'make_payments';
  static const viewInvoices = 'view_invoices';
  static const viewTasks = 'view_tasks';
  static const confirmArrival = 'confirm_arrival';
  static const confirmCompletion = 'confirm_completion';
  static const confirmHours = 'confirm_hours';
  static const editParent = 'edit_parent';
  static const inviteMembers = 'invite_members';
  static const manageParentAccess = 'manage_parent_access';
}

class Account extends Obj {
  Account(super.j);
  String get userType => str('user_type') ?? '';
  String get fullName => str('full_name') ?? '';
  String get language => str('preferred_language') ?? 'en';
  bool get isVerified =>
      j['is_verified'] == true ||
      j['is_phone_verified'] == true ||
      j['is_email_verified'] == true;
  String? get phone => str('phone_number');
  String? get email => str('email');
}

class Family extends Obj with Perms {
  Family(super.j);
  String get name => str('name') ?? '';
}

class Parent extends Obj with Perms {
  Parent(super.j);
  String get name => str('full_name') ?? '';
  String? get phone => str('phone_number');
  String? get address => str('address');
  bool get canRequest => can(P.requestService);
  bool get canApproveQuotes => can(P.approveQuotation);
  bool get canPay => can(P.makePayment);
  bool get canSeeInvoices => can(P.viewInvoices);
}

class ServiceItem extends Obj {
  ServiceItem(super.j);
  String localizedName(String lang) =>
      (lang == 'ne' ? str('name_ne') : null) ?? str('name') ?? '';
  String? get category => str('category_name');
  String? get minDuration => str('minimum_duration_minutes');
  String? get rate => str('current_hourly_rate');
  List<String> get specialtyTags => splitTags(str('specialty_tags'));
}

/// Splits the server's comma-separated tag string (already normalized).
List<String> splitTags(String? s) => (s ?? '')
    .split(',')
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toList();

/// Reads tags from a JSON map: prefers the `specialty_tags` array, falls back
/// to the comma-separated `specialties` string.
List<String> tagsOf(Map<String, dynamic>? j) {
  final t = j?['specialty_tags'];
  if (t is List) return t.map((e) => '$e').toList();
  return splitTags(j?['specialties']?.toString());
}

class ServiceRequest extends Obj {
  ServiceRequest(super.j);
  String get status => str('status') ?? '';
  String? get statusNote => str('status_note');
  String get title => str('service_name') ?? 'Request';
  String? get parentId => str('parent');
  String? get parentName => str('parent_name');
  List<J> get events => list('events');
  J? get quotation => map('current_quotation');
  String? get requestedDate => str('preferred_date');
  bool get needsClarification => status == 'clarification_required';
  bool get hasQuote => quotation != null && status == 'awaiting_approval';

  bool canDecideQuotation(Parent p) => hasQuote && p.canApproveQuotes;
  bool get isCancellable =>
      const {'draft', 'submitted', 'open', 'under_review', 'clarification_required',
          'quotation_prepared', 'awaiting_approval', 'approved'}
          .contains(status);

  /// Open job board: visible to matching assistants at [offeredAmount].
  bool get isOpen => status == 'open';
  String? get suggestedAmount => str('suggested_amount');
  String? get offeredAmount => str('offered_amount');
  String? get agreedAmount => str('agreed_amount');
  String? get taskId => str('task_id');
  List<J> get offers => list('offers');
  List<J> get pendingOffers =>
      offers.where((o) => o['status'] == 'pending').toList();
}

/// A request on the assistant's open job board (no family details).
class OpenJob extends Obj {
  OpenJob(super.j);
  String get title => str('service_name') ?? 'Job';
  String? get category => str('category_name');
  String? get description => str('description');
  String? get instructions => str('additional_instructions');
  String? get day => str('preferred_date');
  String? get time => str('preferred_time');
  int get minutes => int.tryParse(str('expected_duration_minutes') ?? '') ?? 60;
  String? get address => str('location_address');
  String? get offeredAmount => str('offered_amount');
  String? get maxCounterAmount => str('max_counter_amount');
  J? get myOffer => map('my_offer');
}

class Task extends Obj {
  Task(super.j);
  String get status => str('status') ?? '';
  String get title => str('service_name') ?? 'Task';
  String? get parentName => str('parent_name');
  String? get parentId => str('parent');
  String? get parentPhone => str('parent_phone');
  String? get parentAddress => str('parent_address');
  String? get description => str('description');
  String? get accessibilityNeeds => str('accessibility_needs');
  String? get assistanceNotes => str('assistance_notes');
  DateTime? get scheduledAt => date('scheduled_start');
  String? get scheduledDate => null;
  DateTime? get arrivedAt => date('arrived_at');
  DateTime? get tripStartedAt => date('trip_started_at');
  /// The assistant has left and not yet arrived: the family can track them.
  bool get onTheWay =>
      tripStartedAt != null && arrivedAt == null && const {'accepted', 'scheduled'}.contains(status);
  J? get assistantInfo => map('assistant_info');
  J? get workingHours => map('working_hours');
  String? get workingHoursStatus => workingHours?['status']?.toString();
  String? get invoiceId => str('invoice_id');
  List<J> get emergencyContacts => list('emergency_contacts');
  bool get isTerminal => const {'completed', 'cancelled'}.contains(status);
}

class Invoice extends Obj {
  Invoice(super.j);
  String get status => str('status') ?? '';
  String get number => str('invoice_number') ?? '#$id';
  String? get total => str('total_amount');
  String? get balance => str('balance_due');
  List<J> get lines => list('line_items');
  bool get payable =>
      !const {'paid', 'refunded'}.contains(status);
}

class Payment extends Obj {
  Payment(super.j);
  String get status => str('status') ?? '';
  bool get succeeded => status == 'succeeded';
  bool get failed => status == 'failed' || status == 'cancelled';
  String? get failureReason => str('failure_reason');
  J get providerData => map('provider_data') ?? {};
}

class Provider extends Obj {
  Provider(super.j);
  String get code => str('key') ?? '';
  String get name => str('label') ?? code;
  bool get manual => j['manual'] == true;
}

class AppNotification extends Obj {
  AppNotification(super.j);
  String get title => str('title') ?? '';
  String? get body => str('message');
  bool get read => j['is_read'] == true;
  String? get type => str('notification_type');
  String? get relatedType => str('related_object_type');
  String? get relatedId => str('related_object_id');
  DateTime? get createdAt => date('created_at');
}
