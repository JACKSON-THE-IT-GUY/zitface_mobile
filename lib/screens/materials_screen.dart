import 'package:flutter/material.dart';
import 'dart:async';
import '../theme/app_theme.dart';
import '../widget/glass_card.dart';
import '../services/zitface_backend.dart';

class _CbuSchool {
  final String name;
  final String abbreviation;
  final IconData icon;

  const _CbuSchool({
    required this.name,
    required this.abbreviation,
    required this.icon,
  });
}

class MaterialsScreen extends StatefulWidget {
  const MaterialsScreen({super.key});

  @override
  State<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends State<MaterialsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _mySchool = '';
  String _myProgram = '';
  int? _myAcademicYear;

  static const List<_CbuSchool> _schools = [
    _CbuSchool(
      name: 'School of Business',
      abbreviation: 'SOB',
      icon: Icons.business_center_outlined,
    ),
    _CbuSchool(
      name: 'School of Built Environment',
      abbreviation: 'SOBE',
      icon: Icons.architecture_outlined,
    ),
    _CbuSchool(
      name: 'School of Engineering',
      abbreviation: 'SOE',
      icon: Icons.engineering_outlined,
    ),
    _CbuSchool(
      name: 'School of Humanities and Social Sciences',
      abbreviation: 'SHSS',
      icon: Icons.public_outlined,
    ),
    _CbuSchool(
      name: 'School of Information and Communication Technology',
      abbreviation: 'SICT',
      icon: Icons.computer_outlined,
    ),
    _CbuSchool(
      name: 'School of Mathematics and Natural Sciences',
      abbreviation: 'SMNS',
      icon: Icons.science_outlined,
    ),
    _CbuSchool(
      name: 'School of Mines and Mineral Sciences',
      abbreviation: 'SMMS',
      icon: Icons.landscape_outlined,
    ),
    _CbuSchool(
      name: 'School of Natural Resources',
      abbreviation: 'SNR',
      icon: Icons.eco_outlined,
    ),
    _CbuSchool(
      name: 'School of Medicine',
      abbreviation: 'SOM',
      icon: Icons.medical_services_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (ZitfaceBackend.isConfigured) {
      unawaited(_loadAcademicContext());
    }
  }

  Future<void> _loadAcademicContext() async {
    try {
      final context = await ZitfaceBackend.loadMyAcademicContext();
      if (!mounted || context == null) return;
      setState(() {
        _mySchool = context['school'] as String? ?? '';
        _myProgram = context['program'] as String? ?? '';
        _myAcademicYear = context['academic_year'] as int?;
      });
    } on Exception catch (error) {
      debugPrint('Could not personalize study materials: $error');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.toLowerCase();
    final schools = _schools.where((school) {
      final matchesQuery =
          school.name.toLowerCase().contains(query) ||
          school.abbreviation.toLowerCase().contains(query);
      if (!ZitfaceBackend.isConfigured || _mySchool.isEmpty) {
        return matchesQuery;
      }
      final normalizedSchool = _mySchool.toLowerCase();
      final belongsToSchool =
          school.name.toLowerCase() == normalizedSchool ||
          school.abbreviation.toLowerCase() == normalizedSchool;
      return matchesQuery && belongsToSchool;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Study Materials',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Find notes and resources by CBU school and program.',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.65),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _query = value.trim()),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search schools',
                        hintStyle: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        filled: true,
                        fillColor: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.07),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.08),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.08),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: AppColors.accent.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_mySchool.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'Your academic context: $_mySchool · $_myProgram'
                          '${_myAcademicYear == null ? '' : ' · Year $_myAcademicYear'}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      _mySchool.isEmpty ? 'ALL SCHOOLS' : 'YOUR SCHOOL',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.55),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (schools.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No schools match "$_query".',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildSchoolCard(schools[index]),
                    ),
                    childCount: schools.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSchoolCard(_CbuSchool school) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.04),
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                school.icon,
                color: Theme.of(context).colorScheme.onSurface,
                size: 21,
              ),
            ),
            title: Text(
              school.name,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${school.abbreviation} · Programs and materials',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
            iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
            collapsedIconColor: Theme.of(context).colorScheme.onSurfaceVariant,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 26,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Materials are being collected',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Program-specific notes, past papers, and study guides will appear here once added.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
