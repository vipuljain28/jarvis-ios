# Windows + WSL2 + xtool setup (Jarvis)

**Status:** source migration prepared; WSL2/xtool/iOS SDK/device execution is not verified. `Package.swift` now exports `JarvisCore` plus a `JarvisApp` SwiftPM library product, and the root contains `xtool.yml`. xtool packages an iOS app from a SwiftPM library target containing the `@main` SwiftUI app entry point; it does not require a SwiftPM executable product. The configured bundle ID is a placeholder and must be replaced before signing.

## Goal and constraints

Use Windows 11, Ubuntu 24.04 under WSL2, xtool, and the physical iPhone. No Mac purchase, paid AI API, paid cloud build, Apple Developer Program purchase, account creation, production deployment, or credential sharing is part of this setup.

xtool is a SwiftPM-based cross-platform iOS build/sign/install tool, not a complete Xcode IDE replacement. It still requires an Apple iOS SDK extracted from an Xcode `.xip` and Apple signing/provisioning for device installation. Test native dependencies individually; a successful core build does not prove WhisperKit, llama.cpp/Metal, EventKit or AVAudioEngine compatibility.

## Phase 1 — Install WSL2 (Windows PowerShell as Administrator)

Run in elevated PowerShell:

```powershell
wsl --install -d Ubuntu-24.04
wsl --update
wsl --status
```

Restart Windows if prompted. Launch Ubuntu 24.04 from Start and create its local Linux username/password. Verify from PowerShell:

```powershell
wsl --list --verbose
```

Expected: Ubuntu-24.04 with VERSION `2`. If it shows version 1:

```powershell
wsl --set-version Ubuntu-24.04 2
```

Do not proceed until it is version 2.

## Phase 2 — Linux prerequisites (Ubuntu terminal)

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y build-essential clang cmake git curl wget unzip zip pkg-config \
  libcurl4-openssl-dev libxml2-dev libsqlite3-dev libz3-dev libncurses-dev \
  libedit-dev libpython3-dev libicu-dev libssl-dev usbmuxd libimobiledevice-utils
```

Keep source inside the Linux filesystem (e.g. `~/src/jarvis-ios`), not `/mnt/c/...`, for SwiftPM performance and file permissions. Use VS Code's WSL integration (`code .`) from that folder.

## Phase 3 — Install Swift 6.4

The current xtool Linux/Windows guide specifies Swift 6.4. Follow the official Ubuntu 24.04 instructions at https://swift.org/install/linux/ and select the Ubuntu 24.04 x86_64 toolchain. Do not substitute an arbitrary nightly build.

Verify:

```bash
swift --version
swift package --version
```

Stop if the compiler is not from the Swift 6.4 family.

## Phase 4 — Install xtool (Ubuntu terminal)

```bash
mkdir -p "$HOME/.local/bin"
curl -fL "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" \
  -o "$HOME/.local/bin/xtool"
chmod +x "$HOME/.local/bin/xtool"
printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$HOME/.bashrc"
source "$HOME/.bashrc"
xtool --help
```

Review the official release page before updates. Do not run downloaded scripts with sudo or pipe remote content into a shell.

## Phase 5 — iPhone USB passthrough

1. Install Microsoft's `usbipd-win` on Windows using the official guide: https://learn.microsoft.com/windows/wsl/connect-usb .
2. Connect and unlock the iPhone; tap **Trust This Computer** if prompted.
3. In elevated PowerShell:

```powershell
usbipd list
usbipd bind --busid <BUSID>
usbipd attach --wsl --busid <BUSID>
```

Replace `<BUSID>` with the iPhone entry shown by `usbipd list`. In Ubuntu:

```bash
ideviceinfo
```

A successful result shows device metadata. Do not paste serial numbers or UDIDs into chat; report only success/failure and iOS version if visible.

If USBIPD fails, stop and inspect xtool's WSL notes before trying the alternate Windows Apple Mobile Device Service/usbmuxd relay. Do not install multiple Apple device drivers blindly.

## Phase 6 — Apple SDK and signing (approval gate)

The xtool Linux/Windows guide requires a manually downloaded Xcode `.xip` from Apple's developer downloads page: https://developer.apple.com/download/all/?q=Xcode . The current guide references Xcode 27.x and Swift 6.4; verify exact compatibility in the live xtool guide before downloading.

The full SDK install is large (current xtool release notes describe around 7 GB). Check free disk space first. Do not download/extract until the user explicitly approves the large download.

`xtool setup` requests Apple Developer Services authentication. The documented password mode uses Apple's private authentication APIs; API-key mode requires paid Apple Developer Program membership. Never enter credentials into ChatGPT or project files. Do not select an authentication mode or proceed with account changes without informed user approval. Free Apple ID signing/provisioning is not guaranteed to remain available or work identically across all device/iOS combinations.

After approval, follow https://xtool.sh/documentation/xtool/installation-linux/ and verify the Darwin SDK using the command documented for the installed xtool/Swift version (current guide: `swift sdk list`).

## Phase 7 — Jarvis SwiftPM app product (source prepared; native build pending)

The package now preserves `JarvisCore` and its tests and adds a separate `JarvisApp` library product/target at `JarvisApp/`. This matches xtool's current sample layout: the app target is a SwiftPM library product containing the SwiftUI `@main` entry point. `xtool.yml` selects `product: JarvisApp`, supplies a temporary `com.example.jarvis` bundle ID and merges `JarvisApp/Info.plist` through `infoPath`.

The app composition root registers the local notes executor and EventKit executor with `ToolExecutionCoordinator`. The Notes tab has local list/search/create/edit/delete UI; assistant access to notes is off by default and can be enabled explicitly.

Before building/installing:
1. Confirm the user's WSL2, Swift 6.4+ and xtool installation.
2. Replace the temporary bundle ID with one selected by the user.
3. Verify the custom Info.plist usage strings in the built bundle.
4. Obtain explicit approval before downloading the Xcode XIP or starting Apple authentication.
5. Build the app target with the iOS SDK; Linux tests cannot type-check SwiftUI/EventKit APIs.
6. Only then install on the connected iPhone and validate notes, permissions and EventKit flows.

Do not assume EventKit code compiles against the Linux Swift SDK; it must be built against the iOS SDK.

## Acceptance checklist

- [ ] WSL2 Ubuntu 24.04 installed; `wsl -l -v` shows VERSION 2.
- [ ] Swift 6.4 installed and verified.
- [ ] xtool installed; `xtool --help` succeeds.
- [ ] `swift test` passes for JarvisCore in WSL.
- [ ] iPhone visible through `ideviceinfo` over USB.
- [ ] User approves Xcode XIP download after disk-space check.
- [ ] User reviews and approves xtool Apple authentication choice.
- [x] SwiftUI app library product and xtool manifest added in a separate reviewed change (native build pending).
- [ ] Minimal Jarvis shell builds, signs, installs and launches on iPhone.
- [ ] Native framework compatibility assessed individually.

## Troubleshooting

- `AFCClient.Error.muxError`: consult current xtool Linux/Windows guide and linked issue.
- Device not visible: verify USBIPD attach state, iPhone unlock/trust, and `usbmuxd`.
- Swift version mismatch: inspect `which swift` and `swift --version`; correct PATH instead of layering toolchains.
- SDK build failure: record xtool, Swift, Ubuntu and SDK versions plus full error; avoid random downgrades.
