import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/links.dart';
import '../../core/theme.dart';
import '../../models/event.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'event_details_screen.dart';

/// The website's speaker profile (`/speaker/:id`): photo, role, links, bio,
/// expertise, the sessions at the event we came from, and past and upcoming
/// appearances. The speaker comes from the event's speaker list.
class SpeakerProfileScreen extends ConsumerWidget {
  const SpeakerProfileScreen({super.key, required this.eventId, required this.speakerId});
  final String eventId;
  final String speakerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(eventProvider(eventId));
    return Scaffold(
      appBar: AppBar(),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(eventProvider(eventId))),
        data: (event) {
          final speaker = event.speakers.where((x) => x.id == speakerId).firstOrNull;
          if (speaker == null) return MessageView(icon: Icons.person_off_outlined, title: s.t('speakerNotFound'), body: '');
          return _Body(event: event, speaker: speaker);
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.event, required this.speaker});
  final EventItem event;
  final Speaker speaker;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final bare = speaker.name.toLowerCase().replaceAll('eng. ', '').replaceAll('dr. ', '');
    final sessions = event.agenda.where((a) => a.speaker != null && a.speaker!.toLowerCase().contains(bare)).toList();
    final role = speaker.localRole(lang);
    final bio = speaker.localBio(lang);
    final links = <(IconData, String)>[
      if (speaker.linkedinUrl != null) (Icons.business_center_outlined, speaker.linkedinUrl!),
      if (speaker.twitterUrl != null) (Icons.alternate_email, speaker.twitterUrl!),
      if (speaker.website != null) (Icons.language, speaker.website!),
      if (speaker.email != null) (Icons.mail_outline, speaker.email!),
    ];

    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: Text(s.t('backToEventN', {'title': event.localTitle(lang)}), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          SpeakerAvatar(speaker: speaker, radius: 48),
          const SizedBox(height: 12),
          StatusChip(s.t('verifiedSpeaker'), tone: Tone.success, dot: true),
          const SizedBox(height: 10),
          Text(speaker.localName(lang), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          if (role != null || speaker.localCompany(lang) != null) ...[
            const SizedBox(height: 4),
            Text([role, speaker.localCompany(lang)].whereType<String>().join(' · '), textAlign: TextAlign.center, style: TextStyle(color: c.muted, height: 1.4)),
          ],
          if (links.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              for (final (icon, url) in links)
                IconButton.outlined(
                  tooltip: url,
                  icon: Icon(icon, size: 20),
                  onPressed: () => openLink(context, url),
                ),
            ]),
          ],
        ]),
      ),
      if (bio != null) ...[
        const SizedBox(height: 20),
        _Heading(Icons.emoji_events_outlined, s.t('aboutSpeaker')),
        const SizedBox(height: 8),
        Text(bio, style: TextStyle(color: c.body, height: 1.6)),
      ],
      if (speaker.expertise.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(s.t('expertiseAreas').toUpperCase(), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final tag in speaker.expertise) StatusChip(tag, tone: Tone.info)]),
      ],
      const SizedBox(height: 22),
      _Heading(Icons.mic_none, s.t('sessionsAtEvent')),
      const SizedBox(height: 8),
      StatusChip(event.localTitle(lang), tone: Tone.info),
      const SizedBox(height: 10),
      if (sessions.isNotEmpty)
        for (final a in sessions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (a.time != null || a.startsAt != null) Text(a.time ?? DateFormat.Hm().format(a.startsAt!), style: AppTheme.mono(size: 12, color: c.primaryDark)),
                  if (a.room != null) ...[const SizedBox(width: 8), Flexible(child: StatusChip(a.room!))],
                ]),
                const SizedBox(height: 6),
                Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          )
      else
        AppCard(child: Text(s.t('keynotePanel'), style: TextStyle(color: c.body))),
      const SizedBox(height: 8),
      AppButton(label: s.t('viewEvent'), variant: AppButtonVariant.outline, expand: true, onPressed: () => context.pop()),
      const SizedBox(height: 22),
      _Heading(Icons.layers_outlined, s.t('pastSpeaking')),
      const SizedBox(height: 10),
      if (speaker.pastEvents.isEmpty)
        Text(s.t('noAppearances'), style: TextStyle(color: c.muted))
      else
        for (final a in speaker.pastEvents) _AppearanceTile(appearance: a, lang: lang),
      const SizedBox(height: 22),
      _Heading(Icons.calendar_today_outlined, s.t('upcomingAppearances')),
      const SizedBox(height: 10),
      if (speaker.upcomingEvents.isEmpty)
        Text(s.t('noAppearances'), style: TextStyle(color: c.muted))
      else
        for (final a in speaker.upcomingEvents) _AppearanceTile(appearance: a, lang: lang, openable: true),
    ]);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 18, color: context.colors.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
      ]);
}

class _AppearanceTile extends StatelessWidget {
  const _AppearanceTile({required this.appearance, required this.lang, this.openable = false});
  final SpeakerAppearance appearance;
  final String lang;
  final bool openable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = appearance;
    final title = lang == 'ar' && a.titleAr != null ? a.titleAr! : a.title;
    final role = lang == 'ar' && a.roleAr != null ? a.roleAr! : a.role;
    final date = a.date != null ? DateFormat.yMMMd(lang).format(a.date!) : a.dateLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: openable && a.date != null ? () => context.push('/a/event/${a.id}') : null,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3)),
              const SizedBox(height: 4),
              Wrap(spacing: 10, runSpacing: 2, children: [
                if (date != null) Text(date, style: TextStyle(fontSize: 12, color: c.muted)),
                if (a.venue != null) Text(a.venue!, style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
              const SizedBox(height: 6),
              StatusChip(role, tone: openable ? Tone.info : Tone.neutral),
            ]),
          ),
          if (openable && a.date != null) Icon(Icons.chevron_right, color: c.muted),
        ]),
      ),
    );
  }
}
