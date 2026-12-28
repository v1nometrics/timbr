// SPDX-License-Identifier: MPL-2.0
import Foundation
import ServiceManagement
import TimbreCore
import TimbreEngine

func expect(_ condition: @autoclosure () -> Bool, _ msg: String) {
    if !condition() {
        fputs("FAIL: \(msg)\n", stderr)
        exit(1)
    }
}

@MainActor
private final class LoginServiceProbe: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var writes: [Bool] = []
    var reject = false
    var needsApproval = false

    func register() throws {
        writes.append(true)
        if reject { throw CocoaError(.fileWriteNoPermission) }
        status = needsApproval ? .requiresApproval : .enabled
    }

    func unregister() throws {
        writes.append(false)
        if reject { throw CocoaError(.fileWriteNoPermission) }
        status = .notRegistered
    }
}

@MainActor
private func testLoginItems() {
    let suite = "timbr.tests.login." + UUID().uuidString
    let preferences = UserDefaults(suiteName: suite)!
    defer { preferences.removePersistentDomain(forName: suite) }
    let service = LoginServiceProbe()
    func launch(_ path: String = "/Applications/Timbr.app", auxiliary: Bool = false) -> LoginItemController {
        LoginItemController(bundlePath: path, auxiliary: auxiliary, defaults: preferences, service: service)
    }

    for preview in [launch(auxiliary: true), launch("/Volumes/timbr/Timbr.app"), launch("/tmp/Timbr.app")] {
        preview.applyDefaultIfNeeded()
        preview.setEnabled(true)
        expect(preview.status == nil && service.writes.isEmpty, "Previews and uninstalled copies cannot change login items")
    }

    let first = launch()
    expect(first.offersDefault && service.writes.isEmpty, "Offer the default before onboarding finishes without registering yet")
    first.applyDefaultIfNeeded()
    expect(first.status == .enabled && service.writes == [true], "Register the installed app on first completed setup")
    first.applyDefaultIfNeeded()
    launch().applyDefaultIfNeeded()
    expect(service.writes == [true], "Replaying onboarding and upgrading must not register twice")

    service.status = .notRegistered
    first.refresh()
    expect(first.status == .notRegistered, "Removing timbr in System Settings updates the switch")
    let next = launch()
    next.applyDefaultIfNeeded()
    expect(next.status == .notRegistered && service.writes == [true], "An external removal survives relaunch")
    next.setEnabled(true)
    next.setEnabled(false)
    launch().applyDefaultIfNeeded()
    expect(service.writes == [true, true, false], "Explicit opt-out persists through updates")

    preferences.removePersistentDomain(forName: suite)
    service.writes = []
    launch().applyDefaultIfNeeded(enabled: false)
    launch().applyDefaultIfNeeded()
    expect(service.writes.isEmpty, "Declining during setup never registers the login item")

    for existing in [SMAppService.Status.enabled, .requiresApproval] {
        preferences.removePersistentDomain(forName: suite)
        service.status = existing
        let installed = launch()
        installed.applyDefaultIfNeeded()
        expect(!installed.offersDefault && installed.status == existing, "Adopt existing system decisions")
        service.status = .notRegistered
        launch().applyDefaultIfNeeded()
        expect(service.writes.isEmpty, "Never override an existing macOS decision on a later launch")
    }

    preferences.removePersistentDomain(forName: suite)
    service.needsApproval = true
    let userCopy = launch(NSHomeDirectory() + "/Applications/Timbr.app")
    userCopy.applyDefaultIfNeeded()
    expect(userCopy.status == .requiresApproval && !userCopy.failed, "Pending approval is not an enabled login item")
    service.needsApproval = false
    service.status = .enabled
    userCopy.refresh()
    expect(userCopy.status == .enabled, "Approval in macOS is reflected without relaunch")
    service.reject = true
    userCopy.setEnabled(false)
    expect(userCopy.failed && userCopy.status == .enabled, "A failed removal must not show a disabled switch")
    service.reject = false
    userCopy.setEnabled(false)
    expect(!userCopy.failed && userCopy.status == .notRegistered, "A successful retry clears the error")

    preferences.removePersistentDomain(forName: suite)
    service.reject = true
    let failed = launch()
    failed.applyDefaultIfNeeded()
    expect(failed.failed && failed.status == .notRegistered, "A rejected registration stays off")
    service.reject = false
    failed.setEnabled(true)
    expect(!failed.failed && failed.status == .enabled, "Explicit retry after failed setup can enable login")
    print("  [PASS] Login item defaults, migration, user choices, approval, errors and preview isolation")
}

@main
struct TimbreEngineTestRunner {
    @MainActor
    static func main() {
        testLoginItems()
        print("[TimbreEngineTests] Running Momentum 4 protocol, HAL & ProcessTap tests...")

        // A previous instance can leave a recent or muted row under the same bundle ID.
        // The real Core Audio enumeration must discard these rows while keeping other apps.
        let ownRows = ["com.timbr.app", "com.timbr.app.helper"].map {
            AudioSourceDescriptor(bundleID: $0, name: "timbr", volume: 1.0, isMuted: true)
        }
        let otherRow = AudioSourceDescriptor(bundleID: "org.example.audio", name: "timbr", volume: 1.0, isMuted: true)
        let refreshed = ProcessTapEngine().enumerateRunningAudioSources(existing: ownRows + [otherRow])
        expect(!refreshed.contains { row in ownRows.contains { $0.bundleID == row.bundleID } },
               "A previously observed timbr instance or helper never remains in the mixer")
        expect(refreshed.contains { $0.bundleID == otherRow.bundleID && $0.isMuted },
               "An unrelated source with the same display name retains its mute setting")

        // 1. Legacy GAIA v3 packet encode/decode & safety denylist (0x0607, 0x02xx DFU)
        let safePkt = GAIAv3Packet(featureID: 0x06, pduType: 0x00, pduID: 0x01, payload: [0x01, 0x02])
        let encoded = try! safePkt.encode()
        let decoded = try! GAIAv3Packet.decode(encoded)
        expect(decoded == safePkt, "GAIAv3 encode/decode roundtrip")

        for (fid, pid) in [(UInt8(0x06), UInt8(0x07)), (UInt8(0x02), UInt8(0x01)), (UInt8(0x00), UInt8(0x40)), (UInt8(0x14), UInt8(0x05))] {
            let blocked = GAIAv3Packet(featureID: fid, pduID: pid)
            do {
                _ = try blocked.encode()
                expect(false, "Denylisted command \(fid):\(pid) must throw")
            } catch Momentum4ProtocolError.denylistedCommandBlocked {
                // expected
            } catch {
                expect(false, "Unexpected GAIA error: \(error)")
            }
        }
        expect(!Momentum4FirmwareGate.supportsGen2EQ(firmwareVersion: "3.17.9"), "FW < 3.18.0 -> Gen1")
        expect(Momentum4FirmwareGate.supportsGen2EQ(firmwareVersion: "3.18.0"), "FW 3.18.0 -> Gen2")
        expect(Momentum4FirmwareGate.eqFeatureCommand(firmwareVersion: "3.18.0") == (0x10, 0x02), "Gen2 command 0x1002")
        print("  [PASS] Legacy GAIA v3 codec, safety denylist & FW 3.18.0 gate")

        // 2. Verified GaiaSPP framing, GaiaSPPDeframer & Gaia3Packet safety denylist (m4-companion MIT)
        let batReq = Gaia3Packet(commandID: Momentum4Commands.getBattery)
        let batWire = try! batReq.encode()
        let batFrame = try! GaiaSPP.frame(batWire)
        expect(Array(batFrame) == [0xFF, 0x03, 0x00, 0x00, 0x04, 0x95, 0x06, 0x03], "GaiaSPP battery wire bytes")

        for badCmd: UInt16 in [0x0605, 0x0607, 0x0608, 0x0040, 0x1403, 0x1405, 0x1406, 0x0200, 0x02AB, 0x1D0C] {
            do {
                _ = try Gaia3Packet(commandID: badCmd).encode(enforceReadOnlyAllowlist: false)
                expect(false, "Gaia3Packet denylist must block 0x\(String(badCmd, radix: 16))")
            } catch Momentum4ProtocolError.denylistedCommandBlocked {
                // expected
            } catch {
                expect(false, "Unexpected Gaia3Packet error: \(error)")
            }
        }
        // Live path allowlist: write opcodes fail when enforceReadOnlyAllowlist is on
        do {
            _ = try Gaia3Packet(commandID: 0x1001).encode(enforceReadOnlyAllowlist: true)
            expect(false, "Non-allowlisted write opcode 0x1001 must be blocked on live path")
        } catch Momentum4ProtocolError.denylistedCommandBlocked {
            // expected
        } catch {
            expect(false, "Unexpected allowlist error: \(error)")
        }
        expect(Momentum4CommandSafety.isReadOnlyAllowed(Momentum4Commands.getBattery), "Battery GET is allowlisted")

        let resp1 = try! GaiaSPP.frame(try! Gaia3Packet(commandID: Momentum4Commands.getBatteryResponse, payload: Data([87])).encode())
        let resp2 = try! GaiaSPP.frame(try! Gaia3Packet(commandID: Momentum4Commands.getSoundModeResponse, payload: Data([0x00, 0x01])).encode())
        var deframer = GaiaSPPDeframer()
        // Feed leading noise + split across chunks + coalesced second frame
        let combined = Data([0x00, 0x12]) + resp1 + resp2
        let splitIdx = combined.count / 2
        let out1 = deframer.ingest(combined.prefix(splitIdx))
        let out2 = deframer.ingest(combined.dropFirst(splitIdx))
        let allFrames = out1 + out2
        expect(allFrames.count == 2, "GaiaSPPDeframer resynced & emitted 2 coalesced packets")
        let parsedResp1 = try! Gaia3Packet(data: allFrames[0])
        let parsedResp2 = try! Gaia3Packet(data: allFrames[1])
        expect(try! Momentum4ControlCodec.parseBattery(parsedResp1.payload) == 87, "Battery decoded 87%")
        expect(try! Momentum4ControlCodec.parseSoundMode(parsedResp2.payload) == .equalizer, "Sound mode decoded .equalizer")

        // Decode EQ config & bands -> Guardian G-04 non-flat detection
        let eqCfg = try! Momentum4ControlCodec.parseEqConfig(Data([5, UInt8(bitPattern: Int8(-60)), UInt8(bitPattern: Int8(60))]))
        expect(eqCfg.bandCount == 5 && abs(eqCfg.minimumGainDB - (-6.0)) < 0.001, "EqConfig parsed 5 bands -6..+6 dB")
        let band0 = try! Momentum4ControlCodec.parseEqBand(Data([0, UInt8(bitPattern: Int8(25))]), requestedBand: 0)
        let band1 = try! Momentum4ControlCodec.parseEqBand(Data([1, UInt8(bitPattern: Int8(-32))]), requestedBand: 1)
        expect(abs(band0.gainDB - 2.5) < 0.001 && abs(band1.gainDB - (-3.2)) < 0.001, "EqBand tenths dB parsed")
        expect(!Momentum4ControlCodec.isInternalEQNonFlat(soundMode: .off, eqBands: [band0], bassBoostEnabled: false), "SoundMode off + no bass boost is flat")
        expect(Momentum4ControlCodec.isInternalEQNonFlat(soundMode: .equalizer, eqBands: [band0], bassBoostEnabled: false), "Equalizer with +2.5 dB triggers G-04")
        expect(Momentum4ControlCodec.isInternalEQNonFlat(soundMode: .equalizer, eqBands: [], bassBoostEnabled: true), "Bass Boost triggers G-04")
        print("  [PASS] Verified GaiaSPPDeframer, Gaia3Packet, M4 control codecs & G-04 check")

        // 3. HALManager live enumeration & snapshot safety
        let hal = HALManager()
        hal.captureInitialSnapshotIfNeeded()
        let devices = hal.enumerateDevices()
        expect(!devices.isEmpty, "HAL enumerated host audio devices (\(devices.count))")
        hal.restoreSnapshotIfModified()
        print("  [PASS] HALManager enumerated \(devices.count) local audio devices")

        // 4. OrphanedTapCleanup UID matching & safe cleanup + ProcessTapEngine P1 invariant
        let leakedUID = "\(ProcessTapEngine.aggregateUIDPrefix)1234-5678"
        let activeUID = "\(ProcessTapEngine.aggregateUIDPrefix)active-9999"
        expect(OrphanedTapCleanup.isOrphanedAggregateUID(leakedUID, activeUIDs: [activeUID]), "Matches leaked timbr aggregate UID")
        expect(!OrphanedTapCleanup.isOrphanedAggregateUID(activeUID, activeUIDs: [activeUID]), "Skips currently active aggregate UID")
        expect(!OrphanedTapCleanup.isOrphanedAggregateUID("com.apple.audio.AggregateDevice.1", activeUIDs: []), "Never touches non-timbr aggregates")
        _ = OrphanedTapCleanup.cleanupOrphanedAggregates()

        let engine = ProcessTapEngine(sampleRate: 48000)
        let ok = engine.reconcileTap(processingEnabled: false, outputDevice: devices.first, needsDestinationTap: false, excludedBundleIDs: [])
        expect(ok, "P1 reconcile 0 taps cleanly")
        let bands = [EQBand(type: .peak, design: .vicanek, layer: .taste, freqHz: 1000, gainDB: 6.0, q: 1.4)]
        let curve = engine.evaluateCurve(bands: bands, freqsHz: [100, 1000, 10000])
        expect(curve.magDB.count == 3 && abs(curve.magDB[1] - 6.0) < 0.2, "Curve evaluated accurately at 1 kHz")
        expect(curve.recommendedPreampDB < -5.5, "Recommended preamp includes phase margin")

        // Free PEQ: a handle must move the curve (the reported bug: handles seeded disabled, so dragging 1-4 changed nothing)
        let seededOff = EQBand(type: .peak, design: .vicanek, layer: .taste, freqHz: 1000, gainDB: 0, q: 1.0, enabled: false)
        var dragged = seededOff; dragged.gainDB = 6; dragged.freqHz = 2000
        let before = engine.evaluateCurve(bands: [dragged], freqsHz: [2000]).magDB[0]
        expect(abs(before) < 0.01, "A disabled band dragged to +6 dB leaves the curve flat (the bug the user saw)")
        let fixed = EQBandEditing.afterUserAdjust(old: seededOff, new: dragged)
        let after = engine.evaluateCurve(bands: [fixed], freqsHz: [2000]).magDB[0]
        expect(abs(after - 6.0) < 0.2, "The same drag now turns the band on and the real DSP curve follows (+6 dB at 2 kHz)")
        for layout in EQBandLayout.allCases {
            var g = [Double](repeating: 0, count: layout.bandCount); g[layout.bandCount / 2] = 4
            let lb = EQBandEditing.bands(for: layout, gains: g)
            let f = lb[layout.bandCount / 2].freqHz
            expect(engine.evaluateCurve(bands: lb, freqsHz: [f]).magDB[0] > 2.0, "\(layout.rawValue)-band layout: raising a band lifts the real curve at its centre")
        }
        engine.stopAndDestroyTap()
        print("  [PASS] OrphanedTapCleanup, ProcessTapEngine P1 invariant, curve metrology & free-PEQ handle follows the curve")

        // 5. CompetingNotchDetector matching & safe scan
        expect(CompetingNotchDetector.matchesCompetitor(bundleID: "dev.notchy.Notchy", localizedName: "Notchy"), "Detects Notchy")
        expect(CompetingNotchDetector.matchesCompetitor(bundleID: nil, localizedName: "OmniMac"), "Detects OmniMac")
        expect(!CompetingNotchDetector.matchesCompetitor(bundleID: "com.timbr.app", localizedName: "timbr"), "Never self-detects")
        _ = CompetingNotchDetector.detectRunningCompetitors()
        print("  [PASS] CompetingNotchDetector matching & scan")

        // 6. HAL persistent crash snapshot recovery & Multi-tap P1 invariant
        let snapURL = FileManager.default.temporaryDirectory.appendingPathComponent("timbr_hal_snap_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: snapURL) }
        let halRec = HALManager(snapshotFileURL: snapURL)
        halRec.captureInitialSnapshotIfNeeded()
        if let firstOut = devices.first(where: { $0.outputChannels > 0 }) {
            // Confirm reconcileMultiTap(processingEnabled: false) yields 0 taps (P1)
            let p1OK = engine.reconcileMultiTap(
                processingEnabled: false,
                preset: TimbrePreset(name: "Flat"),
                abMode: .full,
                outputDevice: firstOut,
                sources: [AudioSourceDescriptor(bundleID: "com.spotify.client", name: "Spotify", pids: [ProcessInfo.processInfo.processIdentifier], volume: 0.5, isMuted: false, isPlaying: true)],
                excludedBundleIDs: [],
                duckFactor: 0.25,
                mirrorOutputs: [MirrorOutputTarget(device: firstOut, delayMs: 999.0)]
            )
            expect(p1OK && engine.activeTapCount == 0, "Bypass/disabled reconcileMultiTap keeps 0 active taps (P1)")
            expect(MirrorOutputTarget(device: firstOut, delayMs: 999.0).delayMs == 250.0, "MirrorOutputTarget delay clamped to 250 ms")
        }
        expect(!halRec.recoverLeftoverSnapshotIfPresent(), "No leftover snapshot when clean")
        print("  [PASS] HAL crash snapshot check, MirrorOutputTarget clamp & multi-tap P1 invariant")

        // 7. Apple Continuity proximity parser + family classifier (AirPods / Max)
        // Synthetic Continuity type 0x07: Pro 2 0x1420, status bit5=1 → primary is Left.
        // batt 0x98 → primary(lo)=8→80%, secondary(hi)=9→90% → L=80 R=90; case=70%.
        let prox: [UInt8] = [
            0x07, 0x09, // type + length (9 bytes follow)
            0x01,       // prefix
            0x14, 0x20, // model AirPods Pro 2
            0x2A,       // status: bit5 primary=left, bit1+bit3 both in-ear
            0x98,       // batt nibbles secondary=9 primary=8
            0x57,       // case nibble 7 (70%) + charge flags
            0x00,       // lid byte
            0x00,       // color
            0x00        // suffix
        ]
        let snap = ContinuityProximityParser.parseManufacturerPayload(Data(prox))
        expect(snap != nil, "Continuity proximity payload parses")
        expect(snap?.kind == .airPodsPro, "Model 0x1420 → AirPods Pro")
        expect(snap?.modelID == 0x1420, "Model ID preserved")
        expect(snap?.leftBatteryPercent == 80, "Left battery 80% (flip-aware)")
        expect(snap?.rightBatteryPercent == 90, "Right battery 90% (flip-aware)")
        expect(snap?.caseBatteryPercent == 70, "Case battery 70%")
        expect(snap?.leftInEar == true, "Left in-ear from status bit1")
        expect(snap?.rightInEar == true, "Right in-ear from status bit3")
        expect(snap?.capabilityProfile.systemManagedFeatures.contains(.hearingAid) == true, "Pro 2 capability: Hearing Aid")
        expect(AirPodsProAdapter.classify(deviceName: "Vinicius’s AirPods Pro") == .airPodsPro, "Classify AirPods Pro")
        expect(AirPodsProAdapter.classify(deviceName: "AirPods Max") == .airPodsMax, "Classify AirPods Max")
        expect(AirPodsProAdapter.classify(deviceName: "AirPods") == .airPods, "Classify AirPods")
        expect(AirPodsProAdapter.classify(deviceName: "AirPods 4") == .airPods, "Classify AirPods 4")
        expect(AirPodsProAdapter.classify(deviceName: "MacBook Speakers") == .unknown, "Reject non-Apple")

        // AirPods 4 model map + flip invert (bit5=0 → primary is Right)
        let air4: [UInt8] = [
            0x07, 0x09,
            0x01,
            0x19, 0x20, // AirPods 4
            0x06,       // status bit5=0 → primary=Right; bit1 primary in-ear; bit2 in-case
            0x68,       // lo=8 (primary/R=80), hi=6 (secondary/L=60)
            0x4A,       // case 100% + case charging bit6
            0x08,       // lid closed (bit3) when in-case
            0x00,
            0x00
        ]
        let snap4 = ContinuityProximityParser.parseManufacturerPayload(Data(air4))
        expect(snap4?.kind == .airPods, "Model 0x1920 → AirPods")
        expect(snap4?.modelName.contains("AirPods 4") == true, "AirPods 4 marketing name")
        expect(snap4?.leftBatteryPercent == 60, "AirPods 4 L after flip")
        expect(snap4?.rightBatteryPercent == 80, "AirPods 4 R after flip")
        expect(snap4?.caseBatteryPercent == 100, "AirPods 4 case 100%")
        expect(snap4?.caseCharging == true, "Case charging flag")
        expect(snap4?.rightInEar == true, "Primary (Right) in-ear")
        expect(snap4?.leftInEar == false, "Secondary (Left) not in-ear")
        expect(snap4?.lidOpen == false, "Lid closed when in-case + lid bit3")
        expect(snap4?.capabilityProfile.systemManagedFeatures.contains(.activeNoiseCancellation) == false, "AirPods 4 base has no ANC in matrix")

        let air4anc = ContinuityProximityParser.parseManufacturerPayload(Data([
            0x07, 0x09, 0x01, 0x1B, 0x20, 0x20, 0x88, 0x55, 0x00, 0x00, 0x00
        ]))
        expect(air4anc?.modelName.contains("ANC") == true, "0x1B20 → AirPods 4 ANC")
        expect(air4anc?.capabilityProfile.systemManagedFeatures.contains(.adaptiveAudio) == true, "AirPods 4 ANC: Adaptive Audio")

        let pro3 = ContinuityProximityParser.parseManufacturerPayload(Data([
            0x07, 0x09, 0x01, 0x27, 0x20, 0x20, 0x99, 0x55, 0x00, 0x00, 0x00
        ]))
        expect(pro3?.kind == .airPodsPro, "0x2720 → AirPods Pro family")
        expect(pro3?.modelName == "AirPods Pro 3", "0x2720 marketing = Pro 3 (not Pro 2 USB-C)")
        expect(pro3?.capabilityProfile.systemManagedFeatures.contains(.hearingTest) == true, "Pro 3 Hearing Test capability")

        if let snap {
            ContinuityBLEScanner.shared.ingestForTesting(snap)
            let telem = AirPodsProAdapter().readTelemetry(for: AudioDeviceDescriptor(
                uid: "bt-test",
                name: "AirPods Pro",
                transport: .bluetoothA2DP,
                sampleRate: 48000
            ))
            expect(telem.accessoryFamily == AppleAudioAccessoryKind.airPodsPro.rawValue, "Telemetry family set")
            expect(telem.ancEnabled == nil, "Never invent ANC without AACP (P11)")
            expect(telem.spatialAudioMayAlterFR == true, "Spatial FR warning on A2DP")
            expect(telem.batteryLeftPercent == 80, "Continuity L battery surfaces in telemetry")
            expect(telem.systemManagedFeatureKeys?.contains("hearingAid") == true, "System-managed feature keys exposed")
            expect(telem.leftCharging != nil, "Charging flags surfaced")

            // Cross-family Continuity must NOT paint onto a different HAL accessory.
            let airOnly = AirPodsProAdapter().readTelemetry(for: AudioDeviceDescriptor(
                uid: "bt-air4",
                name: "AirPods 4",
                transport: .bluetoothA2DP,
                sampleRate: 48000
            ))
            expect(airOnly.batteryLeftPercent == nil, "No Pro Continuity bleed onto AirPods 4 HAL name")
            expect(airOnly.connectionStatus.contains("aacp-closed") || airOnly.connectionStatus.contains("hal"), "AirPods 4 without matching Continuity stays HAL-only")
        }
        print("  [PASS] Continuity proximity parser, Apple family classifier & honest AACP boundary")

        print("[TimbreEngineTests] ALL PASSED")
    }
}
