import Testing
import Foundation
import AtomicGraph
@_spi(Host) import AtomicCore
@_spi(Host) import AtomicUI
#if os(Windows)
import AtomicKit
#else
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
#endif

@Suite("NSHostingViewLifecycleAndReactiveTests")
@MainActor
struct NSHostingViewLifecycleAndReactiveTests {

    struct CounterView: View {
        @Binding var count: Int
        let label: String

        var body: some View {
            VStack(spacing: 8) {
                Text("\(label): \(count)")
                Button("Add") {
                    count += 1
                }
            }
            .frame(width: 250, height: 120)
        }
    }

    // 1. Montaje inicial del contenido
    @Test
    @MainActor
    func initialMountAndOutputs() {
        var count = 0
        let binding = Binding(get: { count }, set: { count = $0 })
        let view = CounterView(count: binding, label: "Initial")
        let hostingView = NSHostingView(rootView: view)

        #expect(hostingView.graphHost != nil)
        #expect(hostingView.graphHost?.isInstantiated == true)

        let fitted = hostingView.sizeThatFits(in: ProposedViewSize(width: 250, height: nil))
        #expect(fitted.width == 250.0)
        #expect(fitted.height == 120.0)
    }

    // 2. Actualización de estado después del montaje
    @Test
    @MainActor
    func stateUpdateAfterMount() {
        var count = 10
        let binding = Binding(get: { count }, set: { count = $0 })
        let hostingView = NSHostingView(rootView: CounterView(count: binding, label: "Count"))

        hostingView.layout()
        #expect(count == 10)

        // Mutar el estado
        count = 15
        hostingView.layout()
        #expect(count == 15)
    }

    // 3. Invalidación selectiva al cambiar rootView
    @Test
    @MainActor
    func rootViewChangeInvalidatesProperties() {
        var count = 1
        let binding = Binding(get: { count }, set: { count = $0 })
        let hostingView = NSHostingView(rootView: CounterView(count: binding, label: "A"))
        hostingView.layout()

        guard let host = hostingView.graphHost else {
            Issue.record("GraphHost missing")
            return
        }

        // Cambiar rootView
        hostingView.rootView = CounterView(count: binding, label: "B")
        #expect(host.invalidatedProperties.contains(ViewRendererHostProperties.rootView))

        hostingView.layout()
        let fitted = hostingView.sizeThatFits(in: ProposedViewSize(width: 250, height: nil))
        #expect(fitted.width == 250.0)
        #expect(fitted.height == 120.0)
    }

    // 4. Actualizaciones consecutivas
    @Test
    @MainActor
    func consecutiveUpdatesStable() {
        var count = 0
        let binding = Binding(get: { count }, set: { count = $0 })
        let hostingView = NSHostingView(rootView: CounterView(count: binding, label: "Loop"))

        for i in 1...10 {
            count = i
            hostingView.layout()
            let size = hostingView.sizeThatFits(in: ProposedViewSize(width: 250, height: nil))
            #expect(size.width == 250.0)
            #expect(size.height == 120.0)
        }
        #expect(count == 10)
    }

    // 5. Integración del ciclo de vida de la ventana
    @Test
    @MainActor
    func windowLifecycleIntegration() {
        let hostingView = NSHostingView(rootView: Text("In Window").frame(width: 300, height: 100))
        #if canImport(Darwin)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        #else
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        #endif

        #expect(hostingView.window == nil)
        window.contentView = hostingView
        #expect(hostingView.window === window)
    }

    // 6. Desmontaje y liberación de recursos
    @Test
    @MainActor
    func deinitInvalidatesGraphHost() {
        weak var weakHost: GraphHost?
        do {
            let hosting = NSHostingView(rootView: Text("Transient"))
            weakHost = hosting.graphHost
            #expect(weakHost != nil)
            #expect(weakHost?.isInvalidated == false)
        }
        // HostingView liberado -> GraphHost deinit -> invalidate()
        #expect(weakHost == nil || weakHost?.isInvalidated == true)
    }

    // 7. Eventos recibidos desde NSWindow y despacho a controles interactivos
    @Test
    @MainActor
    func eventRoutingFromWindow() {
        var clicked = false
        let button = Button("Click") {
            clicked = true
        }

        let hostingView = NSHostingView(rootView: button)
        hostingView.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        let downEvent = NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: CGPoint(x: 200, y: 150),
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 1,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 1.0
        )
        if let event = downEvent {
            hostingView.mouseDown(with: event)
        }
        #expect(!clicked)

        let upEvent = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: CGPoint(x: 200, y: 150),
            modifierFlags: [],
            timestamp: 0.1,
            windowNumber: 1,
            context: nil,
            eventNumber: 2,
            clickCount: 1,
            pressure: 0.0
        )
        if let event = upEvent {
            hostingView.mouseUp(with: event)
        }
        #expect(clicked)
    }

    // 9. Despacho a Toggle mutando @Binding reactivo
    @Test
    @MainActor
    func eventRoutingToToggleMutatesBinding() {
        var isOnState = false
        let binding = Binding(get: { isOnState }, set: { isOnState = $0 })
        let toggle = Toggle("Switch", isOn: binding)

        let hostingView = NSHostingView(rootView: toggle)
        hostingView.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        #expect(!isOnState)

        let pressEvent = NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: CGPoint(x: 200, y: 150),
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 1,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1.0
        )
        if let event = pressEvent {
            hostingView.mouseDown(with: event)
        }
        let upEvent = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: CGPoint(x: 200, y: 150),
            modifierFlags: [],
            timestamp: 0.1,
            windowNumber: 1,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 0.0
        )
        if let event = upEvent {
            hostingView.mouseUp(with: event)
        }
        #expect(isOnState)
    }

    // 10. Dibujo y rasterización en drawRect
    @Test
    @MainActor
    func drawRectInvokesRenderPass() {
        let view = Text("Render Frame").frame(width: 200, height: 50)
        let hostingView = NSHostingView(rootView: view)
        hostingView.layout()

        // Llamada a draw(_:) simulando WM_PAINT
        hostingView.draw(NSRect(x: 0, y: 0, width: 200, height: 50))
        let fitted = hostingView.sizeThatFits(in: ProposedViewSize(width: 200, height: nil))
        #expect(fitted.width == 200.0)
        #expect(fitted.height == 50.0)
    }

    // 8. Integración con Layout y ProposedViewSize
    @Test
    @MainActor
    func layoutMeasurementWithProposedViewSize() {
        struct FlexibleView: View {
            var body: some View {
                HStack(spacing: 0) {
                    Text("Left")
                    Spacer()
                    Text("Right")
                }
                .frame(width: 400, height: 60)
            }
        }

        let hostingView = NSHostingView(rootView: FlexibleView())
        let exactSize = hostingView.sizeThatFits(in: ProposedViewSize(width: 400, height: 60))
        #expect(exactSize.width == 400.0)
        #expect(exactSize.height == 60.0)

        let fitting = hostingView.fittingSize
        #expect(fitting.width >= 400.0)
        #expect(fitting.height >= 60.0)
    }

    // 11. Pipeline de rasterización Direct2D con DisplayList y contenido estructurado
    @Test
    @MainActor
    func direct2DDisplayListRasterizationPipeline() {
        let view = Text("Direct2D Text").frame(width: 320, height: 80)
        let hostingView = NSHostingView(rootView: view)
        hostingView.layout()

        // Verifica que la salida de DisplayList exista en el grafo
        #expect(hostingView.currentDisplayListOutput != nil)
        if let host = hostingView.graphHost,
           let weakDisplayList = hostingView.currentDisplayListOutput,
           let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) {
            #expect(!displayList.items.isEmpty)
            let first = displayList.items[0]
            #expect(first.payload == 1)
        } else {
            Issue.record("DisplayList output not resolved in graph")
        }

        // Simula ciclo WM_PAINT con draw
        hostingView.draw(NSRect(x: 0, y: 0, width: 320, height: 80))
        #expect(hostingView.sizeThatFits(in: ProposedViewSize(width: 320, height: 80)).width == 320.0)

        // Verifica que el contenido de DisplayList tenga .text estructurado
        if let host = hostingView.graphHost,
           let weakDisplayList = hostingView.currentDisplayListOutput,
           let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) {
            #expect(!displayList.items.isEmpty)
            let item = displayList.items[0]
            if case .text(let str, _, _, _, _, _, _, _, _) = item.content {
                #expect(str == "Direct2D Text")
            } else {
                Issue.record("Expected .text DisplayListContent in hosted Direct2D pipeline")
            }
        }
    }

    // 12. End-to-End Pipeline con Shapes y Layout en Direct2D DisplayList
    @Test
    @MainActor
    func endToEndDisplayListShapesAndReactivePipeline() {
        struct CardView: View {
            @Binding var isExpanded: Bool

            var body: some View {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.blue)
                    .frame(width: 200, height: 50)
            }
        }

        var expanded = false
        let binding = Binding(get: { expanded }, set: { expanded = $0 })
        let hostingView = NSHostingView(rootView: CardView(isExpanded: binding))
        hostingView.layout()

        // Primer pase de renderizado y lectura de DisplayList
        guard let host = hostingView.graphHost,
              let weakDL = hostingView.currentDisplayListOutput,
              let dl1: DisplayList = host.readWeakRootOutput(weakDL) else {
            Issue.record("Failed to read DisplayList output from graph")
            return
        }

        #expect(!dl1.items.isEmpty)
        var foundRoundedRect = false

        for item in dl1.items {
            if let content = item.content {
                switch content {
                case .roundedRect(let radius, _, _, _, _):
                    if radius == 12 { foundRoundedRect = true }
                default:
                    break
                }
            }
        }

        #expect(foundRoundedRect == true)

        // Simular ciclo de dibujo
        hostingView.draw(NSRect(x: 0, y: 0, width: 300, height: 200))
    }
}
