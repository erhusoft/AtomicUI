# Diseño SAGUI (capa de UI sobre SAGCore)

Estado: diseño, sin código. Fuentes [O]: `SwiftUICore/DISENO-FRONTERA-CORE-UI.md` (reparto por componente), `NativeAttributeGraphBackendProbe/core/` (inventario de SwiftUI y gestos). `[?]` = no medido o no decidido.

## 1. Alcance
- Dentro: controles concretos (botón, interruptor, lista, selector, desplazamiento, navegación, pestañas, deslizador, paso, campo de texto, formulario, etiqueta, separador, progreso, menú), escenas (`App`, `Scene`, `WindowGroup`), la integración con la plataforma (ventana, entrada, render real, texto e imagen nativos) y los gestos concretos.
- Fuera: todo lo que ya está en SAGCore (vistas primitivas, grafo, entorno, preferencias, layout, lista de dibujo, animación lineal).

## 2. Qué pide la frontera [O]
- Apple no define en su núcleo los controles (`Button`, `Toggle`, `List`, `Picker`, `ScrollView`, `NavigationStack`, `TabView`, `Slider`, `Stepper`, `TextField`, `Form`, `Label`, `Divider`, `ProgressView`, `Menu`, `WindowGroup`, `Scene`, `App`): no aparecen como símbolos en `SwiftUICore`. Son de `SwiftUI`.
- El binario de `SwiftUI` sí contiene los gestos concretos (`DragGesture` 405 líneas, `GestureState` 276 y `Gesture` 5358 en `phase9/swiftui_syms_dem.txt`).

## 3. Decisiones
- **D1. Controles compuestos, no primitivos**: cada control se construye con vistas de SAGCore (`Rectangle`, `Text`, `HStack`, `ZStack`, `Image`, estado). SAGUI no añade atributos ni reglas propias del grafo: solo describe vistas. Así el control hereda corte, layout y lista de dibujo ya medidos.
- **D2. Escenas y ventanas sobre `ViewRenderer`**: una escena es un `GraphHost` más un `ViewRenderer` de plataforma. El contrato `ViewRenderer` (C10) no tiene tipos de plataforma; SAGUI lo implementa para Windows.
- **D3. Plataforma detrás de interfaces**: texto (medida y composición) e imagen se piden a una interfaz de plataforma (`TextBackend`, `ImageBackend`), con una implementación headless para pruebas. Esto mantiene el núcleo libre de plataforma, como en la frontera.
- **D4. Gestos según Apple**: el motor de gestos (grafo de gestos, subgrafos, atributos indirectos, `TapGesture`, `ExclusiveGesture`, `SimultaneousGesture`) va en SAGCore, como en `SwiftUICore`. Los gestos concretos (`DragGesture`, `LongPressGesture`, `SequenceGesture`) van en SAGUI, como en `SwiftUI` [O, DISENO-FRONTERA-CORE-UI.md, fila «Gestos»].
- **D5. Plataforma principal Windows ARM64**: el render real debe funcionar ahí. La tecnología de render no está decidida (§5).

## 4. Pruebas previstas (TDD, en orden)
1. Un botón compuesto de vistas de SAGCore se mide y se dibuja con el host headless, y su área de toque coincide con su marco.
2. Un interruptor cambia su estado de vista al recibir una entrada simulada, con la entrada llegando por la interfaz de plataforma headless.
3. Una lista con 20.000 filas renderiza solo las visibles (desplazamiento sin recursión).
4. Una ventana (`WindowGroup`) crea un `GraphHost` y un renderer de plataforma y se destruye sin dejar nodos (principio 2).
5. Un arrastre (`DragGesture`) actualiza un estado de vista y provoca un render.

## 5. Decisiones abiertas (para el dueño)
- **G1. Motor de gestos: decidido según Apple.** Motor en SAGCore; gestos concretos en SAGUI. Corrige la propuesta anterior (motor en SAGUI), que no coincidía con el binario de Apple. Pendiente: diseñar el motor de gestos en SAGCore como paso propio, con su mapa de llamadas.
- **G2. Tecnología de render en Windows**: cómo dibujar de verdad (por ejemplo Direct2D, o un canvas propio). Sin esto no hay ventana real; la prueba headless sí funciona.
- **G3. Texto**: composición real de texto (fuentes, saltos de línea) en Windows. Hace falta una interfaz de plataforma antes de la primera ventana.
- **G4. Alcance de la primera versión**: qué controles entran primero. Propuesta: botón, interruptor, etiqueta, lista y campo de texto.

## 6. Alcance de paridad (regla)
- **Objetivo de paridad**: SwiftUI de macOS 15.8. Toda afirmación de paridad (controles, layout, gestos, animación) se refiere a ese binario y a sus oráculos.
- **iOS** (UIKit, gestos táctiles, rutas de iOS) queda **fuera de paridad**. No se supone que coincide con macOS.
- **Windows** no tiene paridad medida de comportamiento de controles. Ahí solo entran el backend de render y lo específico de la plataforma.
- **No-op de iOS**: se permite solo donde un camino compartido necesite el punto de enganche. Cada no-op va marcado como «fuera de paridad (macOS 15.8)», describe el comportamiento que deja de existir, y una prueba comprueba que el camino no-op no se ejecuta en los caminos soportados. Evitar escribir código de iOS cuando no hace falta.
- **Mapas de referencia**: `docs/MAPA-SWIFTUI-MOTOR.md` (llamadas al grafo) y `docs/MAPA-SWIFTUI-CORE.md` (dependencias no de grafo). Cada control debe cubrir solo las partes del núcleo que usa, según esos mapas.
