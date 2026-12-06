import 'package:flutter/material.dart';

class LegalInformationScreen extends StatelessWidget {
  const LegalInformationScreen({super.key});

  static const _effectiveDate = '6 December 2026';
  static const _contactEmail = 'jacksonnsongadevlog@gmail.com';

  Widget _section(BuildContext context, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            body,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy & Terms')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Text(
              'Jackframes Innovation operates ZITFACE for users in Zambia. '
              'These policies are effective $_effectiveDate. Questions, privacy '
              'requests, reports, and legal notices may be sent to '
              '$_contactEmail.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Text('Privacy Policy', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _section(
              context,
              '1. Information collected',
              'ZITFACE processes the information needed to provide the service: '
                  'account email and authentication records; display name, handle, '
                  'school, program, study year, interests, website, biography, '
                  'profile photo and privacy setting; posts, images, comments, '
                  'reactions, stories, story views and soundtrack rights '
                  'confirmation; friend and follow relationships; direct messages; '
                  'academic cohort and group membership; marketplace listings and '
                  'listing images. A student or staff identifier is stored separately '
                  'only when the membership workflow is used and is not shown on a '
                  'public profile.',
            ),
            _section(
              context,
              '2. How information is used',
              'Information is used to create and authenticate accounts; display '
                  'profiles and user content according to the selected audience; '
                  'operate feeds, stories, messaging, communities and marketplace '
                  'listings; provide notifications and account security features; '
                  'investigate abuse, technical faults and policy violations; comply '
                  'with legal obligations; and administer privacy and deletion '
                  'requests. ZITFACE does not sell personal information and does '
                  'not use behavioural advertising.',
            ),
            _section(
              context,
              '3. Legal basis and choices',
              'Depending on the activity, processing is based on performance of the '
                  'service contract, the user’s consent, legitimate interests in '
                  'security and service operation, and applicable legal obligations. '
                  'Where consent is used, it may be withdrawn by contacting '
                  '$_contactEmail. You can correct profile information, change '
                  'profile visibility, choose supported content audiences, delete '
                  'individual content, sign out other sessions, and schedule account '
                  'deletion.',
            ),
            _section(
              context,
              '4. Visibility and recipients',
              'Profile and content audience controls are enforced by database Row '
                  'Level Security rules. Other authenticated members can see a '
                  'public profile or public post. Friends can see friend-audience '
                  'content when the relationship is accepted. Direct messages are '
                  'limited to conversation members. A private profile limits new '
                  'discovery and public visibility. Do not post information that you '
                  'would not want the selected audience to retain or copy. Supabase '
                  'processes and hosts account, database and uploaded-file data. '
                  'Information may be disclosed to infrastructure providers acting '
                  'for Jackframes Innovation, or where disclosure is reasonably '
                  'required by law, to protect users, or to enforce these terms.',
            ),
            _section(
              context,
              '5. Retention and account deletion',
              'Active account and content records are retained while needed to '
                  'provide the service. Stories stop being visible after 24 hours '
                  'and are queued for removal by the retention process. When account '
                  'deletion is confirmed, the account is disabled and its profile '
                  'and content are hidden immediately. Permanent deletion is '
                  'scheduled after 30 days so an erroneous request can be reviewed. '
                  'During that period, recovery requests must be sent from the '
                  'account email to $_contactEmail. Permanent deletion removes the '
                  'authentication account, associated database records and files '
                  'owned under that account. Records may remain in protected '
                  'provider backups or where preservation is legally required, but '
                  'they are not restored to active service use.',
            ),
            _section(
              context,
              '6. Security and transfers',
              'ZITFACE uses authenticated access, private storage buckets, signed '
                  'media URLs, role-based database policies and password-confirmed '
                  'deletion. No online service can guarantee absolute security. '
                  'Users should use a unique strong password and promptly report an '
                  'exposed account. Supabase infrastructure may process information '
                  'outside Zambia; suitable provider and contractual protections '
                  'must be maintained for the configured hosting region.',
            ),
            _section(
              context,
              '7. Your privacy rights',
              'Subject to applicable law, you may request access, correction, '
                  'deletion, restriction or objection, withdraw consent for future '
                  'processing, and receive available information about processing '
                  'in a portable form. Send a request to $_contactEmail from the '
                  'email associated with the account. Identity may be verified '
                  'before a request is completed. You may also raise a concern '
                  'with the competent data-protection authority in Zambia.',
            ),
            _section(
              context,
              '8. Children and policy changes',
              'ZITFACE is for people aged 16 or older and is not directed to '
                  'children under 16. Material policy changes will be announced in '
                  'the service or through account contact details before they take '
                  'effect where reasonably practical. The effective date shown above '
                  'identifies the current version.',
            ),
            const Divider(height: 32),
            Text('Terms of Use', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _section(
              context,
              '1. Eligibility and account responsibility',
              'You must be at least 16, provide accurate information, use your own '
                  'account, and accept these policies. Keep login credentials '
                  'confidential and notify Jackframes Innovation promptly if the '
                  'account is compromised. The operator may require confirmation '
                  'or additional information when investigating misuse.',
            ),
            _section(
              context,
              '2. Acceptable use',
              'Do not impersonate another person; harass, threaten, exploit or '
                  'deceive anyone; publish private information without authority; '
                  'upload malware or unlawful content; evade technical controls; '
                  'send spam; interfere with the service; scrape data for abusive '
                  'purposes; promote illegal goods or conduct; or infringe copyright, '
                  'privacy, trademark or other rights. Soundtracks may be uploaded '
                  'only when you have the necessary rights and confirm that fact.',
            ),
            _section(
              context,
              '3. User content and permission to operate',
              'You retain ownership of content you submit. You grant Jackframes '
                  'Innovation a non-exclusive, worldwide, royalty-free permission '
                  'to host, reproduce, format and transmit that content only as '
                  'needed to provide, secure, troubleshoot and moderate ZITFACE for '
                  'the audience you select. This operational permission ends when '
                  'the content is deleted, except for protected backups, legal holds '
                  'and content reasonably needed to resolve an abuse investigation.',
            ),
            _section(
              context,
              '4. Marketplace and transactions',
              'Marketplace listings are communications between users. ZITFACE '
                  'does not process, guarantee, insure or mediate payments, delivery, '
                  'condition, identity or refunds. Users must inspect listings, '
                  'avoid risky advance payments, meet safely, and arrange any '
                  'transaction independently in accordance with the law.',
            ),
            _section(
              context,
              '5. Reports, enforcement and availability',
              'Use Report a Problem in the menu to submit harmful content, rights '
                  'claims, or account misuse. Include a member handle and sufficient '
                  'detail for investigation. You can also email $_contactEmail with '
                  'relevant links or screenshots. Members can block another member by '
                  'exact handle; this hides that member and their content and prevents '
                  'new direct conversation. Jackframes Innovation may remove content, '
                  'limit features, preserve evidence, or suspend or terminate an '
                  'account for policy, safety, security or legal reasons. ZITFACE is '
                  'provided on an available basis and features may change or be '
                  'interrupted. Nothing here excludes rights or liabilities that '
                  'cannot lawfully be excluded.',
            ),
            _section(
              context,
              '6. Governing terms and contact',
              'These policies are governed by the laws of Zambia, without excluding '
                  'mandatory protections available under another applicable law. '
                  'Before taking court action, contact $_contactEmail with a clear '
                  'description of the dispute so it can be reviewed in good faith. '
                  'Operators and users remain responsible for obligations imposed by '
                  'applicable law.',
            ),
            const Divider(height: 24),
            Text(
              'Operator: Jackframes Innovation\n'
              'Privacy, support and legal contact: $_contactEmail\n'
              'Initial launch market: Zambia\n'
              'Minimum age: 16',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: muted,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
