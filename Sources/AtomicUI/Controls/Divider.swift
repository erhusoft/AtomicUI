@_spi(Host) import AtomicCore

/// A visual element that can be used to separate other content (`SwiftUI.Divider`).
public struct Divider: _RemoveGlobalActorIsolation, View {
    public init() {}

    public var body: some View {
        _AxisDivider()
    }
}
