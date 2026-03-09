import SwiftUI

// MARK: - StatusHUDView

/// A compact floating overlay that shows live KVM stream statistics.
/// The panel is draggable and can be dismissed via its close button or the toolbar toggle.
struct StatusHUDView: View {
    @EnvironmentObject var webRTCManager: WebRTCManager
    @EnvironmentObject var kvmDeviceManager: KVMDeviceManager

    @Binding var isVisible: Bool

    @State private var position: CGPoint = CGPoint(x: 16, y: 16)
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false

    var body: some View {
        GeometryReader { geometry in
            if isVisible {
                hudContent
                    .position(
                        x: clamp(position.x + dragOffset.width,
                                 low: 95, high: geometry.size.width - 10),
                        y: clamp(position.y + dragOffset.height,
                                 low: 10, high: geometry.size.height - 10)
                    )
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                isDragging = true
                                dragOffset = value.translation
                            }
                            .onEnded { value in
                                position = CGPoint(
                                    x: clamp(position.x + value.translation.width,
                                             low: 95, high: geometry.size.width - 10),
                                    y: clamp(position.y + value.translation.height,
                                             low: 10, high: geometry.size.height - 10)
                                )
                                dragOffset = .zero
                                isDragging = false
                            }
                    )
            }
        }
        .allowsHitTesting(isVisible)
    }

    // MARK: - HUD panel

    private var hudContent: some View {
        VStack(alignment: .leading, spacing: 5) {
            // Header: status dot + device name + close button
            HStack(spacing: 6) {
                Circle()
                    .fill(kvmDeviceManager.connectedDevice != nil ? Color.green : Color.red)
                    .frame(width: 7, height: 7)
                Text(kvmDeviceManager.connectedDevice?.name ?? "Disconnected")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button(action: { isVisible = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }

            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(height: 0.5)

            // Video stats — row 1
            HStack(spacing: 10) {
                statItem(
                    label: "FPS",
                    value: webRTCManager.inboundFps.map { String(format: "%.0f", $0) } ?? "—"
                )
                statItem(
                    label: "kbps",
                    value: webRTCManager.inboundVideoKbps.map { String($0) } ?? "—"
                )
                statItem(
                    label: "RTT",
                    value: webRTCManager.iceCurrentRoundTripTimeMs.map { "\($0)ms" } ?? "—"
                )
            }

            // Video stats — row 2
            HStack(spacing: 10) {
                statItem(
                    label: "Jitter",
                    value: webRTCManager.inboundVideoJitterMs.map { "\($0)ms" } ?? "—"
                )
                statItem(
                    label: "Decode",
                    value: webRTCManager.inboundVideoDecodeMs.map { "\($0)ms" } ?? "—"
                )
                statItem(
                    label: "Lost",
                    value: webRTCManager.inboundVideoPacketsLost.map { String($0) } ?? "—"
                )
            }

            // Resolution
            if let size = webRTCManager.videoSize, size.width > 0 {
                Text("\(Int(size.width))×\(Int(size.height))")
                    .font(.system(size: 9, weight: .regular, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.black.opacity(0.75))
                .shadow(color: .black.opacity(0.4), radius: 6, x: 0, y: 2)
        )
        .frame(width: 190)
        .opacity(isDragging ? 0.6 : 1.0)
        .animation(.easeInOut(duration: 0.12), value: isDragging)
    }

    private func statItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(1)
        }
    }

    private func clamp(_ value: CGFloat, low: CGFloat, high: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, low), high)
    }
}
