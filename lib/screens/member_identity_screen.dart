import 'package:flutter/material.dart';
import '../services/cbu_identity_validation.dart';
import '../services/zitface_backend.dart';
import '../widget/auth_widgets.dart';
import 'main_shell_screen.dart';

class AcademicContext {
  const AcademicContext({
    required this.status,
    required this.memberType,
    required this.school,
    required this.program,
    required this.academicYear,
  });

  factory AcademicContext.fromJson(Map<String, dynamic>? json) {
    return AcademicContext(
      status: json?['status'] as String?,
      memberType: json?['member_type'] as String?,
      school: json?['school'] as String? ?? '',
      program: json?['program'] as String? ?? '',
      academicYear: json?['academic_year'] as int?,
    );
  }

  final String? status;
  final String? memberType;
  final String school;
  final String program;
  final int? academicYear;
}

class MemberIdentityGate extends StatefulWidget {
  const MemberIdentityGate({super.key});

  @override
  State<MemberIdentityGate> createState() => _MemberIdentityGateState();
}

class _MemberIdentityGateState extends State<MemberIdentityGate> {
  late Future<AcademicContext> _academicContext;

  @override
  void initState() {
    super.initState();
    _academicContext = _loadAcademicContext();
  }

  Future<AcademicContext> _loadAcademicContext() async {
    final result = await ZitfaceBackend.client.rpc('get_my_academic_context');
    return AcademicContext.fromJson(result as Map<String, dynamic>?);
  }

  void _retry() {
    setState(() => _academicContext = _loadAcademicContext());
  }

  void _onApplicationSubmitted(String _) {
    setState(() => _academicContext = _loadAcademicContext());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AcademicContext>(
      future: _academicContext,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not check your account setup.'),
                    const SizedBox(height: 12),
                    TextButton(onPressed: _retry, child: const Text('Retry')),
                  ],
                ),
              ),
            ),
          );
        }
        final context = snapshot.data!;
        final studentSetupComplete =
            context.memberType != 'student' ||
            (context.school.isNotEmpty &&
                context.program.isNotEmpty &&
                context.academicYear != null);
        if (context.status == 'approved' && studentSetupComplete) {
          return const MainShellScreen();
        }
        if (context.status == 'pending') {
          return MemberApplicationPendingScreen(onCheck: _retry);
        }
        return MemberApplicationScreen(
          isRejected: context.status == 'rejected',
          onSubmitted: _onApplicationSubmitted,
        );
      },
    );
  }
}

class MemberApplicationScreen extends StatefulWidget {
  const MemberApplicationScreen({
    super.key,
    required this.isRejected,
    required this.onSubmitted,
  });

  final bool isRejected;
  final ValueChanged<String> onSubmitted;

  @override
  State<MemberApplicationScreen> createState() =>
      _MemberApplicationScreenState();
}

class _MemberApplicationScreenState extends State<MemberApplicationScreen> {
  final _memberNumberController = TextEditingController();
  final _schoolController = TextEditingController();
  final _programController = TextEditingController();
  String? _memberType = 'student';
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _memberNumberController.dispose();
    _schoolController.dispose();
    _programController.dispose();
    super.dispose();
  }

  Future<void> _submitApplication() async {
    final memberNumber = _memberNumberController.text.trim();
    if (_memberType == null) {
      setState(() => _errorMessage = 'Choose your university role.');
      return;
    }
    if (memberNumber.isEmpty) {
      setState(() => _errorMessage = 'Enter your university ID number.');
      return;
    }
    if (_memberType == 'student' &&
        (_schoolController.text.trim().isEmpty ||
            _programController.text.trim().isEmpty)) {
      setState(() => _errorMessage = 'Enter your CBU school and program.');
      return;
    }
    if (_memberType == 'student' && !isValidCbuStudentSin(memberNumber)) {
      setState(
        () => _errorMessage =
          'Student SIN must be 8 digits, with a year prefix from 19 to 27.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final result = _memberType == 'student'
          ? await ZitfaceBackend.client.rpc(
              'complete_my_student_onboarding',
              params: {
                'p_member_number': memberNumber,
                'p_school': _schoolController.text.trim(),
                'p_program': _programController.text.trim(),
              },
            )
          : await ZitfaceBackend.client.rpc(
              'submit_my_membership_application',
              params: {
                'p_member_type': _memberType!,
                'p_member_number': memberNumber,
              },
            );
      final status = result is Map ? result['status'] : result;
      if (mounted) widget.onSubmitted(status as String);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not submit your application: $error');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStudent = _memberType == 'student';

    return Scaffold(
      body: AuthBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: AuthContentWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                const ZitFaceLogo(),
                AuthCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.isRejected
                            ? 'Update your application'
                            : 'CBU membership',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _memberType == 'student'
                          ? 'Enter your CBU student ID. It must be 8 digits, '
                            'starting with a year from 19 to 27. A matching '
                            'format is approved automatically, but does not '
                            'verify enrollment with CBU.'
                          : _memberType == 'staff'
                          ? 'Enter your university staff number. An '
                            'administrator will review staff applications '
                            'before access is granted.'
                          : 'Choose Student or Lecturer / Staff to continue.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField<String>(
                        initialValue: _memberType,
                        decoration: const InputDecoration(
                          labelText: 'University role',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'student',
                            child: Text('Student'),
                          ),
                          DropdownMenuItem(
                            value: 'staff',
                            child: Text('Lecturer / Staff'),
                          ),
                        ],
                        onChanged: _isSubmitting
                            ? null
                            : (value) {
                                if (value != null) {
                                  setState(() => _memberType = value);
                                }
                              },
                      ),
                      const SizedBox(height: 14),
                      if (_memberType == 'student') ...[
                        AuthTextField(
                          hint: 'CBU school (for example SICT)',
                          controller: _schoolController,
                        ),
                        const SizedBox(height: 14),
                        AuthTextField(
                          hint: 'Program (for example Computer Science)',
                          controller: _programController,
                        ),
                        const SizedBox(height: 14),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _memberNumberController,
                          builder: (context, value, _) {
                            final year = cbuStudentAcademicYear(value.text);
                            return Text(
                              year == null
                                  ? 'Your year of study will be calculated from the SIN intake year.'
                                  : 'Student SIN detected: Year $year.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                      ],
                      AuthTextField(
                        hint: _memberType == 'student'
                            ? 'Copperbelt University SIN number'
                            : _memberType == 'staff'
                            ? 'University staff number'
                            : 'University ID number',
                        controller: _memberNumberController,
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      GradientAuthButton(
                        label: _isSubmitting
                            ? 'Submitting...'
                            : isStudent
                            ? 'Continue'
                            : 'Submit for review',
                        onTap: _isSubmitting ? () {} : _submitApplication,
                      ),
                    ],
                  ),
                ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MemberApplicationPendingScreen extends StatelessWidget {
  const MemberApplicationPendingScreen({
    super.key,
    required this.onCheck,
  });

  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuthBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AuthCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.hourglass_top_rounded,
                    size: 44,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Application pending',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your CBU membership details are waiting for an '
                    'administrator to review them. You can check again later.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextButton.icon(
                    onPressed: onCheck,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Check approval'),
                  ),
                  TextButton(
                    onPressed: () => ZitfaceBackend.client.auth.signOut(),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}