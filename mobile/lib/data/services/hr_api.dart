import 'dart:convert';
import 'dart:typed_data';

import '../../core/config/api_config.dart';
import '../../core/utils/validators.dart';
import '../models/app_user.dart';
import '../models/hr_models.dart';
import 'api_client.dart';

/// Typed access to every i4MatrixHR endpoint.
class HrApi {
  HrApi(this._api);

  final ApiClient _api;

  // ---- Auth ---------------------------------------------------------------
  Future<({String token, AppUser user})> login(
    String email,
    String password,
  ) async {
    final j = await _api.post('/api/auth/login', {
      'email': email.trim(),
      'password': password,
    });
    return (
      token: j['token'] as String,
      user: AppUser.fromJson(j['user'] as Json),
    );
  }

  /// Creates an account and emails a 6-digit code; verifying it activates the account.
  Future<({AppUser user, CodeInfo verification})> register(Json body) async {
    final j = await _api.post('/api/auth/register', body);
    return (
      user: AppUser.fromJson(j['user'] as Json),
      verification: CodeInfo.fromJson(j['verification'] as Json),
    );
  }

  Future<AppUser> verifyEmail(String email, String code) async =>
      AppUser.fromJson(
        (await _api.post('/api/auth/verify-email', {
              'email': email,
              'code': code,
            }))['user']
            as Json,
      );

  Future<CodeInfo> resendVerification(String email) async => CodeInfo.fromJson(
    (await _api.post('/api/auth/resend-verification', {
          'email': email,
        }))['verification']
        as Json,
  );

  /// Always succeeds (the API never reveals whether an account exists).
  Future<CodeInfo> forgotPassword(String email) async => CodeInfo.fromJson(
    (await _api.post('/api/auth/forgot-password', {
          'email': email,
        }))['verification']
        as Json,
  );

  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) => _api.post('/api/auth/reset-password', {
    'email': email,
    'code': code,
    'newPassword': newPassword,
  });

  Future<AppUser> me() async =>
      AppUser.fromJson((await _api.get('/api/auth/me'))['user'] as Json);

  // ---- Employee self-service ----------------------------------------------
  Future<EmployeeDashboard> myDashboard() async =>
      EmployeeDashboard(await _api.get('/api/me/dashboard'));

  Future<TodayStatus> checkIn() async => TodayStatus.fromJson(
    (await _api.post('/api/me/attendance/check-in'))['today'] as Json,
  );

  Future<TodayStatus> checkOut() async => TodayStatus.fromJson(
    (await _api.post('/api/me/attendance/check-out'))['today'] as Json,
  );

  Future<MonthAttendance> myAttendance(String month) async =>
      MonthAttendance.fromJson(
        await _api.get('/api/me/attendance', query: {'month': month}),
      );

  Future<({List<LeaveRequest> leaves, LeaveBalance balance})> myLeaves() async {
    final j = await _api.get('/api/me/leaves');
    return (
      leaves: (j['leaves'] as List)
          .map((e) => LeaveRequest.fromJson(e as Json))
          .toList(),
      balance: leaveBalanceFromJson(j['balance'] as Json),
    );
  }

  Future<void> applyLeave({
    required String type,
    required String startDate,
    required String endDate,
    required String reason,
  }) => _api.post('/api/me/leaves', {
    'type': type,
    'startDate': startDate,
    'endDate': endDate,
    'reason': reason,
  });

  Future<void> cancelLeave(String id) => _api.post('/api/me/leaves/$id/cancel');

  Future<List<Payslip>> myPayslips() async =>
      ((await _api.get('/api/me/payslips'))['payslips'] as List)
          .map((e) => Payslip(e as Json))
          .toList();

  Future<AppUser> updateProfile({String? fullName, String? phone}) async =>
      AppUser.fromJson(
        (await _api.patch('/api/me/profile', {
              'fullName': ?fullName,
              'phone': (phone == null || phone.trim().isEmpty)
                  ? null
                  : Validators.normalizePhone(phone),
            }))['user']
            as Json,
      );

  /// Returns a fresh session token; other devices are signed out.
  Future<String> changePassword(String current, String next) async =>
      (await _api.post('/api/me/change-password', {
            'currentPassword': current,
            'newPassword': next,
          }))['token']
          as String;

  // ---- Company ------------------------------------------------------------
  Future<CompanySettings> settings() async =>
      CompanySettings((await _api.get('/api/settings'))['settings'] as Json);

  Future<List<Holiday>> holidays(int year) async =>
      ((await _api.get('/api/holidays', query: {'year': '$year'}))['holidays']
              as List)
          .map((e) => Holiday.fromJson(e as Json))
          .toList();

  Future<List<Announcement>> announcements() async =>
      ((await _api.get('/api/announcements'))['announcements'] as List)
          .map((e) => Announcement.fromJson(e as Json))
          .toList();

  Future<List<Person>> directory() async =>
      ((await _api.get('/api/directory'))['people'] as List)
          .map((e) => Person.fromJson(e as Json))
          .toList();

  // ---- Admin ----------------------------------------------------------------
  Future<AdminDashboard> adminDashboard() async =>
      AdminDashboard(await _api.get('/api/admin/dashboard'));

  Future<List<AppUser>> employees({String? status, String? q}) async =>
      ((await _api.get(
                '/api/admin/employees',
                query: {
                  'status': ?status,
                  if (q != null && q.isNotEmpty) 'q': q,
                },
              ))['employees']
              as List)
          .map((e) => AppUser.fromJson(e as Json))
          .toList();

  Future<AppUser> employee(String id) async => AppUser.fromJson(
    (await _api.get('/api/admin/employees/$id'))['employee'] as Json,
  );

  Future<AppUser> createEmployee(Json body) async => AppUser.fromJson(
    (await _api.post('/api/admin/employees', body))['employee'] as Json,
  );

  /// Wakes the server if it is asleep (free hosting); true once it answers.
  /// Waits until the server answers (a sleeping host can take a while) and
  /// returns its health report, or null if it never answered.
  Future<Json?> wakeServer() async {
    final deadline = DateTime.now().add(ApiConfig.wakeTimeout);
    while (DateTime.now().isBefore(deadline)) {
      final bytes = await _api.getBytes('/api/health');
      if (bytes != null) {
        try {
          return jsonDecode(utf8.decode(bytes)) as Json;
        } catch (_) {
          return const {};
        }
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return null;
  }

  // ---- Team chat ------------------------------------------------------------
  Future<List<ChatMessage>> chatMessages() async =>
      ((await _api.get('/api/chat'))['messages'] as List)
          .map((e) => ChatMessage(e as Json))
          .toList();

  Future<void> sendChat(String text) => _api.post('/api/chat', {'text': text});

  Future<void> deleteChat(String id) => _api.delete('/api/chat/$id');

  // ---- Profile photo ----------------------------------------------------------
  Future<Uint8List?> avatar(String userId) =>
      _api.getBytes('/api/avatars/$userId');

  /// Uploads a JPEG/PNG photo; returns the updated profile.
  Future<AppUser> uploadAvatar(Uint8List bytes) async => AppUser.fromJson(
    (await _api.put('/api/me/avatar', {'image': base64Encode(bytes)}))['user']
        as Json,
  );

  Future<AppUser> removeAvatar() async =>
      AppUser.fromJson((await _api.delete('/api/me/avatar'))['user'] as Json);

  // ---- Notifications --------------------------------------------------------
  Future<NotificationsPage> notifications() async =>
      NotificationsPage(await _api.get('/api/me/notifications'));

  /// Marks one notification read, or all of them.
  Future<NotificationsPage> markNotificationsRead([String? id]) async =>
      NotificationsPage(
        await _api.post('/api/me/notifications/read', {'id': ?id}),
      );

  Future<void> registerDevice(String token) =>
      _api.post('/api/me/devices', {'token': token, 'platform': 'android'});

  Future<void> removeDevice(String token) =>
      _api.post('/api/me/devices/remove', {'token': token});

  /// Sets the employee's real join date (allowed once).
  Future<AppUser> confirmJoinDate(String ymd) async => AppUser.fromJson(
    (await _api.post('/api/me/join-date', {'joinDate': ymd}))['user'] as Json,
  );

  // ---- Letters --------------------------------------------------------------
  Future<List<Letter>> myLetters() async =>
      ((await _api.get('/api/me/letters'))['letters'] as List)
          .map((e) => Letter(e as Json))
          .toList();

  /// Fills the letter form; the letter is issued straight away.
  Future<Letter> requestLetter({
    required String type,
    required String purpose,
    String addressedTo = '',
    String nic = '',
    String address = '',
  }) async => Letter(
    (await _api.post('/api/me/letters', {
          'type': type,
          'purpose': purpose,
          'addressedTo': addressedTo,
          'nic': nic,
          'address': address,
        }))['letter']
        as Json,
  );

  Future<List<Letter>> allLetters() async =>
      ((await _api.get('/api/admin/letters'))['letters'] as List)
          .map((e) => Letter(e as Json))
          .toList();

  Future<AppUser> updateEmployee(String id, Json patch) async =>
      AppUser.fromJson(
        (await _api.patch('/api/admin/employees/$id', patch))['employee']
            as Json,
      );

  Future<void> resetPassword(String id, String password) => _api.post(
    '/api/admin/employees/$id/reset-password',
    {'password': password},
  );

  Future<MonthAttendance> employeeAttendance(String id, String month) async =>
      MonthAttendance.fromJson(
        await _api.get(
          '/api/admin/employees/$id/attendance',
          query: {'month': month},
        ),
      );

  Future<DayBoard> attendanceBoard(String date) async => DayBoard.fromJson(
    await _api.get('/api/admin/attendance', query: {'date': date}),
  );

  Future<AttendanceDay> setAttendance(
    String userId,
    String date, {
    String? checkIn,
    String? checkOut,
    String? note,
  }) async => AttendanceDay.fromJson(
    (await _api.put('/api/admin/attendance/$userId/$date', {
          'checkIn': checkIn,
          'checkOut': checkOut,
          'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
        }))['day']
        as Json,
  );

  Future<List<LeaveRequest>> leaveRequests({String? status}) async =>
      ((await _api.get(
                '/api/admin/leaves',
                query: {'status': ?status},
              ))['leaves']
              as List)
          .map((e) => LeaveRequest.fromJson(e as Json))
          .toList();

  Future<void> reviewLeave(String id, {required bool approve, String? note}) =>
      _api.post('/api/admin/leaves/$id/${approve ? 'approve' : 'reject'}', {
        'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
      });

  Future<PayrollRun> payroll(String month) async =>
      PayrollRun.fromJson(await _api.get('/api/admin/payroll/$month'));

  Future<PayrollRun> generatePayroll(String month) async => PayrollRun.fromJson(
    await _api.post('/api/admin/payroll/$month/generate'),
  );

  Future<PayrollRun> publishPayroll(String month) async =>
      PayrollRun.fromJson(await _api.post('/api/admin/payroll/$month/publish'));

  Future<Payslip> adjustPayslip(
    String month,
    String userId, {
    required double bonus,
    required double otherDeduction,
    String? note,
  }) async => Payslip(
    (await _api.patch('/api/admin/payroll/$month/$userId', {
          'bonus': bonus,
          'otherDeduction': otherDeduction,
          'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
        }))['payslip']
        as Json,
  );

  Future<void> addHoliday(String date, String name) =>
      _api.post('/api/admin/holidays', {'date': date, 'name': name});

  /// Adds every full moon (Poya) day of [year]; returns how many were new.
  Future<int> addFullMoons(int year) async =>
      ((await _api.post('/api/admin/holidays/full-moons', {
                'year': year,
              }))['added']
              as List)
          .length;

  /// Day-by-day attendance counts for a month (HR absence calendar).
  Future<List<TrendPoint>> attendanceMonth(String month) async =>
      ((await _api.get(
                '/api/admin/attendance/month',
                query: {'month': month},
              ))['days']
              as List)
          .map((e) => TrendPoint.fromJson(e as Json))
          .toList();

  Future<void> deleteHoliday(String date) =>
      _api.delete('/api/admin/holidays/$date');

  Future<void> addAnnouncement(String title, String body) =>
      _api.post('/api/admin/announcements', {'title': title, 'body': body});

  Future<void> deleteAnnouncement(String id) =>
      _api.delete('/api/admin/announcements/$id');

  Future<CompanySettings> saveSettings(CompanySettings s) async =>
      CompanySettings(
        (await _api.put('/api/admin/settings', s.toJson()))['settings'] as Json,
      );

  // ---- Online Work & Google Meet API --------------------------------------
  Future<EmployeeOnlineWorkToday> myOnlineWorkToday([String? date]) async {
    final q = date != null ? {'date': date} : null;
    return EmployeeOnlineWorkToday.fromJson(
      await _api.get('/api/me/online-work/today', query: q),
    );
  }

  Future<MeetingAttendance> submitMeetingAttendance({
    String? meetingId,
    String? meetingTitle,
    required String date,
    required String joinTime,
    required String screenshot,
    String? notes,
  }) async {
    final j = await _api.post('/api/me/online-work/meeting-attendance', {
      if (meetingId != null) 'meetingId': meetingId,
      if (meetingTitle != null) 'meetingTitle': meetingTitle,
      'date': date,
      'joinTime': joinTime,
      'screenshot': screenshot,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    return MeetingAttendance.fromJson(j['attendance'] as Json);
  }

  Future<MeetingAbsence> submitMeetingAbsence({
    String? meetingId,
    String? meetingTitle,
    required String date,
    required String reasonCategory,
    required String reasonDetail,
    String? proofAttachment,
  }) async {
    final j = await _api.post('/api/me/online-work/meeting-absence', {
      if (meetingId != null) 'meetingId': meetingId,
      if (meetingTitle != null) 'meetingTitle': meetingTitle,
      'date': date,
      'reasonCategory': reasonCategory,
      'reasonDetail': reasonDetail,
      if (proofAttachment != null) 'proofAttachment': proofAttachment,
    });
    return MeetingAbsence.fromJson(j['absence'] as Json);
  }

  Future<List<DailyWorkLog>> getMyWorkLogs([String? month]) async {
    final q = month != null ? {'month': month} : null;
    final j = await _api.get('/api/me/online-work/work-logs', query: q);
    return (j['workLogs'] as List)
        .map((e) => DailyWorkLog.fromJson(e as Json))
        .toList();
  }

  Future<DailyWorkLog?> getMyWorkLogForDate(String date) async {
    final j = await _api.get('/api/me/online-work/work-log/$date');
    if (j['workLog'] == null) return null;
    return DailyWorkLog.fromJson(j['workLog'] as Json);
  }

  Future<DailyWorkLog> submitDailyWorkLog({
    required String date,
    required List<WorkTask> tasks,
    required String summary,
    String? deliverablesUrl,
    List<String>? screenshots,
    String? blockers,
    required double hoursWorked,
  }) async {
    final j = await _api.post('/api/me/online-work/work-log', {
      'date': date,
      'tasks': tasks.map((t) => t.toJson()).toList(),
      'summary': summary,
      if (deliverablesUrl != null && deliverablesUrl.isNotEmpty)
        'deliverablesUrl': deliverablesUrl,
      if (screenshots != null) 'screenshots': screenshots,
      if (blockers != null && blockers.isNotEmpty) 'blockers': blockers,
      'hoursWorked': hoursWorked,
    });
    return DailyWorkLog.fromJson(j['workLog'] as Json);
  }

  // Admin Online Work API
  Future<AdminOnlineOverview> getAdminOnlineOverview([String? date]) async {
    final q = date != null ? {'date': date} : null;
    return AdminOnlineOverview.fromJson(
      await _api.get('/api/admin/online-work/overview', query: q),
    );
  }

  Future<List<GoogleMeeting>> getAdminMeetings() async {
    final j = await _api.get('/api/admin/online-work/meetings');
    return (j['meetings'] as List)
        .map((e) => GoogleMeeting.fromJson(e as Json))
        .toList();
  }

  Future<GoogleMeeting> saveAdminMeeting(GoogleMeeting m) async {
    final j = await _api.post('/api/admin/online-work/meetings', m.toJson());
    return GoogleMeeting.fromJson(j['meeting'] as Json);
  }

  Future<void> deleteAdminMeeting(String id) =>
      _api.delete('/api/admin/online-work/meetings/$id');

  Future<MeetingAttendance> verifyMeetingAttendance(
    String id, {
    required String status,
    String? adminFeedback,
  }) async {
    final j = await _api.post('/api/admin/online-work/attendances/$id/verify', {
      'status': status,
      if (adminFeedback != null) 'adminFeedback': adminFeedback,
    });
    return MeetingAttendance.fromJson(j['attendance'] as Json);
  }

  Future<MeetingAbsence> reviewMeetingAbsence(
    String id, {
    required String status,
    String? adminNote,
  }) async {
    final j = await _api.post('/api/admin/online-work/absences/$id/review', {
      'status': status,
      if (adminNote != null) 'adminNote': adminNote,
    });
    return MeetingAbsence.fromJson(j['absence'] as Json);
  }

  Future<DailyWorkLog> verifyDailyWorkLog(
    String id, {
    required String status,
    String? adminFeedback,
  }) async {
    final j = await _api.post('/api/admin/online-work/work-logs/$id/verify', {
      'status': status,
      if (adminFeedback != null) 'adminFeedback': adminFeedback,
    });
    return DailyWorkLog.fromJson(j['workLog'] as Json);
  }
}
