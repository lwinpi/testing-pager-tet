# VoicePhone

A native iOS app cloning the stock Phone app (dialer, recents, in-call screen)
for a ported phone number, plus a Messages tab stub for a later pass. Calls
route over Twilio Programmable Voice, so the app works over Wi-Fi/any
internet connection (Starlink included) — no cellular SIM required once a
number is ported in.

```
ios/     SwiftUI app (CallKit + PushKit + Twilio Voice SDK)
server/  Node/Express backend that issues Twilio Access Tokens and TwiML
```

The backend exists because Twilio Access Tokens must be minted with your
account's API Key Secret, which can never ship inside the app.

## What's built vs. what's left

Built and compiling against the real Twilio Voice SDK:
- Dialer (Keypad), Recents (local call history), and an in-call screen
  (mute / speaker / end / answer) — CallKit-native, so calls also show up
  on the lock screen and system call UI.
- PushKit registration + Twilio Voice SDK wiring for outgoing and incoming
  calls, matching Twilio's official `voice-quickstart-ios` sample.
- Backend `/token`, `/voice/outgoing`, `/voice/incoming` endpoints,
  smoke-tested locally.

Not built yet: the Messages tab is a placeholder screen only — SMS/MMS
wiring (Twilio Conversations or Messaging API) is a follow-up pass.

This is a single-user MVP: incoming calls to your number always ring one
fixed app identity (`APP_CLIENT_IDENTITY`). Supporting multiple
users/devices needs a lookup table (phone number → identity), not just an
env var.

## 1. Twilio account setup (you do this — I can't create accounts, buy
   numbers, or enter payment info on your behalf)

1. Create a Twilio account at twilio.com and note your **Account SID**
   (Console home page).
2. Get a number: **Phone Numbers → Buy a number**, or port your existing
   number in via **Phone Numbers → Port**. Porting takes days to weeks;
   buying a new Twilio number is instant if you want to test sooner.
3. **Console → Account → API keys & tokens → Create API key** (Standard).
   Save the SID and Secret — the secret is shown once.
4. **Console → Voice → TwiML Apps → Create new TwiML App.** Leave the Voice
   Request URL blank for now (you'll fill it in once the server is
   deployed — step 4 below). Note the TwiML App SID.
5. On your number's config page (**Phone Numbers → Manage → Active
   numbers → your number**), under Voice Configuration, set
   "A call comes in" to your server's `/voice/incoming` (see below) —
   also once deployed.
6. **Push Credential** (needed for incoming calls to wake the app via
   PushKit): **Console → Voice → Settings → Push Credentials.** This needs
   an APNs auth key or certificate for your app's bundle ID from your
   Apple Developer account — set this up once you have a paid Apple
   Developer Program membership and have registered the app's bundle ID
   there.

## 2. Backend server

```bash
cd server
npm install
cp .env.example .env
```

Fill in `.env` with the SIDs/secret from step 1. For local development,
expose the server with a tunnel (e.g. `ngrok http 3000`) so Twilio's
webhooks can reach it, then point the TwiML App's Voice Request URL and
the phone number's incoming-call webhook at the tunnel's
`https://<subdomain>.ngrok.app/voice/outgoing` and `/voice/incoming`
respectively. For anything beyond local testing, deploy `server/` to a
real host (Fly.io, Render, a VPS, etc.) and use its URL instead.

```bash
npm start
```

## 3. iOS app

Requires a full Xcode install (not just Command Line Tools) and, to build
onto a device or send real push notifications, a paid Apple Developer
Program membership — CallKit/PushKit's VoIP entitlement needs one, and the
iOS Simulator cannot receive genuine PushKit pushes for incoming-call
testing.

```bash
brew install xcodegen   # one-time
cd ios
xcodegen generate       # regenerates VoiceIPPhone.xcodeproj from project.yml
open VoiceIPPhone.xcodeproj
```

In Xcode:
1. Select the `VoiceIPPhone` target → **Signing & Capabilities** → set your
   own **Team** (the generated project ships with `DEVELOPMENT_TEAM` blank).
2. Change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` (currently
   `com.example.voipphone`) to something under your own team, then
   re-run `xcodegen generate`.
3. Open `App/Sources/App/Core/TokenService.swift` and point `baseURL` at
   your deployed (or ngrok-tunneled) backend from step 2.
4. Build & run on a real device for full functionality (simulator works
   for the dialer/recents UI, but can't receive real incoming-call
   pushes).

### This machine's current setup

`xcode-select` here points at Command Line Tools even though Xcode.app is
installed, and no iOS Simulator runtime is downloaded — building for the
simulator or a device from Xcode's GUI needs both fixed first:
- **Xcode → Settings → Locations → Command Line Tools**: select the Xcode
  26.2 entry (or run `sudo xcode-select -s /Applications/Xcode.app`, which
  needs your password).
- **Xcode → Settings → Components**: download an iOS Simulator runtime.

I built for the simulator SDK from the command line (bypassing both via a
`DEVELOPER_DIR` override) to confirm the app compiles and links against
the real Twilio Voice SDK — it does (`** BUILD SUCCEEDED **`) — but running
it in a simulator window needs the runtime installed.
