# CampusKart contributor guidance

## Product scope
- CampusKart is a private Android shopping app for authorized K. K. Wagh College staff, with supplier and administrator workflows.
- Keep campus access and staff authorization as core product requirements. Do not treat hiding a screen or hardcoded demo identity as access control.
- The Flutter app has a splash, staff sign-in, and access information design preview. Authentication and access decisions are not connected. Shopping screens remain planned; see `docs/SCREENS.md`.
- Clerk and Neon connections belong in the Hono server. Keep all Clerk secret keys and the Neon connection string out of the Flutter app and source control.
- Clerk identity verification does not by itself establish staff, supplier, or administrator roles or enforce campus eligibility.

## Flutter conventions
- Use Flutter/Dart and keep the Android app as the first supported target.
- Keep UI, domain models, and data access separable as the app grows; avoid putting network, payment, or persistence logic directly in widgets.
- Use null safety, Material 3, accessible labels, and format Dart files with `dart format`.
- Add dependencies only when a concrete feature needs them; document their purpose and security implications.
- Never commit credentials, real staff details, payment data, or production endpoints. Configure secrets outside source control.

## Completion reporting
- Update `docs/TODO.md` when work changes feature status. Mark a task complete only after implementation and its acceptance criteria have been checked.
- Distinguish scaffolded UI, local demo behavior, backend integration, and production readiness.
- For Android setup changes, report the Flutter/Android verification actually performed and any device or release-signing gaps.
- Keep backend modules in `server/src/modules`; validate all protected operations on the server when they are implemented.
