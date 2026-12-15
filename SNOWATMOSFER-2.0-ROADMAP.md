# SNOWATMOSFER 2.0 — Roadmap

## Product direction
A polished winter-themed social and gaming platform with a consistent experience across the website and Android WebView app. The priorities are real functionality, visual quality, accessibility, security, and stable performance on lower-powered phones.

## Existing project capabilities discovered
The repository already contains substantial foundations. These must be extended rather than replaced:
- Supabase community messages and public photo posts with row-level security.
- Social profile records with permanent public IDs, friend requests, private messages, and user blocks.
- Message reactions and user statuses.
- A separate WebSocket/WebRTC call-signaling service and TURN configuration for audio/video calls.
- A Supabase Edge Function named `snow-chatgpt`.
- An Android app project and a website hosted with GitHub Pages.

Important: source code and SQL migrations being present in GitHub do not prove that every migration has been run or every server is deployed. Calls, AI, realtime sync, uploads, and cross-device messaging must be verified against the live Supabase project and deployed services before being advertised as available.

## Delivery phases

### Phase 1 — Visual foundation and performance
- Shared SNOWATMOSFER 2.0 visual refinement layer for the homepage and community page.
- Premium dark winter palette, improved glass surfaces, controls, focus states, scrolling, and responsive spacing.
- Respect reduced-motion preferences and the low-power mode module.
- Validate page rendering, mobile layout, console errors, and Lighthouse performance before release.

### Phase 2 — Account and profile reliability
- Audit sign-up, sign-in, sign-out, session restore, password recovery, and profile editing.
- Preserve existing user IDs, profiles, posts, and conversations.
- Validate avatar upload limits, file types, storage permissions, and privacy controls.

### Phase 3 — Messenger completion
- Verify realtime delivery, history pagination, private conversations, group/community chat, reactions, reply/edit/delete, attachments, voice messages, unread state, and presence.
- Add clear loading, empty, offline, retry, and error states.
- Test authorization and row-level security for every operation.

### Phase 4 — Friends and communication
- Friend search and requests, accepted-friend state, blocking/reporting, privacy settings.
- Verify WebRTC audio/video calls with the existing signaling server and TURN service.
- Add call lifecycle handling, reconnects, device permissions, and graceful fallback when a peer or relay is unavailable.

### Phase 5 — Social space
- Posts, image uploads, comments, reactions, profiles, feed pagination, moderation and reporting.
- Secure storage access and validate all uploaded media.

### Phase 6 — AI assistant
- Audit the existing `snow-chatgpt` Edge Function and its deployment/configuration.
- Keep provider credentials server-side; never expose secret keys in browser code.
- Add helpful, honest error states, usage limits, and safe fallback behavior.

### Phase 7 — Platform features
- Notifications, preferences, themes, accessibility, activity indicators, and useful community tools.
- Do not add nonfunctional buttons or pretend local-only data is synchronized.

### Phase 8 — Android and release quality
- Reuse the website experience where appropriate while keeping WebView resource use low.
- Test scrolling, keyboard behavior, navigation, media, permissions, and reconnect behavior on real Android devices.
- Confirm how the APK loads website updates; rebuild and publish a new APK when bundled native resources change.
- Run regression checks and deploy only after review.

## Release rules
- Work on an isolated feature branch and submit pull requests.
- Do not overwrite or delete existing user data.
- Do not merge or deploy without explicit approval.
- Keep secrets out of Git and frontend bundles.
- A feature is complete only after its live dependencies, authorization, failure states, and mobile behavior have been tested.
