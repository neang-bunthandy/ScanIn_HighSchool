// Classes, students, teachers, and classroom roster API service for ScanIn High School.
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../models/class_model.dart';
import 'auth_service.dart';

class ClassService {
  static const List<String> presetClassrooms = [
    '10A',
    '10B',
    '10C',
    '11A',
    '11B',
    '11C',
    '12A',
    '12B',
    '12C',
  ];

  static const List<int> gradeLevels = [10, 11, 12];
  static const List<int> allSupportedGrades = [7, 8, 9, 10, 11, 12];

  static String gradeLevelLabel(int? level) {
    switch (level) {
      case 7:
        return 'ថ្នាក់ទី ៧';
      case 8:
        return 'ថ្នាក់ទី ៨';
      case 9:
        return 'ថ្នាក់ទី ៩';
      case 10:
        return 'ថ្នាក់ទី ១០';
      case 11:
        return 'ថ្នាក់ទី ១១';
      case 12:
        return 'ថ្នាក់ទី ១២';
      default:
        return 'មិនទាន់កំណត់ថ្នាក់';
    }
  }

  static const List<String> presetStatuses = [
    'active',
    'graduated',
    'inactive',
  ];

  static const List<String> presetShifts = [
    'morning',
    'afternoon',
    'full_day',
  ];

  static const List<String> presetStudyTracks = [
    'science',
    'social',
  ];

  static String? normalizeShift(String? raw) {
    if (raw == null) return null;
    final clean = raw.trim().toLowerCase();
    if (clean.isEmpty) return null;

    if (clean == 'full_day' ||
        clean == 'fullday' ||
        clean.contains('ពេញថ្ងៃ') ||
        clean.contains('full')) {
      return 'full_day';
    }
    if (clean == 'afternoon' ||
        clean.contains('afternoon') ||
        clean.contains('រសៀល')) {
      return 'afternoon';
    }
    if (clean == 'morning' ||
        clean.contains('morning') ||
        clean.contains('ព្រឹក')) {
      return 'morning';
    }
    return null;
  }

  static String shiftLabel(String? shift) {
    final norm = normalizeShift(shift);
    if (norm == 'morning') return 'វេនព្រឹក';
    if (norm == 'afternoon') return 'វេនរសៀល';
    if (norm == 'full_day') return 'ពេញថ្ងៃ';
    return 'មិនទាន់កំណត់វេន';
  }

  static String studyTrackLabel(String? track) {
    final clean = (track ?? '').trim().toLowerCase();
    if (clean == 'science' || clean.contains('វិទ្យាសាស្ត្រ')) {
      return 'វិទ្យាសាស្ត្រ';
    }
    if (clean == 'social' || clean.contains('សង្គម')) {
      return 'វិទ្យាសាស្ត្រសង្គម';
    }
    return 'ទូទៅ';
  }

  static String studentStatusLabel(String? status) {
    switch ((status ?? 'active').toLowerCase()) {
      case 'graduated':
        return 'បញ្ចប់ថ្នាក់ទី ១២';
      case 'inactive':
        return 'ឈប់រៀន / ផ្អាក';
      case 'active':
      default:
        return 'កំពុងរៀន';
    }
  }

  static List<String> buildAcademicYearOptions([Iterable<String> extra = const []]) {
    final nowYear = DateTime.now().year;
    final set = <String>{
      for (int y = nowYear - 2; y <= nowYear + 2; y++) '$y-${y + 1}',
      ...extra.map((e) => toArabicDigits(e).trim()).where((e) => e.isNotEmpty),
    };
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  static String toArabicDigits(String? raw) {
    if (raw == null) return '';
    const khmer = ['០', '១', '២', '៣', '៤', '៥', '៦', '៧', '៨', '៩'];
    var out = raw;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(khmer[i], '$i');
    }
    return out;
  }

  static String normalizeClassroom(String? raw) {
    if (raw == null) return '';
    return toArabicDigits(raw).trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
  }

  static List<String>? _cachedClassrooms;
  static List<ClassModel>? _cachedClasses;
  static List<Map<String, dynamic>>? _cachedLecturers;
  static List<Map<String, dynamic>>? _cachedStudents;

  static List<ClassModel>? get cachedClasses => _cachedClasses;
  static List<Map<String, dynamic>>? get cachedLecturers => _cachedLecturers;
  static List<Map<String, dynamic>>? get cachedStudents => _cachedStudents;

  static void clearCache() {
    _cachedClassrooms = null;
    _cachedClasses = null;
    _cachedLecturers = null;
    _cachedStudents = null;
  }

  static List<String> buildClassroomOptions([Iterable<String?> extra = const []]) {
    final set = <String>{...presetClassrooms};
    if (_cachedClassrooms != null) {
      for (final c in _cachedClassrooms!) {
        final norm = normalizeClassroom(c);
        if (norm.isNotEmpty) set.add(norm);
      }
    }
    for (final e in extra) {
      final norm = normalizeClassroom(e);
      if (norm.isNotEmpty) set.add(norm);
    }
    final list = set.toList()..sort();
    return list;
  }

  static Future<List<String>> fetchClassrooms() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return buildClassroomOptions();

      final response = await http.get(
        Uri.parse(ApiConfig.classroomsUrl),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true && data['data'] is List) {
          final list = (data['data'] as List).map((e) => e.toString()).toList();
          _cachedClassrooms = list;
          return buildClassroomOptions(list);
        }
      }
    } catch (_) {}
    return buildClassroomOptions();
  }

  static Future<List<ClassModel>> getStudentClasses({String? date}) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return [];

      final uri = Uri.parse(ApiConfig.classesUrl).replace(
        queryParameters: date != null && date.isNotEmpty ? {'date': date} : null,
      );

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List list = (data['data'] ?? data['classes'] ?? data) as List;
        final List<ClassModel> classes = [];
        for (var item in list) {
          classes.add(ClassModel.fromJson(item as Map<String, dynamic>));
        }
        _cachedClasses = classes;
        return classes;
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> toggleQr(int classId, bool activate, {String? qrToken}) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return false;

      final response = await http
          .post(
            Uri.parse(ApiConfig.classToggleQrUrl(classId)),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'is_qr_active': activate,
              if (qrToken != null) 'qr_token': qrToken,
            }),
          )
          .timeout(const Duration(seconds: 6));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getClassStudents(int classId) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return [];

      final response = await http.get(
        Uri.parse(ApiConfig.classStudentsUrl(classId)),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List list = (data['data'] ?? []) as List;
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<List<Map<String, dynamic>>> getLecturers() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return [];

      final response = await http.get(
        Uri.parse('${ApiConfig.lecturersUrl}?per_page=200'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List list = (data['data'] ?? []) as List;
        final result = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _cachedLecturers = result;
        return result;
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>?> getLecturersPaginated({
    int page = 1,
    int perPage = 30,
    String? search,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return null;

      final params = <String, String>{
        'page': '$page',
        'per_page': '$perPage',
      };
      if (search != null && search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }

      final response = await http.get(
        Uri.parse(ApiConfig.lecturersUrl).replace(queryParameters: params),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true) {
          return data as Map<String, dynamic>;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> createLecturer({
    required String name,
    String? latinName,
    required String email,
    required String password,
    String? staffId,
    String? classroom,
    String? phone,
  }) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.lecturersUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'name': name.trim(),
              if (latinName != null && latinName.trim().isNotEmpty)
                'latin_name': latinName.trim(),
              'email': email.trim(),
              'password': password,
              if (staffId != null && staffId.trim().isNotEmpty)
                'staff_id': staffId.trim(),
              if (classroom != null && classroom.trim().isNotEmpty)
                'classroom': classroom.trim(),
              if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': (response.statusCode == 200 || response.statusCode == 201) &&
            data['status'] == true,
        'message': (data['message'] ?? '').toString(),
        'data': data['data'],
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> updateLecturer({
    required int id,
    required String name,
    String? latinName,
    required String email,
    String? password,
    String? staffId,
    String? classroom,
    String? phone,
  }) async {
    try {
      final token = await AuthService.getToken();
      final payload = <String, dynamic>{
        'name': name.trim(),
        'latin_name': latinName?.trim(),
        'email': email.trim(),
        'staff_id': staffId?.trim(),
        'classroom': classroom?.trim(),
        'phone': phone?.trim(),
      };
      if (password != null && password.trim().isNotEmpty) {
        payload['password'] = password;
      }

      final response = await http
          .put(
            Uri.parse(ApiConfig.lecturerDetailUrl(id)),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> deleteLecturer(int id) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .delete(
            Uri.parse(ApiConfig.lecturerDetailUrl(id)),
            headers: {
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<List<Map<String, dynamic>>> getStudents() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return [];

      final response = await http.get(
        Uri.parse('${ApiConfig.studentsUrl}?per_page=200'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List list = (data['data'] ?? []) as List;
        final result = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _cachedStudents = result;
        return result;
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>?> getStudentsPaginated({
    int page = 1,
    int perPage = 30,
    String? search,
    String? classroom,
    int? gradeLevel,
    String? shift,
    String? status,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return null;

      final params = <String, String>{
        'page': '$page',
        'per_page': '$perPage',
      };
      if (search != null && search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      if (classroom != null && classroom.trim().isNotEmpty) {
        params['classroom'] = classroom.trim();
      }
      if (gradeLevel != null) {
        params['grade_level'] = '$gradeLevel';
      }
      if (shift != null && shift.trim().isNotEmpty) {
        params['shift'] = shift.trim();
      }
      if (status != null && status.trim().isNotEmpty) {
        params['status'] = status.trim();
      }

      final response = await http.get(
        Uri.parse(ApiConfig.studentsUrl).replace(queryParameters: params),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true) {
          return data as Map<String, dynamic>;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> createStudent({
    required String name,
    String? latinName,
    required String email,
    required String password,
    required String studentCode,
    String? gender,
    String? dateOfBirth,
    String? classroom,
    int? gradeLevel,
    String? studyTrack,
    String? shift,
    String status = 'active',
    String? phone,
    String? parentPhone,
  }) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.studentsUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'name': name.trim(),
              if (latinName != null && latinName.trim().isNotEmpty)
                'latin_name': latinName.trim(),
              'email': email.trim(),
              'password': password,
              'student_code': studentCode.trim(),
              if (gender != null && gender.trim().isNotEmpty) 'gender': gender.trim(),
              if (dateOfBirth != null && dateOfBirth.trim().isNotEmpty)
                'date_of_birth': dateOfBirth.trim(),
              if (classroom != null && classroom.trim().isNotEmpty)
                'classroom': normalizeClassroom(classroom),
              if (gradeLevel != null) 'grade_level': gradeLevel,
              if (studyTrack != null && studyTrack.trim().isNotEmpty)
                'study_track': studyTrack.trim(),
              if (shift != null && shift.trim().isNotEmpty) 'shift': shift.trim(),
              'status': status,
              if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
              if (parentPhone != null && parentPhone.trim().isNotEmpty)
                'parent_phone': parentPhone.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': (response.statusCode == 200 || response.statusCode == 201) &&
            data['status'] == true,
        'message': (data['message'] ?? '').toString(),
        'data': data['data'],
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> updateStudent({
    required int id,
    required String name,
    String? latinName,
    required String email,
    String? password,
    required String studentCode,
    String? gender,
    String? dateOfBirth,
    String? classroom,
    int? gradeLevel,
    String? studyTrack,
    String? shift,
    String? status,
    String? phone,
    String? parentPhone,
  }) async {
    try {
      final token = await AuthService.getToken();
      final payload = <String, dynamic>{
        'name': name.trim(),
        'latin_name': latinName?.trim(),
        'email': email.trim(),
        'student_code': studentCode.trim(),
        'gender': gender?.trim(),
        'date_of_birth': dateOfBirth?.trim(),
        'classroom': classroom != null ? normalizeClassroom(classroom) : null,
        'grade_level': gradeLevel,
        'study_track': studyTrack?.trim(),
        'shift': shift?.trim(),
        if (status != null) 'status': status,
        'phone': phone?.trim(),
        'parent_phone': parentPhone?.trim(),
      };
      if (password != null && password.trim().isNotEmpty) {
        payload['password'] = password;
      }

      final response = await http
          .put(
            Uri.parse(ApiConfig.studentDetailUrl(id)),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> importStudents(
      List<Map<String, dynamic>> studentsList) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.studentsImportUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'students': studentsList}),
          )
          .timeout(const Duration(seconds: 30));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
        'created': data['created'] ?? 0,
        'updated': data['updated'] ?? 0,
        'errors': data['errors'] ?? [],
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> deleteStudent(int id) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .delete(
            Uri.parse(ApiConfig.studentDetailUrl(id)),
            headers: {
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> resetStudentDevice(int id) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.resetStudentDeviceUrl(id)),
            headers: {
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> promoteStudents({
    int? fromGradeLevel,
    String? classroom,
  }) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.promoteStudentsUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              if (fromGradeLevel != null) 'from_grade_level': fromGradeLevel,
              if (classroom != null && classroom.trim().isNotEmpty)
                'classroom': normalizeClassroom(classroom),
            }),
          )
          .timeout(const Duration(seconds: 12));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
        'promoted_count': data['promoted_count'] ?? 0,
        'graduated_count': data['graduated_count'] ?? 0,
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> bulkUpdateStudentStatus({
    required List<int> studentIds,
    required String status,
  }) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.bulkStudentStatusUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'student_ids': studentIds,
              'status': status,
            }),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>?> getAdminStudentStats({
    String? classroom,
    int? gradeLevel,
    String? shift,
    String? status,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return null;

      final params = <String, String>{};
      if (classroom != null && classroom.trim().isNotEmpty) {
        params['classroom'] = classroom.trim();
      }
      if (gradeLevel != null) {
        params['grade_level'] = '$gradeLevel';
      }
      if (shift != null && shift.trim().isNotEmpty) {
        params['shift'] = shift.trim();
      }
      if (status != null && status.trim().isNotEmpty) {
        params['status'] = status.trim();
      }

      final response = await http.get(
        Uri.parse(ApiConfig.studentStatsUrl).replace(
          queryParameters: params.isEmpty ? null : params,
        ),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return data['data'] as Map<String, dynamic>;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> createClassAdmin({
    required int lecturerId,
    required String subjectName,
    required String subjectCode,
    String? classroom,
    int? gradeLevel,
    String? shift,
    required String room,
    required String dayOfWeek,
    required String time,
    String? classDate,
    String semester = 'ឆមាសទី ១',
    String academicYear = '2026-2027',
    int totalSessions = 30,
  }) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .post(
            Uri.parse(ApiConfig.classesUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'user_id': lecturerId,
              'subject_name': subjectName.trim(),
              'subject_code': subjectCode.trim(),
              if (classroom != null && classroom.trim().isNotEmpty)
                'classroom': normalizeClassroom(classroom),
              if (gradeLevel != null) 'grade_level': gradeLevel,
              if (shift != null && shift.trim().isNotEmpty) 'shift': shift.trim(),
              'room': room.trim(),
              'day_of_week': dayOfWeek.trim(),
              'time': time.trim(),
              if (classDate != null && classDate.trim().isNotEmpty)
                'class_date': classDate.trim(),
              'semester': semester.trim(),
              'academic_year': academicYear.trim(),
              'total_sessions': totalSessions,
            }),
          )
          .timeout(const Duration(seconds: 8));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> updateClassAdmin({
    required int id,
    required int lecturerId,
    required String subjectName,
    required String subjectCode,
    String? classroom,
    int? gradeLevel,
    String? shift,
    required String room,
    required String dayOfWeek,
    required String time,
    String? classDate,
    String semester = 'ឆមាសទី ១',
    String academicYear = '2026-2027',
    int totalSessions = 30,
    int? completedSessions,
  }) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .put(
            Uri.parse(ApiConfig.classDetailUrl(id)),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'user_id': lecturerId,
              'subject_name': subjectName.trim(),
              'subject_code': subjectCode.trim(),
              'classroom': classroom != null ? normalizeClassroom(classroom) : null,
              'grade_level': gradeLevel,
              'shift': shift?.trim(),
              'room': room.trim(),
              'day_of_week': dayOfWeek.trim(),
              'time': time.trim(),
              'class_date': classDate?.trim(),
              'semester': semester.trim(),
              'academic_year': academicYear.trim(),
              'total_sessions': totalSessions,
              if (completedSessions != null) 'completed_sessions': completedSessions,
            }),
          )
          .timeout(const Duration(seconds: 8));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteClassAdmin(int id) async {
    try {
      final token = await AuthService.getToken();
      final response = await http
          .delete(
            Uri.parse(ApiConfig.classDetailUrl(id)),
            headers: {
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 8));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
