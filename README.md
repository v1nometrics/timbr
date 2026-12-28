<div align="center">
  <img src="Resources/Brand/timbr-icon-1024.png" alt="" width="80" height="80" />
  <h1>timbr</h1>
  <p><em>Sound, precisely yours.</em></p>
  <p><a href="https://v1torres.dev/lab/timbr">Try the notch in your browser</a> · <a href="README.pt-BR.md">Português</a> · <a href="https://github.com/v1nometrics/timbr/releases">Beta releases</a></p>
</div>

[![Expanded timbr notch with Chrome at 72%, Spotify at 100% and a USB DAC as the output](docs/images/notch.png)](https://v1torres.dev/lab/timbr)

**timbr is a per-app mixer and parametric equalizer for macOS.** Turn down Chrome from the notch or the menu bar while Spotify stays at full volume. Open Studio to tune the output. Audio processing runs on your Mac without a virtual driver, account or telemetry.

The browser demo works without audio access. The screenshots show native SwiftUI views with example apps and settings.

## On a Mac

[![Current development beta](https://img.shields.io/github/v/release/v1nometrics/timbr?include_prereleases&filter=v*&label=beta&color=111111&style=flat-square)](https://github.com/v1nometrics/timbr/releases)

**Apple silicon · macOS 15 or later.** The [DMGs on GitHub](https://github.com/v1nometrics/timbr/releases) are development builds with ad hoc signatures. A Developer ID–signed, Apple-notarized release is still pending. The app checks GitHub Releases for updates.

- After setup, timbr opens in the background when you log in to your Mac. Change **Open at login** in **Studio → Settings → General**.
- The [mixer](docs/images/mixer.png) and EQ use macOS system audio recording permission. Accessibility lets timbr handle the volume and brightness keys. [Installation guide in Portuguese](docs/instalacao.md).
- Studio offers four, five or ten bands and a parametric mode. The graph separates headphone correction, personal adjustments and the combined response.
- Routing each app to a different device is still open. The [resilience audit](docs/08-registro/auditoria-resiliencia-2026-11-23.md) tracks recovery after audio service restarts and sleep.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/eq-dark.png">
  <img src="docs/images/eq-light.png" alt="Studio showing the combined EQ response above five frequency controls and the limiter status">
</picture>

## What happens when you move a fader?

In the notch example, only Chrome needs a gain adjustment. With EQ and other effects off, Spotify keeps its normal output path. Return everything to neutral and the engine removes its taps.

```text
Chrome 72%      Spotify 100%
    │                │
Core Audio tap       │
    │                │
Float64 gain         │
+ limiter            │
    │                │
    └─── output ─────┘
```

The [notch](Sources/TimbreApp/NotchOverlay.swift) sends changes to the mixer. The [Swift engine](Sources/TimbreEngine/ProcessTapEngine.swift) chooses which processes to capture. The [C++20 DSP](Sources/CTimbreDSP/src/timbre_dsp.cpp) applies gain, filters and peak protection. A [separate helper](Sources/TimbrMuteKeeper/main.swift) holds deliberate mutes, including faders at zero, if the main app crashes. [Why mute lives in another process](docs/07-decisoes/ADR-0017-mudo-a-prova-de-falha.md).

**A test that caught a bug.** An inverted process selection caused one fader to change every *other* app. To verify the fix, two taps compared a 1 kHz tone at the source and at timbr’s output. With headroom, 50% measured −6.02 dB and 200% measured +6.02 dB. [See the setup, failing measurements and corrected results](docs/08-registro/teste-e2e-volume-por-app-2026-11-22.md).

## Build from source

On a supported Mac with Apple’s Command Line Tools installed, run these commands from the repository root.

```sh
./scripts/build_app.sh
open dist/Timbr.app
```

Run `./scripts/ci_check.sh` for the Swift tests, C++ sanitizers, deployment target checks, smoke launch and 20 forced-exit recovery cycles. The [installed-app audio test](scripts/selftest_audio.sh) is separate and **plays test tones**.

[Architecture decisions](docs/07-decisoes/README.md) · [Engineering guide in Portuguese](README.pt-BR.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MPL-2.0](LICENSE)
