// Live student GPS geofence status card and interactive campus map sheet.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../services/campus_setting_service.dart';
import '../services/location_service.dart';

class StudentCampusLocationCard extends StatefulWidget {
  const StudentCampusLocationCard({super.key});

  @override
  State<StudentCampusLocationCard> createState() => _StudentCampusLocationCardState();
}

class _StudentCampusLocationCardState extends State<StudentCampusLocationCard> {
  bool _loading = true;
  CampusSettingModel? _campus;
  GpsLocationResult? _gps;
  int? _distanceMeters;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    if (!mounted) return;
    setState(() => _loading = true);

    final results = await Future.wait([
      CampusSettingService.getSettings(),
      LocationService.getCurrentPosition(),
    ]);

    if (!mounted) return;
    final campus = results[0] as CampusSettingModel?;
    final gps = results[1] as GpsLocationResult;

    int? dist;
    if (campus != null && campus.hasCoordinates && gps.hasLocation) {
      dist = Geolocator.distanceBetween(
        campus.campusLat!,
        campus.campusLng!,
        gps.latitude!,
        gps.longitude!,
      ).round();
    }

    setState(() {
      _campus = campus;
      _gps = gps;
      _distanceMeters = dist;
      _loading = false;
    });
  }

  String _formatDistance(int meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} km';
    }
    return '$meters ${AppLanguage.tr('ម៉ែត្រ', 'm')}';
  }

  void _openMapSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CampusMapBottomSheet(
        initialCampus: _campus,
        initialGps: _gps,
        initialDistanceMeters: _distanceMeters,
        onLocationUpdated: (campus, gps, dist) {
          if (!mounted) return;
          setState(() {
            _campus = campus;
            _gps = gps;
            _distanceMeters = dist;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : AppColors.border;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final campus = _campus;
    final gps = _gps;
    final hasCampusCoords = campus != null && campus.hasCoordinates;
    final hasGps = gps != null && gps.hasLocation;
    final isMocked = gps?.isMocked == true;

    IconData statusIcon;
    Color statusColor;
    String statusTitle;
    String? statusSubtitle;

    if (_loading) {
      statusIcon = Icons.my_location_rounded;
      statusColor = AppColors.primary;
      statusTitle = AppLanguage.tr('កំពុងពិនិត្យទីតាំង GPS...', 'Checking GPS location...');
    } else if (isMocked) {
      statusIcon = Icons.cancel_rounded;
      statusColor = const Color(0xFFDC2626);
      statusTitle = AppLanguage.tr('រកឃើញ Fake GPS (មិនអនុញ្ញាត)', 'Fake GPS detected (Blocked)');
      statusSubtitle = AppLanguage.tr('សូមបិទកម្មវិធីបន្លំទីតាំងជាមុនសិន', 'Please disable mock location apps');
    } else if (!hasGps) {
      statusIcon = Icons.location_off_rounded;
      statusColor = const Color(0xFFD97706);
      statusTitle = AppLanguage.tr('មិនទាន់បើកទីតាំង GPS លើទូរស័ព្ទ', 'Device GPS is unavailable');
      statusSubtitle = gps?.errorMessage;
    } else if (!hasCampusCoords) {
      statusIcon = Icons.location_on_rounded;
      statusColor = AppColors.primary;
      statusTitle = AppLanguage.tr('ចាប់បានទីតាំងបច្ចុប្បន្នរបស់អ្នក', 'Your current location is ready');
      statusSubtitle = AppLanguage.tr(
        'សាលាមិនទាន់បានកំណត់រង្វង់ GPS នៅឡើយទេ',
        'Admin has not configured campus GPS coordinates yet',
      );
    } else {
      final dist = _distanceMeters ?? 0;
      final inside = dist <= campus.allowedRadiusMeters;
      if (inside) {
        statusIcon = Icons.check_circle_rounded;
        statusColor = const Color(0xFF16A34A);
        statusTitle = AppLanguage.tr('ស្ថិតក្នុងទីតាំងចុះវត្តមាន', 'Inside check-in zone');
      } else {
        statusIcon = Icons.cancel_rounded;
        statusColor = const Color(0xFFDC2626);
        statusTitle = AppLanguage.tr('មិនស្ថិតក្នុងទីតាំងចុះវត្តមាន', 'Outside check-in zone');
      }
      final enforceLabel = campus.enforceGps
          ? ''
          : AppLanguage.tr(' • មិនទាន់រឹតបន្តឹង GPS', ' • GPS not enforced');
      statusSubtitle = AppLanguage.tr(
        'ចម្ងាយ ${_formatDistance(dist)} ពី ${campus.campusName} (កាំអនុញ្ញាត ${campus.allowedRadiusMeters}m)$enforceLabel',
        '${_formatDistance(dist)} from ${campus.campusName} (Allowed ${campus.allowedRadiusMeters}m)$enforceLabel',
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary),
                      )
                    : Icon(statusIcon, color: statusColor, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _loading ? AppColors.textPrimary : statusColor,
                      ),
                    ),
                    if (statusSubtitle != null && statusSubtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        statusSubtitle,
                        style: TextStyle(fontSize: 12, color: subTextCol),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: _loading ? null : _refreshStatus,
                tooltip: AppLanguage.tr('ពិនិត្យទីតាំងម្ដងទៀត', 'Refresh GPS'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(Icons.refresh_rounded, size: 19, color: subTextCol),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openMapSheet,
            icon: const Icon(Icons.map_rounded, size: 18),
            label: Text(
              AppLanguage.tr('មើលទីតាំង', 'View Location'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF14532D),
              side: const BorderSide(color: Color(0xFF14532D), width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CampusMapBottomSheet extends StatefulWidget {
  final CampusSettingModel? initialCampus;
  final GpsLocationResult? initialGps;
  final int? initialDistanceMeters;
  final void Function(CampusSettingModel?, GpsLocationResult, int?) onLocationUpdated;

  const _CampusMapBottomSheet({
    required this.initialCampus,
    required this.initialGps,
    required this.initialDistanceMeters,
    required this.onLocationUpdated,
  });

  @override
  State<_CampusMapBottomSheet> createState() => _CampusMapBottomSheetState();
}

class _CampusMapBottomSheetState extends State<_CampusMapBottomSheet> {
  final MapController _mapController = MapController();
  CampusSettingModel? _campus;
  GpsLocationResult? _gps;
  int? _distanceMeters;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _campus = widget.initialCampus;
    _gps = widget.initialGps;
    _distanceMeters = widget.initialDistanceMeters;
    if (_gps == null || !_gps!.hasLocation || _campus == null) {
      _reloadAll();
    }
  }

  double _zoomForRadius(int radiusMeters) {
    if (radiusMeters <= 100) return 17.5;
    if (radiusMeters <= 250) return 16.5;
    if (radiusMeters <= 500) return 15.6;
    if (radiusMeters <= 1200) return 14.5;
    return 13.5;
  }

  Future<void> _reloadAll() async {
    setState(() => _refreshing = true);
    final results = await Future.wait([
      CampusSettingService.getSettings(),
      LocationService.getCurrentPosition(),
    ]);
    if (!mounted) return;

    final campus = results[0] as CampusSettingModel?;
    final gps = results[1] as GpsLocationResult;
    int? dist;
    if (campus != null && campus.hasCoordinates && gps.hasLocation) {
      dist = Geolocator.distanceBetween(
        campus.campusLat!,
        campus.campusLng!,
        gps.latitude!,
        gps.longitude!,
      ).round();
    }

    setState(() {
      _campus = campus;
      _gps = gps;
      _distanceMeters = dist;
      _refreshing = false;
    });
    widget.onLocationUpdated(campus, gps, dist);

    if (gps.hasLocation) {
      _mapController.move(
        LatLng(gps.latitude!, gps.longitude!),
        _zoomForRadius(campus?.allowedRadiusMeters ?? 150),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final campus = _campus;
    final gps = _gps;
    final hasCampus = campus != null && campus.hasCoordinates;
    final hasStudent = gps != null && gps.hasLocation;

    final LatLng? campusPoint = hasCampus ? LatLng(campus.campusLat!, campus.campusLng!) : null;
    final LatLng? studentPoint = hasStudent ? LatLng(gps.latitude!, gps.longitude!) : null;

    // Default fallback center (Cambodia) only when neither campus nor device GPS is available yet
    final LatLng initialCenter = studentPoint ?? campusPoint ?? const LatLng(11.5564, 104.9282);
    final double initialZoom = _zoomForRadius(campus?.allowedRadiusMeters ?? 150);

    final bool isInside = hasCampus &&
        hasStudent &&
        gps.isMocked != true &&
        (_distanceMeters ?? 999999) <= campus.allowedRadiusMeters;

    return Container(
      height: MediaQuery.of(context).size.height * 0.74,
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 10),
            child: Row(
              children: [
                Icon(
                  hasCampus
                      ? (isInside ? Icons.check_circle_rounded : Icons.cancel_rounded)
                      : Icons.map_rounded,
                  color: hasCampus
                      ? (isInside ? const Color(0xFF16A34A) : const Color(0xFFDC2626))
                      : AppColors.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        campus?.campusName ?? AppLanguage.tr('ផែនទីទីតាំងវត្តមាន', 'Attendance Location Map'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: textCol),
                      ),
                      Text(
                        hasCampus && _distanceMeters != null
                            ? AppLanguage.tr(
                                isInside
                                    ? 'នៅក្នុងរង្វង់សាលា • ចម្ងាយ $_distanceMeters m / ${campus.allowedRadiusMeters} m'
                                    : 'នៅក្រៅរង្វង់សាលា • ចម្ងាយ $_distanceMeters m (អនុញ្ញាត ${campus.allowedRadiusMeters} m)',
                                isInside
                                    ? 'Inside zone • $_distanceMeters m / ${campus.allowedRadiusMeters} m'
                                    : 'Outside zone • $_distanceMeters m (Allowed ${campus.allowedRadiusMeters} m)',
                              )
                            : AppLanguage.tr(
                                'បៃតង = រង្វង់អនុញ្ញាតឱ្យចុះវត្តមានរបស់សាលា',
                                'Green circle = Allowed campus check-in zone',
                              ),
                        style: TextStyle(fontSize: 12, color: subTextCol),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: subTextCol),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: initialCenter,
                      initialZoom: initialZoom,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.scanin.app',
                      ),
                      if (campusPoint != null)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: campusPoint,
                              radius: campus!.allowedRadiusMeters.toDouble(),
                              useRadiusInMeter: true,
                              color: const Color(0xFF22C55E).withValues(alpha: 0.28),
                              borderColor: const Color(0xFF16A34A),
                              borderStrokeWidth: 2.2,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          if (campusPoint != null)
                            Marker(
                              point: campusPoint,
                              width: 150,
                              height: 64,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF14532D),
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.2),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      campus!.campusName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF16A34A),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                    child: const Icon(Icons.school_rounded, size: 15, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          if (studentPoint != null)
                            Marker(
                              point: studentPoint,
                              width: 110,
                              height: 62,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isInside || !hasCampus
                                          ? const Color(0xFF2563EB)
                                          : const Color(0xFFDC2626),
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.2),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      AppLanguage.tr('ទីតាំងខ្ញុំ', 'You'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: (isInside || !hasCampus
                                              ? const Color(0xFF2563EB)
                                              : const Color(0xFFDC2626))
                                          .withValues(alpha: 0.25),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: isInside || !hasCampus
                                              ? const Color(0xFF2563EB)
                                              : const Color(0xFFDC2626),
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2.2),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    right: 14,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (campusPoint != null) ...[
                          FloatingActionButton.extended(
                            heroTag: 'btn_focus_campus',
                            onPressed: () {
                              _mapController.move(
                                campusPoint,
                                _zoomForRadius(campus!.allowedRadiusMeters),
                              );
                            },
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF14532D),
                            elevation: 3,
                            icon: const Icon(Icons.school_rounded, size: 18),
                            label: Text(
                              AppLanguage.tr('រង្វង់សាលា', 'Campus Zone'),
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        FloatingActionButton.extended(
                          heroTag: 'btn_focus_student',
                          onPressed: _refreshing
                              ? null
                              : () {
                                  if (studentPoint != null) {
                                    _mapController.move(studentPoint, initialZoom);
                                  }
                                  _reloadAll();
                                },
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 3,
                          icon: _refreshing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.my_location_rounded, size: 18),
                          label: Text(
                            AppLanguage.tr('ទីតាំងខ្ញុំ', 'My Location'),
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
