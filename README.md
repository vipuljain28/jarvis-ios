# Jarvis — AI Camera (Expo)

On-device AI camera for solo talking-head reels first, cafe/food second.
No cloud, no paid AI model. Built in Expo, tested on iPhone 13 (iOS 26)
via Sideloadly with a free Apple ID.

## Modes

| Mode | What it does |
|---|---|
| **Video** (default) | AI coach: face framing score, English voice guidance, auto-zoom, focus on face, countdown auto-record at score ≥85 stable 1s, manual stop or 30/60/90s timer, teleprompter overlay |
| **Photo** | Same coach, auto-click when framed, manual capture always available |
| **Portrait** | Native AVFoundation depth + Portrait Effects matte; aperture slider f/1.4–f/16 (default f/2.8) controls baked background-blur strength |
| **Cinematic** | iOS 26 Cinematic Video API (`isCinematicVideoCaptureEnabled`); aperture slider sets real `simulatedAperture` (clamped to the camera format's range, set before recording). Back Dual Wide / front TrueDepth only |

Back camera is the default; front is a toggle. Composition grid, horizon/shake
checks and tap-to-focus help cafe/food shots. Everything saves to Photos.

### Honest limits

- iPhone aperture is physically fixed. "Aperture" here is simulated depth of
  field, same idea as Apple Portrait/Cinematic. Lower f = more blur.
- Portrait blur is baked with a matte-blended gaussian blur — an approximation,
  not Apple's exact bokeh. If matte delivery is unavailable, the original photo
  (with embedded depth when delivered) is saved so Photos can adjust it later.
- Cinematic needs iOS 26+ and a supported camera; older iOS gets a clear
  fallback message. Aperture cannot change mid-recording (Apple restriction).
- AI coach runs in Photo/Video. Portrait/Cinematic have framing grid + manual
  capture in this MVP.
- Teleprompter scrolls over the preview only; it is not recorded into video.
- Light/sharpness scoring is basic in MVP (face + sensors); no cloud analysis.

## Stack

- Expo SDK 58 + React Native 0.89 + TypeScript, `expo-dev-client` (not Expo Go)
- `react-native-vision-camera` v5 (Nitro) + `react-native-vision-camera-face-detector`
  (ML Kit on-device face detection: bounds, head angles, eye-open probability)
- Local Expo native module `modules/jarvis-native-camera` (Swift/AVFoundation)
  for Portrait depth/matte and iOS 26 Cinematic
- `expo-sensors` (horizon/tilt/shake), `expo-speech` (English voice),
  `expo-haptics`, `expo-media-library` (save to Photos)
- Product tuning lives in `src/config.ts` (threshold, framing targets,
  default aperture, timers, teleprompter speed).

## Build the unsigned IPA (GitHub Actions)

Push to `main` (or run the workflow manually). The workflow runs on a macOS
runner: `npm ci` → `expo prebuild --platform ios` → `pod install` →
unsigned `xcodebuild` for a generic iOS device → packages
`Jarvis-unsigned.ipa` as a downloadable artifact.

## Install on iPhone with Sideloadly (Windows, free Apple ID)

1. Install the **web versions of iTunes and iCloud from Apple** (not the
   Microsoft Store versions — Sideloadly cannot detect the phone with those).
2. Download Sideloadly only from the official site: https://sideloadly.io/
3. Download `Jarvis-unsigned.ipa` from the GitHub Actions artifact.
4. Connect the iPhone by USB, unlock it, tap **Trust This Computer**.
5. Drag the IPA into Sideloadly, enter your Apple ID, click **Start**, and
   complete password/2FA **inside Sideloadly only**. A spare Apple ID is
   recommended. Never share your Apple ID password with anyone or any AI.
6. On iPhone: **Settings → Privacy & Security → Developer Mode → On**
   (phone restarts), then **Settings → General → VPN & Device Management →
   your Apple ID → Trust**.
7. Open Jarvis and allow camera, microphone and Photos access.

Free Apple ID limits: signing lasts **7 days**, max **3 sideloaded apps**.
Re-sideload the same IPA (or use Sideloadly auto-refresh with the laptop on)
to renew. A paid Apple Developer account extends this to ~1 year.

## Develop

```bash
npm install
npx expo start --dev-client
```

Connect the installed dev-client app to the dev server (same Wi-Fi).
JS/UI changes reload live; native changes (new libraries, Swift module)
need a new IPA from the workflow + re-sideload.

## Acceptance test (iPhone 13, iOS 26)

1. Video (back): voice guides you into frame, countdown, auto-record; shake warning works.
2. Photo: auto-click only at score ≥85; photo lands in Photos.
3. Portrait: f/1.4 vs f/16 visibly changes background blur.
4. Cinematic: blur + focus transition; aperture changes depth of field.
5. Teleprompter: paste script, it scrolls while recording, not in the video.
6. Airplane mode: everything still works (no cloud).
