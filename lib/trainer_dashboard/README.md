# Trainer Management Console (`lib/trainer_dashboard`)

Quiet-Chrome, High-Density coaching management console inspired by Niventa's `ManagementShell` and global coaching platforms (TrueCoach, Everfit, ABC Trainerize, Hevy Coach), adapted natively to Gymaipro's Dark & Light Gold design system.

## Architecture

- **Adaptive Shell**: `console/trainer_management_shell.dart`
  - Mobile (`< 900px`): Quiet chrome TopBar + quick nav strip + grouped RTL Drawer with live badge counts.
  - Tablet (`900..1180px`): Collapsible RTL Rail Sidebar.
  - Desktop/Web (`>= 1180px`): Grouped RTL Sidebar across 4 operational groups + TopBar + constrained content body.
- **Shared Tokens & Components**: `console/trainer_console_tokens.dart`, `console/trainer_console_components.dart`, `console/trainer_module_hero.dart`.
- **Typed API Layer**: `models/trainer_console_models.dart`, `services/trainer_console_service.dart` hitting NestJS `/trainers/console/*`.

## Modules

1. **Executive Dashboard (`screens/trainer_executive_dashboard.dart`)**: KPI grid, Onboarding Readiness checklist, inline Triage Queue, Quick Actions, Retention Radar, Recent Activity timeline.
2. **Orders & Requests Triage (`screens/trainer_requests_tab.dart`)**: Zero-N+1 unified orders & pending student requests desk with SLA countdowns and edit-window states.
3. **Check-Ins Queue (`screens/trainer_check_ins_page.dart`)**: Weekly biofeedback check-ins triage & feedback composer.
4. **Client Roster & 360 Hub (`screens/client_management/client_management_screen.dart`, `client_360_detail_screen.dart`, `client_360_tabs.dart`)**: Smart segments, fuzzy search add-student sheet, 14-day adherence & weight trend chart, programs, private CRM notes, confidential medical info, subscription history.
5. **Content & Templates Studio (`screens/trainer_content_tab.dart`, `trainer_templates_tab.dart`, `custom_exercises_tab.dart`, `custom_musics_tab.dart`)**: Reusable Workout/Meal templates with 1-click client assignment + custom exercises/music.
6. **Services & Pricing (`screens/trainer_services_tab.dart`)**: Single-source-of-truth pricing (syncs `Profile.clientDetails` & `TrainerDetail`), independent consulting fee, working package toggle & discount slider.
7. **Finance & Ledger (`screens/trainer_finance_tab.dart`, `trainer_payout_request_screen.dart`)**: Deduplicated single-fetch overview, escrow pipeline, monthly revenue bar chart, immutable double-entry `TrainerLedgerEntry` feed, validated 16-digit card payout.
8. **Channel (`lib/trainer_channel/screens/trainer_channel_manage_screen.dart`)**: Embedded seamlessly in the shell with fixed optimistic `postCount` updates.
9. **Profile, Certificates & Reviews (`screens/trainer_profile_tab.dart`)**: Bio, specializations, certificate verification, student reviews & rating distribution, 1-tap public storefront preview.
