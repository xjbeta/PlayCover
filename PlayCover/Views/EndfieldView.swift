//
//  EndfieldView.swift
//  PlayCover
//
//  The dedicated Endfield tab in the app settings. It owns the Endfield-only tools:
//  the four runtime fixes (resolution, 3D render target, fps x2, haptics), the
//  shader-cache reset, and the libUnityDesktopMode-gated fixes (gamepad map key,
//  mouse delta). They are kept out of the generic graphics tab.
//
//  The runtime switches are plain settings flags: PlayTools reads them at launch and
//  applies the fix in process memory (no on-disk patching, no re-signing).
//

import SwiftUI

struct EndfieldView: View {
    @Binding var settings: AppSettings
    var app: PlayApp

    // `AppSettings` is a plain class, so writing `settings.extraSettings.x` through the binding
    // persists but does not invalidate the view. Mirror it locally so the toggle redraws at once.
    @State private var gamepadMapKey = false
    @State private var mouseDeltaScale = 1.0
    @State private var hasPlugin = false

    // MARK: - Runtime fixes
    @State private var resolutionFix = false
    @State private var renderTargetFix = false
    @State private var renderTargetHeight = 0
    @State private var fpsFix = false

    /// PC render-scale tiers, converted to their actual 4K heights, plus 1080p.
    /// 100/90/80/70/60/50% of 2160 = 2160/1944/1728/1512/1296/1080.
    private struct RenderTargetPreset: Identifiable {
        let height: Int
        let title: String
        var id: Int { height }
    }

    private static let renderTargetPresets: [RenderTargetPreset] = [
        RenderTargetPreset(height: 2160, title: "2.0× · 2160p"),
        RenderTargetPreset(height: 1944, title: "1.8× · 1944p"),
        RenderTargetPreset(height: 1728, title: "1.6× · 1728p"),
        RenderTargetPreset(height: 1512, title: "1.4× · 1512p"),
        RenderTargetPreset(height: 1296, title: "1.2× · 1296p"),
        RenderTargetPreset(height: 1080, title: "1.0× · 1080p")
    ]

    private func renderTargetTitle(_ height: Int) -> String {
        if height == 0 {
            return NSLocalizedString("settings.endfield.renderTargetFollowWindow", comment: "")
        }
        return Self.renderTargetPresets.first { $0.height == height }?.title ?? "\(height)p"
    }

    @State private var hapticsFix = false
    @State private var volumeBoost = 100.0
    /// Streaming radius multiplier; kept as a plain Double on purpose - the preset list is a UI
    /// detail and will grow, the setting itself is continuous (1.0 ... 3.0).
    @State private var streamingScale = 1.0
    @State private var streamingScaleEnabled = false
    /// Texture-streaming budget: four stops, 1024...2560 MB in 512 MB steps.
    private static let textureBudgetTiers = [1024, 1536, 2048, 2560]
    @State private var textureBudgetEnabled = false
    @State private var textureBudget = 2048.0
    @State private var powerToastFix = true

    // MARK: - Shader cache
    @State var showShaderCacheAlert = false
    @State var shaderCacheStatus: String?
    @State var shaderCacheResult: String?

    /// The plugin-attached fixes only make sense when libUnityDesktopMode is installed.
    static func pluginInstalled(_ app: PlayApp) -> Bool {
        PlayTools.userDylibs(bundleIdentifier: app.info.bundleIdentifier)
            .contains { $0.lastPathComponent == "libUnityDesktopMode.dylib" }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("settings.endfield.riskWarning")
                    .font(.body)
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)

                Divider()

                HStack {
                    Text("settings.endfield.shaderCache")
                    Spacer()
                    Button("settings.button.endfieldShaderCache") {
                        shaderCacheStatus = EndfieldShaderCache.value(in: app)
                        showShaderCacheAlert = true
                    }
                }
                Text("settings.endfield.shaderCacheHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Divider()

                HStack {
                    Toggle("settings.toggle.endfieldResolutionFix", isOn: $resolutionFix)
                        .onAppear { resolutionFix = settings.extraSettings.endfieldResolutionFix }
                        .onChange(of: resolutionFix) { _ in
                            settings.extraSettings.endfieldResolutionFix = resolutionFix
                        }
                    Spacer()
                }
                Text("settings.endfield.resolutionFixHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Toggle("settings.toggle.endfieldFpsFix", isOn: $fpsFix)
                        .onAppear { fpsFix = settings.extraSettings.endfieldFpsFix }
                        .onChange(of: fpsFix) { _ in
                            settings.extraSettings.endfieldFpsFix = fpsFix
                        }
                    Spacer()
                }
                Text("settings.endfield.fpsFixHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Toggle("settings.toggle.endfieldHaptics", isOn: $hapticsFix)
                        .onAppear { hapticsFix = settings.extraSettings.endfieldHaptics }
                        .onChange(of: hapticsFix) { _ in
                            settings.extraSettings.endfieldHaptics = hapticsFix
                        }
                    Spacer()
                }
                Text("settings.endfield.hapticsHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Text(String(format: NSLocalizedString("settings.endfield.volumeBoost", comment: ""),
                                volumeBoost))
                        .help("settings.endfield.volumeBoost.help")
                    Spacer()
                    Slider(value: $volumeBoost, in: 100...150, step: 5, label: { EmptyView() })
                        .frame(width: 200)
                        .onAppear { volumeBoost = settings.extraSettings.endfieldVolumeBoost }
                        .onChange(of: volumeBoost) { _ in
                            settings.extraSettings.endfieldVolumeBoost = volumeBoost
                        }
                }
                Text("settings.endfield.volumeBoostHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Toggle("settings.toggle.endfieldPowerToastFix", isOn: $powerToastFix)
                        .onAppear { powerToastFix = settings.extraSettings.endfieldPowerToastFix }
                        .onChange(of: powerToastFix) { _ in
                            settings.extraSettings.endfieldPowerToastFix = powerToastFix
                        }
                    Spacer()
                }
                Text("settings.endfield.powerToastFixHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Divider()

                Text("settings.endfield.graphicsHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    Toggle("settings.toggle.endfieldRenderTargetFix", isOn: $renderTargetFix)
                        .labelsHidden()
                        .help("settings.toggle.endfieldRenderTargetFix")
                        .onAppear { renderTargetFix = settings.extraSettings.endfieldRenderTargetFix }
                        .onChange(of: renderTargetFix) { _ in
                            settings.extraSettings.endfieldRenderTargetFix = renderTargetFix
                        }
                    Text("settings.endfield.renderTargetHeight")
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 8)
                    Picker("", selection: $renderTargetHeight) {
                        ForEach(Self.renderTargetPresets) { preset in
                            Text(preset.title).tag(preset.height)
                        }
                        if !Self.renderTargetPresets.contains(where: { $0.height == renderTargetHeight }) {
                            Text(renderTargetTitle(renderTargetHeight)).tag(renderTargetHeight)
                        }
                    }
                    .fixedSize()
                    .disabled(!renderTargetFix)
                    .help("settings.endfield.renderTargetHeightHint")
                    .onAppear {
                        renderTargetHeight = settings.extraSettings.endfieldRenderTargetHeight
                    }
                    .onChange(of: renderTargetHeight) { value in
                        settings.extraSettings.endfieldRenderTargetHeight = value
                    }
                }
                Text("settings.endfield.renderTargetFixHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    Toggle("settings.toggle.endfieldStreamingScale", isOn: $streamingScaleEnabled)
                        .labelsHidden()
                        .help("settings.toggle.endfieldStreamingScale")
                        .onAppear {
                            let saved = max(1.0, settings.extraSettings.endfieldStreamingScale)
                            streamingScale = saved
                            streamingScaleEnabled = saved > 1.0
                        }
                        .onChange(of: streamingScaleEnabled) { enabled in
                            if enabled {
                                if streamingScale <= 1.0 {
                                    streamingScale = 1.5
                                }
                                settings.extraSettings.endfieldStreamingScale = streamingScale
                            } else {
                                settings.extraSettings.endfieldStreamingScale = 1.0
                            }
                        }
                    Text(String(format: NSLocalizedString("settings.endfield.streamingScale", comment: ""),
                                streamingScale))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .help("settings.endfield.streamingScale.help")
                    Spacer(minLength: 8)
                    // Nine stops: 1.0 ... 3.0 in 0.25 steps.
                    Slider(value: $streamingScale, in: 1.0...3.0, step: 0.25, label: { EmptyView() })
                        .frame(width: 200)
                        .disabled(!streamingScaleEnabled)
                        .onChange(of: streamingScale) { value in
                            guard streamingScaleEnabled else { return }
                            settings.extraSettings.endfieldStreamingScale = value
                        }
                }
                Text("settings.endfield.streamingScaleHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    Toggle("settings.toggle.endfieldTextureStreamingFix",
                           isOn: $textureBudgetEnabled)
                        .labelsHidden()
                        .help("settings.toggle.endfieldTextureStreamingFix")
                        .onAppear {
                            let saved = settings.extraSettings.endfieldTextureStreamingBudget
                            textureBudgetEnabled = saved > 0
                            let nearest = Self.textureBudgetTiers.min {
                                abs($0 - saved) < abs($1 - saved)
                            } ?? 2048
                            textureBudget = Double(nearest)
                            if saved > 0 && saved != nearest {
                                settings.extraSettings.endfieldTextureStreamingBudget = nearest
                            }
                        }
                        .onChange(of: textureBudgetEnabled) { enabled in
                            settings.extraSettings.endfieldTextureStreamingBudget =
                                enabled ? Int(textureBudget) : 0
                        }
                    Text(String(format: NSLocalizedString(
                        "settings.endfield.textureStreamingBudget", comment: ""),
                        Int(textureBudget)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .help("settings.endfield.textureStreamingBudget.help")
                    Spacer(minLength: 8)
                    Slider(value: $textureBudget, in: 1024...2560, step: 512,
                           label: { EmptyView() })
                        .frame(width: 200)
                        .disabled(!textureBudgetEnabled)
                        .onChange(of: textureBudget) { value in
                            guard textureBudgetEnabled else { return }
                            settings.extraSettings.endfieldTextureStreamingBudget = Int(value)
                        }
                }
                Text("settings.endfield.textureStreamingHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Divider()

                Text("settings.endfield.pluginSection")
                    .bold()

                VStack(alignment: .leading, spacing: 4) {
                    Text("settings.endfield.pluginHint")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Link("settings.endfield.pluginLink",
                         destination: URL(string: "https://www.bilibili.com/video/BV14xHz65Eiv")!)
                        .font(.caption)
                    HStack {
                        Button("settings.endfield.checkPlugin") {
                            // The button is the gate: it unlocks the fixes below and records the
                            // decision, which is what PlayTools reads.
                            hasPlugin = EndfieldView.pluginInstalled(app)
                            settings.extraSettings.endfieldPluginFixes = hasPlugin
                        }
                        if hasPlugin {
                            Text("settings.endfield.pluginFound")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                    }
                }

                HStack {
                    Toggle("settings.toggle.endfieldGamepadMapKey", isOn: $gamepadMapKey)
                        .help("settings.toggle.endfieldGamepadMapKey.help")
                        .disabled(!hasPlugin)
                        .onAppear { gamepadMapKey = settings.extraSettings.endfieldGamepadMapKey }
                        .onChange(of: gamepadMapKey) { _ in
                            settings.extraSettings.endfieldGamepadMapKey = gamepadMapKey
                        }
                    Spacer()
                }
                Text("settings.endfield.gamepadMapKeyHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Text(String(format: NSLocalizedString("settings.endfield.mouseDeltaScale", comment: ""),
                                mouseDeltaScale))
                        .help("settings.endfield.mouseDeltaScale.help")
                    Spacer()
                    Slider(value: $mouseDeltaScale, in: 0...3, step: 0.05, label: { EmptyView() })
                        .frame(width: 200)
                        .onAppear { mouseDeltaScale = settings.extraSettings.endfieldMouseDeltaScale }
                        .onChange(of: mouseDeltaScale) { _ in
                            settings.extraSettings.endfieldMouseDeltaScale = mouseDeltaScale
                        }
                }
                .disabled(!hasPlugin)

                Text("settings.endfield.mouseDeltaScaleHint")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()
            }
            .padding()
        }
        .onAppear {
            // Auto-check once when the settings open; the button re-checks on demand.
            hasPlugin = EndfieldView.pluginInstalled(app)
            settings.extraSettings.endfieldPluginFixes = hasPlugin
        }
        .sheet(isPresented: $showShaderCacheAlert) {
            VStack(alignment: .leading, spacing: 12) {
                Text("alert.endfieldShaderCache.title")
                    .font(.headline)
                Text("alert.endfieldShaderCache.message")
                    .font(.callout)
                    .foregroundColor(.secondary)
                Text(String(format: NSLocalizedString("alert.endfieldShaderCache.status", comment: ""),
                            shaderCacheStatus
                                ?? NSLocalizedString("alert.endfieldShaderCache.status.absent", comment: "")))
                    .font(.caption)
                Text("alert.endfieldShaderCache.hint")
                    .font(.caption)
                    .foregroundColor(.secondary)
                HStack {
                    Spacer()
                    Button("button.Cancel") {
                        showShaderCacheAlert = false
                    }
                    .keyboardShortcut(.cancelAction)
                    Button("button.Clear") {
                        showShaderCacheAlert = false
                        clearShaderCache()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
            .frame(width: 380)
        }
        .alert("alert.endfieldShaderCache.result",
               isPresented: Binding(get: { shaderCacheResult != nil },
                                    set: { if !$0 { shaderCacheResult = nil } })) {
            Button("button.OK") {}
        } message: {
            Text(shaderCacheResult ?? "")
        }
    }

    // MARK: - Shader cache

    /// Deletes `hg_warm_up_once` so the game re-runs "Compiling Shader Cache" on next launch.
    func clearShaderCache() {
        if EndfieldShaderCache.isGameRunning(app) {
            shaderCacheResult = NSLocalizedString("alert.endfieldShaderCache.gameRunning", comment: "")
            return
        }
        switch EndfieldShaderCache.clear(in: app) {
        case .success(let removed):
            shaderCacheResult = removed
                ? String(format: NSLocalizedString("alert.endfieldShaderCache.success", comment: ""),
                         EndfieldShaderCache.gateKey)
                : NSLocalizedString("alert.endfieldShaderCache.absent", comment: "")
        case .failure(let error):
            shaderCacheResult = String(
                format: NSLocalizedString("alert.endfieldShaderCache.failure", comment: ""),
                error.localizedDescription)
        }
    }
}
