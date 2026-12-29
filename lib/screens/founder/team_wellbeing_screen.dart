import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/supabase_service.dart';

class TeamWellbeingScreen extends StatefulWidget {
  const TeamWellbeingScreen({super.key});

  @override
  State<TeamWellbeingScreen> createState() => _TeamWellbeingScreenState();
}

class _TeamWellbeingScreenState extends State<TeamWellbeingScreen> {
  bool _isLoading = true;
  String _moraleLabel = '—';
  String _moraleSub = 'No mood logs yet';
  int _kudosTotal = 0;
  int _kudosThisWeek = 0;
  String _burnoutLabel = '—';
  String _burnoutSub = 'Awaiting check-ins';
  String _reliabilityLabel = '—';
  String _totalHoursSub = '0m logged';
  List<Map<String, dynamic>> _dailyStressData = [];

  @override
  void initState() {
    super.initState();
    _loadRealWellbeingData();
  }

  Future<void> _loadRealWellbeingData() async {
    setState(() => _isLoading = true);
    try {
      final client = SupabaseService.instance.client;
      final teammates = await SupabaseService.instance.getCompanyTeammates();
      final userIds = teammates
          .map((e) => e['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7)).toIso8601String();

      List<dynamic> moodRows = [];
      if (userIds.isNotEmpty) {
        try {
          moodRows = await client
              .from('mochi_mood_logs')
              .select('score, created_at')
              .inFilter('user_id', userIds)
              .gte('created_at', weekAgo);
        } catch (_) {}
      }

      List<dynamic> nglRows = [];
      try {
        nglRows = await client
            .from('ngl_jar_messages')
            .select('created_at')
            .order('created_at', ascending: false);
      } catch (_) {}

      final sessionsMap =
          await SupabaseService.instance.getCompanyWorkSessionsByUser(userIds);

      // 1. Morale & Burnout using Exponential Moving Average (EMA, alpha=0.35)
      if (moodRows.isNotEmpty) {
        final sortedMoods = List<Map<String, dynamic>>.from(moodRows)
          ..sort((a, b) => (a['created_at']?.toString() ?? '')
              .compareTo(b['created_at']?.toString() ?? ''));
        const double alpha = 0.35;
        double emaScore =
            ((sortedMoods.first['score'] as num?)?.toDouble() ?? 5.0);
        for (int i = 1; i < sortedMoods.length; i++) {
          final s = ((sortedMoods[i]['score'] as num?)?.toDouble() ?? 5.0);
          emaScore = alpha * s + (1.0 - alpha) * emaScore;
        }
        final moralePct = ((emaScore / 10.0) * 100).round().clamp(0, 100);
        _moraleLabel = '$moralePct%';
        _moraleSub = 'EMA across ${moodRows.length} mood logs (7d)';
        if (emaScore >= 7.0) {
          _burnoutLabel = 'Low';
          _burnoutSub = 'Healthy team pace';
        } else if (emaScore >= 4.5) {
          _burnoutLabel = 'Moderate';
          _burnoutSub = 'Monitor workload';
        } else {
          _burnoutLabel = 'Elevated';
          _burnoutSub = 'Team needs support';
        }
      }

      // 2. Kudos from ngl_notes
      _kudosTotal = nglRows.length;
      final weekStart = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 6));
      _kudosThisWeek = nglRows.where((r) {
        final dt = DateTime.tryParse(r['created_at']?.toString() ?? '')?.toLocal();
        return dt != null && !dt.isBefore(weekStart);
      }).length;

      // 3. Shift reliability & total hours from real work_sessions
      int totalSessions = 0;
      int completedSessions = 0;
      int totalMinutes = 0;
      for (final list in sessionsMap.values) {
        for (final s in list) {
          totalSessions++;
          final rawIn = s['clock_in_time']?.toString();
          final rawOut = s['clock_out_time']?.toString();
          final cIn = rawIn != null ? DateTime.tryParse(rawIn)?.toLocal() : null;
          final cOut = rawOut != null ? DateTime.tryParse(rawOut)?.toLocal() : null;
          if (cIn != null && cOut != null && cOut.isAfter(cIn)) {
            completedSessions++;
            totalMinutes += cOut.difference(cIn).inMinutes;
          }
        }
      }
      if (totalSessions > 0) {
        final rel = (completedSessions / totalSessions) * 100.0;
        _reliabilityLabel = '${rel.toStringAsFixed(1)}%';
        final hrs = totalMinutes ~/ 60;
        final mins = totalMinutes % 60;
        _totalHoursSub = hrs > 0 ? '${hrs}h ${mins}m logged' : '${mins}m logged';
      }

      // 4. Last 5 days daily breakdown
      const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final List<Map<String, dynamic>> daily = [];
      for (int offset = 4; offset >= 0; offset--) {
        final day = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: offset));
        final nextDay = day.add(const Duration(days: 1));

        final dayMoods = moodRows.where((r) {
          final dt =
              DateTime.tryParse(r['created_at']?.toString() ?? '')?.toLocal();
          return dt != null && !dt.isBefore(day) && dt.isBefore(nextDay);
        }).toList();

        int stressPct = 0;
        if (dayMoods.isNotEmpty) {
          double avg = 0;
          for (final m in dayMoods) {
            avg += ((m['score'] as num?)?.toDouble() ?? 5.0);
          }
          avg /= dayMoods.length;
          stressPct = ((10.0 - avg) * 10).round().clamp(0, 100);
        }

        final dayKudos = nglRows.where((r) {
          final dt =
              DateTime.tryParse(r['created_at']?.toString() ?? '')?.toLocal();
          return dt != null && !dt.isBefore(day) && dt.isBefore(nextDay);
        }).length;

        daily.add({
          'day': dayNames[day.weekday - 1],
          'stress': stressPct,
          'kudos': dayKudos,
        });
      }
      _dailyStressData = daily;
    } catch (e) {
      debugPrint('Error loading real wellbeing data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> dailyStressData = _dailyStressData;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Color(0xFF171B2B), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Team Wellbeing Analytics',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF171B2B),
          ),
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Anonymized Privacy Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EB),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFFD6C7)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined,
                      color: Color(0xFFAB3500), size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'All metrics are 100% anonymized to protect individual employee privacy.',
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFAB3500),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Top Metrics Grid
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    title: 'Team Morale',
                    value: _isLoading ? '...' : _moraleLabel,
                    change: _moraleSub,
                    icon: Icons.sentiment_very_satisfied_rounded,
                    color: const Color(0xFF006C53),
                    bgColor: const Color(0xFFEBF7F5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricTile(
                    title: 'Kudos Sent',
                    value: _isLoading ? '...' : '$_kudosTotal',
                    change: '$_kudosThisWeek notes this week',
                    icon: Icons.favorite_rounded,
                    color: const Color(0xFFAB3500),
                    bgColor: const Color(0xFFFFF0EB),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    title: 'Burnout Index',
                    value: _isLoading ? '...' : _burnoutLabel,
                    change: _burnoutSub,
                    icon: Icons.health_and_safety_rounded,
                    color: const Color(0xFF00AE88),
                    bgColor: const Color(0xFFEBF7F5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricTile(
                    title: 'Shift Reliability',
                    value: _isLoading ? '...' : _reliabilityLabel,
                    change: _totalHoursSub,
                    icon: Icons.access_time_rounded,
                    color: const Color(0xFF95416C),
                    bgColor: const Color(0xFFF3F2FF),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Stress & Appreciation Weekly Velocity Chart
            Text(
              'Weekly Stress Index vs Kudos Velocity',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF171B2B),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE4E7FE)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(
                              color: Color(0xFFAB3500),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Stress Level (%)',
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 12,
                              color: const Color(0xFF594139),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(
                              color: Color(0xFF006C53),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Kudos Volume',
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 12,
                              color: const Color(0xFF594139),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ...dailyStressData.map((d) {
                    final stress = d['stress'] as int;
                    final kudos = d['kudos'] as int;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                d['day'] as String,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF171B2B),
                                ),
                              ),
                              Text(
                                'Stress: $stress% • $kudos Kudos',
                                style: GoogleFonts.beVietnamPro(
                                  fontSize: 11.5,
                                  color: const Color(0xFF594139),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Stack(
                            children: [
                              Container(
                                height: 8,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3F2FF),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: stress / 100,
                                child: Container(
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFAB3500),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Appreciation Category Breakdown Card
            Text(
              'Appreciation Categories Distribution',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF171B2B),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE4E7FE)),
              ),
              child: Column(
                children: [
                  _buildCategoryProgressTile(
                    label: 'Teamwork & Support',
                    count: '42 Notes (38%)',
                    percentage: 0.38,
                    color: const Color(0xFFAB3500),
                  ),
                  const SizedBox(height: 14),
                  _buildCategoryProgressTile(
                    label: 'Kindness & Empathy',
                    count: '31 Notes (28%)',
                    percentage: 0.28,
                    color: const Color(0xFF95416C),
                  ),
                  const SizedBox(height: 14),
                  _buildCategoryProgressTile(
                    label: 'Excellence & Growth',
                    count: '24 Notes (22%)',
                    percentage: 0.22,
                    color: const Color(0xFF006C53),
                  ),
                  const SizedBox(height: 14),
                  _buildCategoryProgressTile(
                    label: 'Innovation & Problem Solving',
                    count: '13 Notes (12%)',
                    percentage: 0.12,
                    color: const Color(0xFFFF9F1C),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    required String change,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE4E7FE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF171B2B),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF171B2B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            change,
            style: GoogleFonts.beVietnamPro(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryProgressTile({
    required String label,
    required String count,
    required double percentage,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF171B2B),
              ),
            ),
            Text(
              count,
              style: GoogleFonts.beVietnamPro(
                fontSize: 12,
                color: const Color(0xFF594139),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: percentage,
          backgroundColor: const Color(0xFFF3F2FF),
          color: color,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }
}
