# Contributing

## Getting started

Read the [README](README.md) for setup, Firebase rules, and server configuration. Use a development Firebase project and your own Vercel environment when testing changes that write data.

## Workflow

1. Create a branch from `main` with a descriptive name.
2. Keep changes focused and add tests for behavior changes.
3. Run `flutter analyze` and `flutter test` from the repository root.
4. Run `npm ci` and `npm test` from `server` when changing the backend.
5. Open a pull request with a summary, test results, and screenshots for visible changes.

## Project conventions

- Keep Flutter code in the appropriate `lib/features/` directory. Shared services belong in `lib/core/`.
- Keep API routes in `server/api/dispatch.js` and their implementations in `server/handlers/`.
- Enforce authorization and status transitions on the server. Update `firestore.rules` and document any deployment steps when access changes.
- Keep app and server plan definitions consistent when changing coverage or prices.
- Preserve map attribution and record style changes in `assets/maps/`.
- Never commit service account keys, `.env` files, signing keys, or `google-services.json`. Use example values for documentation.

## Testing changes

For authentication, payments, claims, or tracking, verify the relevant customer, company, and truck flows in a development environment. Check that unauthorized users cannot read or write another user's data. Test location sharing on a device with permission granted and denied.

## Deployment

Deploy the API through Vercel with the `server` root directory. Firestore rules require a separate Firebase deployment. Confirm the target project and review the current live rules before publishing.
