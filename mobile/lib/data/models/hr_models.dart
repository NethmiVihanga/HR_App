import 'app_user.dart';

import '../../core/json.dart';

export '../../core/json.dart';

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
List<T> _list<T>(dynamic v, T Function(Json) f) =>
    (v as List? ?? const []).map((e) => f(e as Json)).toList();

// ---------------------------------------------------------------------------
// People
// ---------------------------------------------------------------------------
class Person {
  const Person({
    required this.id,
    required this.fullName,
    required this.email,
    required this.employeeCode,
    required this.role,
    this.phone,
    this.department,
    this.designation,
  });

  final String id;
  final String fullName;
  final String email;
  final String employeeCode;
  final String role;
  final String? phone;
  final String? department;
  final String? designation;

  String get initials => initialsOf(fullName);
  String get headline =>
      [designation, department].whereType<String>().join(' · ');

  factory Person.fromJson(Json j) => Person(
    id: j['id'] as String,
    fullName: j['fullName'] as String,
    email: j['email'] as String? ?? '',
    employeeCode: j['employeeCode'] as String? ?? '',
    role: j['role'] as String? ?? 'employee',
    phone: j['phone'] as String?,
    department: j['department'] as String?,
    designation: j['designation'] as String?,
  );
}

// ---------------------------------------------------------------------------
// Attendance
// ---------------------------------------------------------------------------
class AttendanceDay {
  const AttendanceDay({
    required this.date,
    required this.working,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.workedMinutes,
    this.overtimeMinutes = 0,
    this.holidayName,
    this.leaveType,
    this.note,
  });

  final String date;
  final bool working;

  /// present | late | absent | leave | holiday | weekend | upcoming |
  /// not_checked_in | not_employed
  final String status;
  final String? checkIn;
  final String? checkOut;
  final int? workedMinutes;
  final int overtimeMinutes;
  final String? holidayName;
  final String? leaveType;
  final String? note;

  bool get isPresent => status == 'present' || status == 'late';
  DateTime get dateTime => DateTime.parse(date);

  factory AttendanceDay.fromJson(Json j) => AttendanceDay(
    date: j['date'] as String,
    working: j['working'] as bool? ?? true,
    status: j['status'] as String,
    checkIn: j['checkIn'] as String?,
    checkOut: j['checkOut'] as String?,
    workedMinutes: (j['workedMinutes'] as num?)?.toInt(),
    overtimeMinutes: _i(j['overtimeMinutes']),
    holidayName: j['holidayName'] as String?,
    leaveType: j['leaveType'] as String?,
    note: j['note'] as String?,
  );
}

class TodayStatus {
  const TodayStatus(this.day, {required this.workStart, required this.workEnd});

  final AttendanceDay day;
  final String workStart;
  final String workEnd;

  factory TodayStatus.fromJson(Json j) => TodayStatus(
    AttendanceDay.fromJson(j),
    workStart: j['workStart'] as String? ?? '09:00',
    workEnd: j['workEnd'] as String? ?? '17:00',
  );
}

class AttendanceSummary {
  const AttendanceSummary({
    this.workingDays = 0,
    this.workingDaysSoFar = 0,
    this.present = 0,
    this.late = 0,
    this.absent = 0,
    this.leave = 0,
    this.unpaidLeave = 0,
    this.workedMinutes = 0,
    this.overtimeMinutes = 0,
  });

  final int workingDays;
  final int workingDaysSoFar;
  final int present;
  final int late;
  final int absent;
  final int leave;
  final int unpaidLeave;
  final int workedMinutes;
  final int overtimeMinutes;

  /// Share of elapsed working days the employee was present (0–1).
  double get attendanceRate {
    final base = workingDaysSoFar - leave;
    return base <= 0 ? 1 : (present / base).clamp(0, 1).toDouble();
  }

  factory AttendanceSummary.fromJson(Json j) => AttendanceSummary(
    workingDays: _i(j['workingDays']),
    workingDaysSoFar: _i(j['workingDaysSoFar']),
    present: _i(j['present']),
    late: _i(j['late']),
    absent: _i(j['absent']),
    leave: _i(j['leave']),
    unpaidLeave: _i(j['unpaidLeave']),
    workedMinutes: _i(j['workedMinutes']),
    overtimeMinutes: _i(j['overtimeMinutes']),
  );
}

class MonthAttendance {
  const MonthAttendance({
    required this.month,
    required this.today,
    required this.days,
    required this.summary,
  });

  final String month;
  final String today;
  final List<AttendanceDay> days;
  final AttendanceSummary summary;

  factory MonthAttendance.fromJson(Json j) => MonthAttendance(
    month: j['month'] as String,
    today: j['today'] as String,
    days: _list(j['days'], AttendanceDay.fromJson),
    summary: AttendanceSummary.fromJson(j['summary'] as Json),
  );
}

class BoardCounts {
  const BoardCounts({
    this.present = 0,
    this.late = 0,
    this.absent = 0,
    this.notCheckedIn = 0,
    this.onLeave = 0,
    this.total = 0,
  });

  final int present;
  final int late;
  final int absent;
  final int notCheckedIn;
  final int onLeave;
  final int total;

  factory BoardCounts.fromJson(Json j) => BoardCounts(
    present: _i(j['present']),
    late: _i(j['late']),
    absent: _i(j['absent']),
    notCheckedIn: _i(j['notCheckedIn']),
    onLeave: _i(j['onLeave']),
    total: _i(j['total']),
  );
}

class BoardRow {
  const BoardRow(this.employee, this.day);

  final Person employee;
  final AttendanceDay day;

  factory BoardRow.fromJson(Json j) => BoardRow(
    Person.fromJson(j['employee'] as Json),
    AttendanceDay.fromJson(j),
  );
}

class DayBoard {
  const DayBoard({
    required this.date,
    required this.today,
    required this.working,
    required this.counts,
    required this.rows,
    this.holidayName,
  });

  final String date;
  final String today;
  final bool working;
  final String? holidayName;
  final BoardCounts counts;
  final List<BoardRow> rows;

  factory DayBoard.fromJson(Json j) => DayBoard(
    date: j['date'] as String,
    today: j['today'] as String,
    working: j['working'] as bool? ?? true,
    holidayName: j['holidayName'] as String?,
    counts: BoardCounts.fromJson(j['counts'] as Json),
    rows: _list(j['rows'], BoardRow.fromJson),
  );
}

// ---------------------------------------------------------------------------
// Leave
// ---------------------------------------------------------------------------
class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.userId,
    required this.employeeName,
    required this.employeeCode,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.days,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.department,
    this.reviewNote,
    this.reviewerName,
  });

  final String id;
  final String userId;
  final String employeeName;
  final String employeeCode;
  final String? department;
  final String type;
  final String startDate;
  final String endDate;
  final int days;
  final String reason;
  final String status; // pending | approved | rejected | cancelled
  final String? reviewNote;
  final String? reviewerName;
  final DateTime createdAt;

  factory LeaveRequest.fromJson(Json j) {
    final employee = j['employee'] as Json? ?? const {};
    final reviewer = j['reviewedBy'] as Json?;
    return LeaveRequest(
      id: j['id'] as String,
      userId: j['userId'] as String,
      employeeName: employee['fullName'] as String? ?? '',
      employeeCode: employee['employeeCode'] as String? ?? '',
      department: employee['department'] as String?,
      type: j['type'] as String,
      startDate: j['startDate'] as String,
      endDate: j['endDate'] as String,
      days: _i(j['days']),
      reason: j['reason'] as String? ?? '',
      status: j['status'] as String,
      reviewNote: j['reviewNote'] as String?,
      reviewerName: reviewer?['fullName'] as String?,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );
  }
}

class LeaveBalanceItem {
  const LeaveBalanceItem({
    required this.entitled,
    required this.used,
    required this.pending,
    required this.remaining,
  });

  final int entitled;
  final int used;
  final int pending;
  final int remaining;

  factory LeaveBalanceItem.fromJson(Json j) => LeaveBalanceItem(
    entitled: _i(j['entitled']),
    used: _i(j['used']),
    pending: _i(j['pending']),
    remaining: _i(j['remaining']),
  );
}

typedef LeaveBalance = Map<String, LeaveBalanceItem>;

LeaveBalance leaveBalanceFromJson(Json j) =>
    j.map((k, v) => MapEntry(k, LeaveBalanceItem.fromJson(v as Json)));

// ---------------------------------------------------------------------------
// Payroll
// ---------------------------------------------------------------------------
class Payslip {
  const Payslip(this.json);

  final Json json;

  Json get _employee => json['employee'] as Json? ?? const {};
  Json get inputs => json['inputs'] as Json? ?? const {};
  Json get earnings => json['earnings'] as Json? ?? const {};
  Json get deductions => json['deductions'] as Json? ?? const {};
  Json get employer => json['employer'] as Json? ?? const {};
  Json get rates => json['rates'] as Json? ?? const {};
  Json get adjustments => json['adjustments'] as Json? ?? const {};

  String get userId => json['userId'] as String;
  String get month => json['month'] as String;
  String get status => json['status'] as String;
  bool get isDraft => status == 'draft';
  String get currency => json['currency'] as String? ?? 'LKR';
  String get employeeName => _employee['fullName'] as String? ?? '';
  String get employeeCode => _employee['employeeCode'] as String? ?? '';
  String? get department => _employee['department'] as String?;
  String? get designation => _employee['designation'] as String?;
  double get netPay => _d(json['netPay']);
  double get dailyRate => _d(json['dailyRate']);
  double get hourlyRate => _d(json['hourlyRate']);
  DateTime? get publishedAt =>
      DateTime.tryParse(json['publishedAt'] as String? ?? '');

  double earning(String k) => _d(earnings[k]);
  double deduction(String k) => _d(deductions[k]);
  double employerPart(String k) => _d(employer[k]);
  int input(String k) => _i(inputs[k]);
  double rate(String k) => _d(rates[k]);
  double get bonus => _d(adjustments['bonus']);
  double get otherDeduction => _d(adjustments['otherDeduction']);
  String? get adjustmentNote => adjustments['note'] as String?;
}

class PayrollTotals {
  const PayrollTotals(this.json);

  final Json json;

  int get count => _i(json['count']);
  double get earnings => _d(json['earnings']);
  double get deductions => _d(json['deductions']);
  double get netPay => _d(json['netPay']);
  double get employerEpf => _d(json['employerEpf']);
  double get employerEtf => _d(json['employerEtf']);
}

class PayrollRun {
  const PayrollRun({
    required this.month,
    required this.status,
    required this.isCurrentMonth,
    required this.currency,
    required this.totals,
    required this.payslips,
  });

  final String month;
  final String status; // none | draft | published
  final bool isCurrentMonth;
  final String currency;
  final PayrollTotals totals;
  final List<Payslip> payslips;

  factory PayrollRun.fromJson(Json j) => PayrollRun(
    month: j['month'] as String,
    status: j['status'] as String,
    isCurrentMonth: j['isCurrentMonth'] as bool? ?? false,
    currency: j['currency'] as String? ?? 'LKR',
    totals: PayrollTotals(j['totals'] as Json? ?? const {}),
    payslips: _list(j['payslips'], (e) => Payslip(e)),
  );
}

// ---------------------------------------------------------------------------
// Company
// ---------------------------------------------------------------------------
class Holiday {
  const Holiday(this.date, this.name);

  final String date;
  final String name;

  factory Holiday.fromJson(Json j) =>
      Holiday(j['date'] as String, j['name'] as String);
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.authorName,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String authorName;
  final DateTime createdAt;

  factory Announcement.fromJson(Json j) => Announcement(
    id: j['id'] as String,
    title: j['title'] as String,
    body: j['body'] as String,
    authorName: j['authorName'] as String? ?? 'HR',
    createdAt: DateTime.parse(j['createdAt'] as String),
  );
}

class TaxBracket {
  TaxBracket({this.width, required this.rate});

  double? width; // null = everything above
  double rate;

  factory TaxBracket.fromJson(Json j) =>
      TaxBracket(width: (j['width'] as num?)?.toDouble(), rate: _d(j['rate']));
  Json toJson() => {'width': width, 'rate': rate};
}

class CompanySettings {
  CompanySettings(Json j)
    : companyName = j['companyName'] as String? ?? 'i4Matrix',
      companyAddress = j['companyAddress'] as String? ?? '',
      companyPhone = j['companyPhone'] as String? ?? '',
      companyEmail = j['companyEmail'] as String? ?? '',
      companyWebsite = j['companyWebsite'] as String? ?? '',
      signatoryName = j['signatoryName'] as String? ?? '',
      signatoryTitle =
          j['signatoryTitle'] as String? ?? 'Human Resources Manager',
      trackingStartDate = j['trackingStartDate'] as String?,
      timezone = j['timezone'] as String? ?? 'Asia/Colombo',
      currency = j['currency'] as String? ?? 'LKR',
      workStart = j['workStart'] as String? ?? '09:00',
      workEnd = j['workEnd'] as String? ?? '17:00',
      graceMinutes = _i(j['graceMinutes']),
      workingDays = (j['workingDays'] as List? ?? const [1, 2, 3, 4, 5])
          .map((e) => (e as num).toInt())
          .toSet(),
      standardHours = _d(j['standardHours']),
      overtimeMultiplier = _d(j['overtimeMultiplier']),
      epfEmployeeRate = _d(j['epfEmployeeRate']),
      epfEmployerRate = _d(j['epfEmployerRate']),
      etfRate = _d(j['etfRate']),
      taxEnabled = j['taxEnabled'] as bool? ?? true,
      taxFreeMonthly = _d(j['taxFreeMonthly']),
      taxBrackets = _list(j['taxBrackets'], TaxBracket.fromJson),
      leaveEntitlements = (j['leaveEntitlements'] as Json? ?? const {}).map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      );

  String companyName;

  // Letterhead for appointment and service letters.
  String companyAddress;
  String companyPhone;
  String companyEmail;
  String companyWebsite;
  String signatoryName;
  String signatoryTitle;

  /// First day attendance is tracked in the app ('YYYY-MM-DD').
  String? trackingStartDate;
  String timezone;
  String currency;
  String workStart;
  String workEnd;
  int graceMinutes;
  Set<int> workingDays; // 0 = Sunday … 6 = Saturday
  double standardHours;
  double overtimeMultiplier;
  double epfEmployeeRate;
  double epfEmployerRate;
  double etfRate;
  bool taxEnabled;
  double taxFreeMonthly;
  List<TaxBracket> taxBrackets;
  Map<String, int> leaveEntitlements;

  Json toJson() => {
    'companyName': companyName,
    'companyAddress': companyAddress.trim(),
    'companyPhone': companyPhone.trim(),
    'companyEmail': companyEmail.trim(),
    'companyWebsite': companyWebsite.trim(),
    'signatoryName': signatoryName.trim(),
    'signatoryTitle': signatoryTitle.trim(),
    'trackingStartDate': trackingStartDate,
    'currency': currency,
    'workStart': workStart,
    'workEnd': workEnd,
    'graceMinutes': graceMinutes,
    'workingDays': (workingDays.toList()..sort()),
    'standardHours': standardHours,
    'overtimeMultiplier': overtimeMultiplier,
    'epfEmployeeRate': epfEmployeeRate,
    'epfEmployerRate': epfEmployerRate,
    'etfRate': etfRate,
    'taxEnabled': taxEnabled,
    'taxFreeMonthly': taxFreeMonthly,
    'taxBrackets': taxBrackets.map((b) => b.toJson()).toList(),
    'leaveEntitlements': leaveEntitlements,
  };
}

// ---------------------------------------------------------------------------
// Dashboards
// ---------------------------------------------------------------------------
class TrendPoint {
  const TrendPoint(
    this.date,
    this.working,
    this.present,
    this.absent,
    this.onLeave,
  );

  final String date;
  final bool working;
  final int present;
  final int absent;
  final int onLeave;

  factory TrendPoint.fromJson(Json j) => TrendPoint(
    j['date'] as String,
    j['working'] as bool? ?? true,
    _i(j['present']),
    _i(j['absent']),
    _i(j['onLeave']),
  );
}

class AdminDashboard {
  AdminDashboard(Json j)
    : today = j['today'] as String,
      time = j['time'] as String? ?? '',
      lateCutoffPassed = j['lateCutoffPassed'] as bool? ?? false,
      working = j['working'] as bool? ?? true,
      holidayName = j['holidayName'] as String?,
      currency = j['currency'] as String? ?? 'LKR',
      employees = _i((j['counts'] as Json)['employees']),
      counts = BoardCounts.fromJson(j['counts'] as Json),
      pendingApprovals = _i(j['pendingApprovals']),
      pendingLeaves = _i(j['pendingLeaves']),
      remoteWorkPending = _remotePending(j['onlineWork']),
      interns = _i(j['interns']),
      internshipsEnding = _i(j['internshipsEnding']),
      trend = _list(j['trend'], TrendPoint.fromJson),
      departments = (j['departments'] as List? ?? const [])
          .map((e) => (e['name'] as String, _i(e['count'])))
          .toList(),
      recentCheckIns = _list(j['recentCheckIns'], BoardRow.fromJson),
      payrollMonth = (j['payroll'] as Json)['month'] as String,
      payrollStatus = (j['payroll'] as Json)['status'] as String,
      payrollTotals = PayrollTotals(
        (j['payroll'] as Json)['totals'] as Json? ?? const {},
      ),
      announcements = _list(j['announcements'], Announcement.fromJson);

  final String today;
  final String time;
  final bool lateCutoffPassed;
  final bool working;
  final String? holidayName;
  final String currency;
  final int employees;
  final BoardCounts counts;
  final int pendingApprovals;
  final int pendingLeaves;

  /// Remote-work check-ins and daily work logs waiting for verification.
  final int remoteWorkPending;
  final int interns;

  /// Internships ending within 30 days (or already ended).
  final int internshipsEnding;
  final List<TrendPoint> trend;
  final List<(String, int)> departments;
  final List<BoardRow> recentCheckIns;
  final String payrollMonth;
  final String payrollStatus;
  final PayrollTotals payrollTotals;
  final List<Announcement> announcements;
}

int _remotePending(Object? onlineWork) {
  final counts = onlineWork is Map ? onlineWork['counts'] : null;
  if (counts is! Map) return 0;
  return _i(counts['meetingPending']) + _i(counts['workLogsPending']);
}

class EmployeeDashboard {
  EmployeeDashboard(Json j)
    : today = TodayStatus.fromJson(j['today'] as Json),
      month = (j['month'] as Json)['month'] as String,
      summary = AttendanceSummary.fromJson(
        (j['month'] as Json)['summary'] as Json,
      ),
      leaveBalance = leaveBalanceFromJson(j['leaveBalance'] as Json),
      latestPayslip = j['latestPayslip'] == null
          ? null
          : Payslip(j['latestPayslip'] as Json),
      announcements = _list(j['announcements'], Announcement.fromJson),
      currency = j['currency'] as String? ?? 'LKR';

  final TodayStatus today;
  final String month;
  final AttendanceSummary summary;
  final LeaveBalance leaveBalance;
  final Payslip? latestPayslip;
  final List<Announcement> announcements;
  final String currency;
}

// ---------------------------------------------------------------------------
// Emailed one-time codes
// ---------------------------------------------------------------------------
class CodeInfo {
  const CodeInfo({
    required this.email,
    required this.resendInSeconds,
    required this.expiresInSeconds,
  });

  final String email;
  final int resendInSeconds;
  final int expiresInSeconds;

  factory CodeInfo.fromJson(Json j) => CodeInfo(
    email: j['email'] as String? ?? '',
    resendInSeconds: _i(j['resendInSeconds']),
    expiresInSeconds: _i(j['expiresInSeconds']),
  );
}

// ---------------------------------------------------------------------------
// Online Work & Google Meet Verification Models
// ---------------------------------------------------------------------------
class GoogleMeeting {
  const GoogleMeeting({
    required this.id,
    required this.title,
    required this.meetUrl,
    required this.scheduledTime,
    this.description,
    this.isActive = true,
    this.isDefault = false,
  });

  final String id;
  final String title;
  final String meetUrl;
  final String scheduledTime;
  final String? description;
  final bool isActive;
  final bool isDefault;

  factory GoogleMeeting.fromJson(Json j) => GoogleMeeting(
    id: j['id'] as String? ?? '',
    title: j['title'] as String? ?? 'Daily Team Standup',
    meetUrl: j['meetUrl'] as String? ?? 'https://meet.google.com',
    scheduledTime: j['scheduledTime'] as String? ?? '09:30',
    description: j['description'] as String?,
    isActive: j['isActive'] as bool? ?? true,
    isDefault: j['isDefault'] as bool? ?? false,
  );

  Json toJson() => {
    'title': title,
    'meetUrl': meetUrl,
    'scheduledTime': scheduledTime,
    if (description != null) 'description': description,
    'isActive': isActive,
  };
}

class MeetingAttendance {
  const MeetingAttendance({
    required this.id,
    required this.userId,
    required this.userName,
    this.userEmail,
    this.department,
    required this.meetingId,
    required this.meetingTitle,
    required this.date,
    required this.joinTime,
    required this.screenshot,
    this.notes,
    required this.status,
    this.adminFeedback,
    this.verifiedBy,
    this.verifiedAt,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String? userEmail;
  final String? department;
  final String meetingId;
  final String meetingTitle;
  final String date;
  final String joinTime;
  final String screenshot;
  final String? notes;
  final String status; // 'pending' | 'verified' | 'rejected'
  final String? adminFeedback;
  final String? verifiedBy;
  final String? verifiedAt;
  final String? createdAt;

  bool get isVerified => status == 'verified';
  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';

  factory MeetingAttendance.fromJson(Json j) => MeetingAttendance(
    id: j['id'] as String? ?? '',
    userId: j['userId'] as String? ?? '',
    userName: j['userName'] as String? ?? '',
    userEmail: j['userEmail'] as String?,
    department: j['department'] as String?,
    meetingId: j['meetingId'] as String? ?? '',
    meetingTitle: j['meetingTitle'] as String? ?? '',
    date: j['date'] as String? ?? '',
    joinTime: j['joinTime'] as String? ?? '',
    screenshot: j['screenshot'] as String? ?? '',
    notes: j['notes'] as String?,
    status: j['status'] as String? ?? 'pending',
    adminFeedback: j['adminFeedback'] as String?,
    verifiedBy: j['verifiedBy'] as String?,
    verifiedAt: j['verifiedAt'] as String?,
    createdAt: j['createdAt'] as String?,
  );
}

class MeetingAbsence {
  const MeetingAbsence({
    required this.id,
    required this.userId,
    required this.userName,
    this.userEmail,
    this.department,
    required this.meetingTitle,
    required this.date,
    required this.reasonCategory,
    required this.reasonDetail,
    this.proofAttachment,
    required this.status,
    this.adminNote,
    this.reviewedBy,
    this.reviewedAt,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String? userEmail;
  final String? department;
  final String meetingTitle;
  final String date;
  final String reasonCategory;
  final String reasonDetail;
  final String? proofAttachment;
  final String status; // 'reported' | 'excused' | 'unexcused'
  final String? adminNote;
  final String? reviewedBy;
  final String? reviewedAt;
  final String? createdAt;

  bool get isExcused => status == 'excused';
  bool get isReported => status == 'reported';

  String get reasonCategoryLabel {
    switch (reasonCategory) {
      case 'internet_outage':
        return 'Internet Outage';
      case 'power_failure':
        return 'Power Failure';
      case 'illness':
        return 'Sickness / Health';
      case 'client_emergency':
        return 'Urgent Client Call';
      case 'other':
      default:
        return 'Personal Emergency / Other';
    }
  }

  factory MeetingAbsence.fromJson(Json j) => MeetingAbsence(
    id: j['id'] as String? ?? '',
    userId: j['userId'] as String? ?? '',
    userName: j['userName'] as String? ?? '',
    userEmail: j['userEmail'] as String?,
    department: j['department'] as String?,
    meetingTitle: j['meetingTitle'] as String? ?? '',
    date: j['date'] as String? ?? '',
    reasonCategory: j['reasonCategory'] as String? ?? 'other',
    reasonDetail: j['reasonDetail'] as String? ?? '',
    proofAttachment: j['proofAttachment'] as String?,
    status: j['status'] as String? ?? 'reported',
    adminNote: j['adminNote'] as String?,
    reviewedBy: j['reviewedBy'] as String?,
    reviewedAt: j['reviewedAt'] as String?,
    createdAt: j['createdAt'] as String?,
  );
}

class WorkTask {
  const WorkTask({
    required this.id,
    required this.title,
    required this.status,
    this.hoursSpent,
    this.deliverable,
  });

  final String id;
  final String title;
  final String status; // 'completed' | 'in_progress' | 'blocked'
  final double? hoursSpent;
  final String? deliverable;

  factory WorkTask.fromJson(Json j) => WorkTask(
    id: j['id'] as String? ?? '',
    title: j['title'] as String? ?? '',
    status: j['status'] as String? ?? 'completed',
    hoursSpent: (j['hoursSpent'] as num?)?.toDouble(),
    deliverable: j['deliverable'] as String?,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'status': status,
    if (hoursSpent != null) 'hoursSpent': hoursSpent,
    if (deliverable != null) 'deliverable': deliverable,
  };
}

class DailyWorkLog {
  const DailyWorkLog({
    required this.id,
    required this.userId,
    required this.userName,
    this.userEmail,
    this.department,
    required this.date,
    required this.tasks,
    required this.summary,
    this.deliverablesUrl,
    this.screenshots = const [],
    this.blockers,
    required this.hoursWorked,
    required this.status,
    this.adminFeedback,
    this.verifiedBy,
    this.verifiedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String? userEmail;
  final String? department;
  final String date;
  final List<WorkTask> tasks;
  final String summary;
  final String? deliverablesUrl;
  final List<String> screenshots;
  final String? blockers;
  final double hoursWorked;
  final String status; // 'submitted' | 'verified' | 'needs_revision'
  final String? adminFeedback;
  final String? verifiedBy;
  final String? verifiedAt;
  final String? createdAt;
  final String? updatedAt;

  bool get isVerified => status == 'verified';
  bool get isSubmitted => status == 'submitted';
  bool get needsRevision => status == 'needs_revision';

  factory DailyWorkLog.fromJson(Json j) => DailyWorkLog(
    id: j['id'] as String? ?? '',
    userId: j['userId'] as String? ?? '',
    userName: j['userName'] as String? ?? '',
    userEmail: j['userEmail'] as String?,
    department: j['department'] as String?,
    date: j['date'] as String? ?? '',
    tasks: _list(j['tasks'], WorkTask.fromJson),
    summary: j['summary'] as String? ?? '',
    deliverablesUrl: j['deliverablesUrl'] as String?,
    screenshots: (j['screenshots'] as List? ?? const [])
        .map((e) => e.toString())
        .toList(),
    blockers: j['blockers'] as String?,
    hoursWorked: (j['hoursWorked'] as num?)?.toDouble() ?? 8.0,
    status: j['status'] as String? ?? 'submitted',
    adminFeedback: j['adminFeedback'] as String?,
    verifiedBy: j['verifiedBy'] as String?,
    verifiedAt: j['verifiedAt'] as String?,
    createdAt: j['createdAt'] as String?,
    updatedAt: j['updatedAt'] as String?,
  );
}

class EmployeeOnlineWorkToday {
  const EmployeeOnlineWorkToday({
    required this.date,
    required this.meetings,
    this.meetingAttendance,
    this.meetingAbsence,
    this.dailyWorkLog,
  });

  final String date;
  final List<GoogleMeeting> meetings;
  final MeetingAttendance? meetingAttendance;
  final MeetingAbsence? meetingAbsence;
  final DailyWorkLog? dailyWorkLog;

  factory EmployeeOnlineWorkToday.fromJson(Json j) => EmployeeOnlineWorkToday(
    date: j['date'] as String? ?? '',
    meetings: _list(j['meetings'], GoogleMeeting.fromJson),
    meetingAttendance: j['meetingAttendance'] != null
        ? MeetingAttendance.fromJson(j['meetingAttendance'] as Json)
        : null,
    meetingAbsence: j['meetingAbsence'] != null
        ? MeetingAbsence.fromJson(j['meetingAbsence'] as Json)
        : null,
    dailyWorkLog: j['dailyWorkLog'] != null
        ? DailyWorkLog.fromJson(j['dailyWorkLog'] as Json)
        : null,
  );
}

class OnlineEmployeeRow {
  const OnlineEmployeeRow({
    required this.user,
    this.meetingAttendance,
    this.meetingAbsence,
    this.dailyWorkLog,
    required this.meetingStatus,
    required this.workStatus,
  });

  final Person user;
  final MeetingAttendance? meetingAttendance;
  final MeetingAbsence? meetingAbsence;
  final DailyWorkLog? dailyWorkLog;
  final String meetingStatus;
  final String workStatus;

  factory OnlineEmployeeRow.fromJson(Json j) => OnlineEmployeeRow(
    user: Person.fromJson(j['user'] as Json),
    meetingAttendance: j['meetingAttendance'] != null
        ? MeetingAttendance.fromJson(j['meetingAttendance'] as Json)
        : null,
    meetingAbsence: j['meetingAbsence'] != null
        ? MeetingAbsence.fromJson(j['meetingAbsence'] as Json)
        : null,
    dailyWorkLog: j['dailyWorkLog'] != null
        ? DailyWorkLog.fromJson(j['dailyWorkLog'] as Json)
        : null,
    meetingStatus: j['meetingStatus'] as String? ?? 'not_attended',
    workStatus: j['workStatus'] as String? ?? 'not_submitted',
  );
}

class AdminOnlineOverview {
  const AdminOnlineOverview({
    required this.date,
    required this.meetings,
    required this.counts,
    required this.rows,
    required this.attendances,
    required this.absences,
    required this.workLogs,
  });

  final String date;
  final List<GoogleMeeting> meetings;
  final Map<String, int> counts;
  final List<OnlineEmployeeRow> rows;
  final List<MeetingAttendance> attendances;
  final List<MeetingAbsence> absences;
  final List<DailyWorkLog> workLogs;

  factory AdminOnlineOverview.fromJson(Json j) {
    final countsMap = <String, int>{};
    if (j['counts'] is Map) {
      for (final e in (j['counts'] as Map).entries) {
        countsMap[e.key.toString()] = _i(e.value);
      }
    }
    return AdminOnlineOverview(
      date: j['date'] as String? ?? '',
      meetings: _list(j['meetings'], GoogleMeeting.fromJson),
      counts: countsMap,
      rows: _list(j['rows'], OnlineEmployeeRow.fromJson),
      attendances: _list(j['attendances'], MeetingAttendance.fromJson),
      absences: _list(j['absences'], MeetingAbsence.fromJson),
      workLogs: _list(j['workLogs'], DailyWorkLog.fromJson),
    );
  }
}

// ---------------------------------------------------------------------------
// Appointment / service letters
// ---------------------------------------------------------------------------
class Letter {
  Letter(this.json);

  final Json json;

  Json get _snapshot => json['snapshot'] as Json? ?? const {};
  Json get employee => _snapshot['employee'] as Json? ?? const {};
  Json get company => _snapshot['company'] as Json? ?? const {};

  String get id => json['id'] as String? ?? '';
  String get userId => json['userId'] as String? ?? '';
  String get type => json['type'] as String; // appointment | service
  bool get isAppointment => type == 'appointment';
  String get title => isAppointment ? 'Appointment letter' : 'Service letter';
  String get refNo => json['refNo'] as String? ?? '';
  String get purpose => json['purpose'] as String? ?? '';
  String get addressedTo =>
      json['addressedTo'] as String? ?? 'To whom it may concern';
  String? get nic => json['nic'] as String?;
  String? get address => json['address'] as String?;
  DateTime get issuedAt =>
      DateTime.tryParse(json['issuedAt'] as String? ?? '')?.toLocal() ??
      DateTime.now();

  String get employeeName => employee['fullName'] as String? ?? '';
  String get employeeCode => employee['employeeCode'] as String? ?? '';
  String? get designation => employee['designation'] as String?;
  String? get department => employee['department'] as String?;
  String get joinDate => employee['joinDate'] as String? ?? '';
  bool get isIntern => employee['employmentType'] == 'intern';
  String? get internshipEnd => employee['internshipEnd'] as String?;
  double get basicSalary => _d(employee['basicSalary']);
  double get allowance => _d(employee['allowance']);

  String get companyName => company['name'] as String? ?? 'i4Matrix';
  String _c(String k) => (company[k] as String? ?? '').trim();
  String get companyAddress => _c('address');
  String get companyPhone => _c('phone');
  String get companyEmail => _c('email');
  String get companyWebsite => _c('website');
  String get signatoryName => _c('signatoryName');
  String get signatoryTitle {
    final t = _c('signatoryTitle');
    return t.isEmpty ? 'Human Resources Manager' : t;
  }

  String get currency => company['currency'] as String? ?? 'LKR';
  String get workStart => company['workStart'] as String? ?? '09:00';
  String get workEnd => company['workEnd'] as String? ?? '17:00';
  List<int> get workingDays => (company['workingDays'] as List? ?? const [])
      .map((e) => (e as num).toInt())
      .toList();

  static Letter fromJson(Json j) => Letter(j);
}

// ---------------------------------------------------------------------------
// Notifications
// ---------------------------------------------------------------------------
class AppNotification {
  AppNotification(Json j)
    : id = j['id'] as String? ?? '',
      title = j['title'] as String? ?? '',
      body = j['body'] as String? ?? '',
      type = j['type'] as String? ?? 'general',
      read = j['read'] as bool? ?? false,
      createdAt =
          DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now();

  final String id;
  final String title;
  final String body;

  /// leave | letter | payslip | announcement | holiday | attendance | employee
  final String type;
  final bool read;
  final DateTime createdAt;
}

class NotificationsPage {
  NotificationsPage(Json j)
    : items = _list(j['notifications'], AppNotification.new),
      unread = _i(j['unread']);

  final List<AppNotification> items;
  final int unread;
}

// ---------------------------------------------------------------------------
// Team chat
// ---------------------------------------------------------------------------
class ChatMessage {
  ChatMessage(Json j)
    : id = j['id'] as String? ?? '',
      userId = j['userId'] as String? ?? '',
      name = j['name'] as String? ?? '',
      role = j['role'] as String? ?? 'employee',
      text = j['text'] as String? ?? '',
      createdAt =
          DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now();

  final String id;
  final String userId;
  final String name;
  final String role;
  final String text;
  final DateTime createdAt;
}
