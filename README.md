# Uphaar

Gifting, sorted.

A shared list for a gift. Paste a shop link. When the shop sends a preview, the name, photo, and price show up for everyone with the link. When it doesn’t, the name still comes from the link and you add a photo. Someone claims it, and the list marks it taken so it is not bought twice. A claim reserves the gift. The purchase happens on the shop.

There are two clients on one API, in the same shape as a Next.js backend plus a Flutter app:

- **Website** — Next.js 15, TypeScript, the marketing page and the full occasion flow
- **App** — Flutter for Android, iOS, and the web, using Provider, GoRouter, and Dio
- **API** — Next.js route handlers, JWT access and refresh tokens
- **Database** — PostgreSQL with Prisma
- **Cache** — in-memory, and the Upstash Redis database Uphaar when `UPSTASH_REDIS_REST_URL` and `UPSTASH_REDIS_REST_TOKEN` are set
- **Payments** — Razorpay. A chip-in stays pending until Razorpay signs the payment. Nothing is marked paid without that.

## Google sign-in

The website and the phone app ask Google for an ID token and send only that token to `POST /api/auth/google`. The server checks the signature, the expiry, the issuer, the audience, and that Google has verified the email.

Set `GOOGLE_CLIENT_ID` to the Web client id from Google Cloud. The same value is the phone app’s server client id (`--dart-define=GOOGLE_CLIENT_ID=...`). The Continue with Google button stays on sign-in and sign-up either way. With no client id, pressing it says Google is not set up.

There are two web clients. Local development uses the client whose JavaScript origins include localhost. Production uses only the production web client, set as `GOOGLE_CLIENT_ID` on the published app. The JSON Google lets you download contains a client secret. Any file whose name contains `client_secret` is gitignored. This app never reads that secret.

A new Google account stops on a short page to choose a name, a page address, and a password. Until that is done, the rest of the app sends them back there. An email that already has a password is not joined to Google on its own. Sign in with the password, then link Google from your page. The Google email has to be the account email. Google can be removed from that page once a password is set.

For Android, add an Android OAuth client for `app.uphaar.uphaar` and the app’s signing certificate. For iOS, add an iOS client for the bundle id. The ID token’s audience should still be the web client id.

## Privacy

Chip-ins are never shown to other gifters.

- **Visible to the receiver** (the default): the receiver sees who paid and how much. The organizer and the other gifters only see the pot total.
- **Anonymous pot**: anyone with the link can pay any amount. The receiver and the organizer cannot see who paid or how much. That choice is written on the occasion and again inside the chip-in sheet, for both gifters and the organizer.

A claimed gift shows as taken. The organizer of someone else’s list sees who claimed it. The receiver does not. A secret swap or a kitty hides the name from everyone. On a list you made for yourself, you do not see who claimed. The person who claimed it sees that they did.

The receiver is not an open button. The organizer sets their email, and Uphaar shows a one-time private link. Only that email or that link can claim the page, and the organizer cannot claim it themselves. After they join, signing in on the public page is enough. The organizer can make a new private link until then. The organizer sees who is bringing each gift. The receiver sees that a gift is taken, not who. On a named pot, only the receiver sees who paid.

## A page before a list

A signed-in person has a page at `/u/their-handle` before anyone makes an occasion. It holds a photo, a short bio, likes, things to skip, sizes, what a good gift looks like, and a birthday month and day (no year). Things they would love to own sit on that page as a shelf. Those are not an occasion list. Friends see when one is taken, not who is bringing it.

People (`/people`, signed in) lists people you already share a list with. A page appears for everyone else only when that person opts in. The direct link still opens the page, and someone making a list can still find them by name. Uphaar stores a birthday as a month and a day, and does not send reminders.

FAQ, privacy, and terms are at `/faq`, `/privacy`, and `/terms`.

Pasting a product link fills the name, photo, and price when that shop sends a normal page preview. Uphaar then downloads the photo, checks that it is a JPEG, PNG, or WebP, strips location data, and keeps its own copy so the thumbnail still shows later. The same paste works on a person’s shelf and when adding a product to a list.

Blinkit, Flipkart, Amazon, Zepto, Myntra, Nykaa, Ajio, Meesho, BigBasket, JioMart, Swiggy Instamart, and the other large shops usually answer a server with a bot check. The shareable link has the product name in the address and no picture. A browser on this machine hits the same wall. In that case Uphaar keeps the name and the link, and you add a photo of your own (under 1.2 MB). Profile photos work the same way: the file is checked and location data is removed before it is stored.

When `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, and `CLOUDINARY_API_SECRET` are set, those copies go to the **Uphaar** folder in Cloudinary (`Uphaar/avatars` and `Uphaar/items`) as private assets. The page still asks Uphaar who may see the photo, and the browser then receives a short-lived signed address. Without those three, the same photos stay in the database and the page serves the bytes itself. `GET /api/health` reports `"media":"cloudinary"` once the three are in use. This is narrower than a travel app: the phone does not upload straight to Cloudinary, and there is no video library.

## Run the website

PostgreSQL has to be running. With Docker:

```bash
export POSTGRES_PASSWORD="$(openssl rand -hex 16)"
docker compose -f docker-compose.dev.yml up -d
cp .env.example .env
# Put the same password into DATABASE_URL in .env.
npm install
npx prisma migrate deploy
npm run dev
```

The site listens on port **3847**.

Without Docker, create a database named `uphaar` and put its URL in `DATABASE_URL`.

The published site stores rows in the Neon project **Uphaar**, branch `production`, database `neondb`, when these environment variables are set on the app:

- `UPHAAR_DATABASE_URL` — pooled connection string
- `UPHAAR_DIRECT_URL` — direct connection string, used when the app is built so Prisma can migrate

Add them under Secrets for the Uphaar app at [cursor.com/dashboard/apps](https://cursor.com/dashboard/apps). Copy both strings from the Neon console for that branch. Leave the passwords out of git and out of chat. Until those two are set, the published app keeps using the database Cursor attached. `GET /api/health` reports `"store":"neon"` once the pooled string is in use.

The same Secrets page is where the Cloudinary names above belong. Copy the cloud name, API key, and API secret from the Cloudinary console for this product environment. The folder **Uphaar** is already there.

## Run the app

```bash
cd mobile
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:3847
```

Android emulator:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3847
```

A phone on the same network should use your computer’s LAN address instead of `127.0.0.1`.

## Secret Santa

The Santa tab sits in the centre of the app's bottom bar. An organizer creates an event (name, optional budget, exchange date, note), shares a 6-character join code or invites people by page name, and draws names once at least 3 people have joined.

- **The draw** is one shuffled loop: everyone gives to one person and receives from one person, and nobody draws themselves.
- **Privacy.** A person only ever learns their own giftee. Pairs are never listed, not even to the organizer, until Reveal Day. Only your Santa sees your wishlist (your shelf, likes, skips, sizes, and gift note), and being in an event does not make anyone's page visible to the other members. Cancelling an event deletes the pairs and clues.
- **Fun.** The giftee is revealed from a gift box. Santas can send anonymous clues signed with a codename like "Jolly Snowman" (6 per event). Each person gets one guess at who their Santa is, and on Reveal Day (the exchange date, or whenever the organizer triggers it) everyone is revealed and correct guesses are shown.
- **Edge cases.** Members can leave before the draw. After the draw the organizer can remove someone and the loop closes up (their Santa takes over their giftee). Events can be cancelled.

API: `/api/santa` and `/api/santa/[code]/...`. `node scripts/santa-smoke.mjs` checks the privacy rules end to end against a running server. It creates 5 accounts, so restart a local server between runs to reset the signup limit. `scripts/web-santa-e2e.mjs` runs the website flow in a real browser (see the file's header).

**On the website:** `/santa` (your events, start one, or join with a code), `/santa/new`, and `/s/CODE`, the link you share. Signed out, `/s/CODE` shows a friendly invite (with link-preview tags for WhatsApp that carry only the title, organizer, and count) and keeps the link through sign-in.

### Links that open the app

Share `https://uphaar.apps.grok.bot/s/CODE` (the Share invite button in the app and on the site builds the message). On a phone:

- **App installed:** the link opens the app on that event once the domain is verified (below). Until then Android shows an "Open with" chooser that lists Uphaar and the browser.
- **App not installed:** the website opens, so the link always works.
- The site's **Open in the Uphaar app** button uses the `uphaar://open/s/CODE` address, which works without any verification.


**Turning on verified links (one time, per environment)**

1. Get the SHA-256 fingerprint of the key that signs the build people install: `scripts/android-link-fingerprint.sh` (release key, `~/uphaar-upload.jks`; keytool asks for the password) or `scripts/android-link-fingerprint.sh --debug` for test builds. If the app is also on Google Play with Play App Signing, add Google's app-signing fingerprint from Play Console. Separate several values with commas.
2. Set `ANDROID_APP_SHA256_FINGERPRINTS` (and `APPLE_TEAM_ID` for iOS) on the published app, then publish.
3. Check what the phone will see: `node scripts/check-app-links.mjs https://uphaar.apps.grok.bot "<your fingerprint>"`. It follows the rules Android and iOS follow: https, HTTP 200, no redirect, JSON, and the right package and fingerprint.
4. On a device with the app installed: `adb shell pm verify-app-links --re-verify app.uphaar.uphaar`, then `adb shell pm get-app-links app.uphaar.uphaar` should show the domain as verified.

## Christmas theme, light and dark

**Christmas Cheer** is a look for the app and the website (pine green, cranberry, and gold, with light and dark versions, a Santa-hat logo, and gentle snow that respects the reduce-motion setting). In December it is the default for anyone who has not picked a look. On the app, switch in Theme & Account; on the website, use the Classic/Christmas and Auto/Light/Dark controls in the footer. Both follow the device's light or dark setting until you choose.

## Payments

Chip-ins are not recorded as paid until Razorpay confirms them. With the keys unset, the API refuses the payment and the pot does not move.

To take UPI or card payments, set:

```bash
RAZORPAY_KEY_ID=
RAZORPAY_KEY_SECRET=
RAZORPAY_WEBHOOK_SECRET=
```

The website then opens Razorpay Checkout. The webhook is `POST /api/payments/razorpay/webhook`.

## What this does not copy from a travel app

Map tiles, email delivery, and a background scheduler are not part of gifting, so they are not in this repo. Product and profile photos use the Cloudinary folder **Uphaar** when it is configured, and the database otherwise. The cache degrades to memory when Redis is absent, the same way a two-tier cache should when the remote store is down.
