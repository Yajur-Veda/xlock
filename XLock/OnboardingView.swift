import SwiftUI
import Combine

struct OnboardingView: View {
    @EnvironmentObject var lockState: LockState
    @EnvironmentObject var preferences: Preferences

    let onComplete: () -> Void

    @State private var dryRunStatus: (ok: Bool, message: String)?
    @State private var copiedReset = false
    private let timer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Image(systemName: "lock.rectangle.on.rectangle.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(preferences.appAccent.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to X Lock")
                        .font(.title2.bold())
                    Text("Two quick permissions and you're ready to botsit safely.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                OnboardingStepCard(
                    stepNumber: 1,
                    title: "Accessibility",
                    detail: "Allows X Lock to intercept and block keyboard & mouse input.",
                    granted: lockState.accessibilityGranted,
                    buttonTitle: "Open Accessibility",
                    action: {
                        InputGuard.requestPermissions()
                        PermissionHelper.openAccessibilitySettings()
                    }
                )

                OnboardingStepCard(
                    stepNumber: 2,
                    title: "Input Monitoring",
                    detail: "Allows the low-level event tap to shield your active session.",
                    granted: lockState.inputMonitoringGranted,
                    buttonTitle: "Open Input Monitoring",
                    action: {
                        InputGuard.requestPermissions()
                        PermissionHelper.openInputMonitoringSettings()
                    }
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button("Run Pre-Lock Health Check") {
                        lockState.recheckPermissions()
                        let result = InputGuard.dryRunCheck()
                        dryRunStatus = (result.ok, result.reason)
                    }
                    .buttonStyle(.bordered)

                    if let status = dryRunStatus {
                        Label(status.message, systemImage: status.ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(status.ok ? .green : .orange)
                    }
                }

                Text("Clear Glass works immediately with just these two. Screen Recording (Live Glass) and Camera (Intruder Photo) are optional in Settings.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                if !lockState.allPermissionsReady && preferences.hasPreviouslyGrantedPermissions {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                            .foregroundStyle(.orange)
                        Text("Updated X Lock? If System Settings already shows them ON, toggle them OFF → ON or reset:")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                        Spacer()
                        Button(copiedReset ? "Copied!" : "Copy Reset Cmd") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("tccutil reset All com.shubhranshgupta.xlock", forType: .string)
                            copiedReset = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedReset = false }
                        }
                        .font(.caption2)
                    }
                    .padding(8)
                    .background(Color.orange.opacity(0.12))
                    .cornerRadius(8)
                }
            }

            Spacer()

            HStack {
                Button("Skip for Now") {
                    onComplete()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Spacer()

                Button("Continue to X Lock") {
                    onComplete()
                }
                .buttonStyle(.borderedProminent)
                .tint(preferences.appAccent.color)
                .disabled(!lockState.allPermissionsReady)
            }
        }
        .padding(24)
        .frame(width: 520, height: 420)
        .preferredColorScheme(preferences.appTheme.colorScheme)
        .onAppear { lockState.recheckPermissions() }
        .onReceive(timer) { _ in
            lockState.recheckPermissions()
        }
    }
}

private struct OnboardingStepCard: View {
    let stepNumber: Int
    let title: String
    let detail: String
    let granted: Bool
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(granted ? Color.green.opacity(0.2) : Color.secondary.opacity(0.15))
                    .frame(width: 30, height: 30)
                if granted {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                } else {
                    Text("\(stepNumber)")
                        .font(.caption.bold())
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }

            Spacer()

            if granted {
                Text("Granted")
                    .font(.caption.bold())
                    .foregroundStyle(.green)
            } else {
                Button(buttonTitle, action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(12)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(10)
    }
}
