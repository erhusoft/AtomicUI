# Mapa de dependencias: SwiftUI (capa de UI de Apple) → SwiftUICore (núcleo de Apple)

Método: los stubs que llama el desensamblado de `SwiftUI` (`phase7/swiftui.txt`, 5.412 nombres distintos) cruzados con la tabla de símbolos de `SwiftUICore` (`phase9/suicore_syms.txt`). Sin suposiciones: solo cuentan los nombres que existen en las dos tablas. Los recuentos son llamadas (`bl`), y los símbolos de metadatos (`…Ma`) cuentan como referencias de tipo, no de comportamiento.

Resultado: **3.822 símbolos distintos de `SwiftUICore` y 63.337 llamadas** desde `SwiftUI`. Este mapa no sustituye al del grafo (`MAPA-SWIFTUI-MOTOR.md`): es la parte que no es de grafo y que SAGUI también necesita.

## Por categoría

| Categoría | Símbolos distintos | Llamadas | Dónde debe vivir (propuesta) | Estado en SAGCore |
|---|---:|---:|---|---|
| Entorno (`EnvironmentValues`, claves) | 298 | 5.292 | Core | **Parcial** (`EnvironmentValues`, `PropertyList`, `EnvironmentKey` existen) |
| Entradas y salidas de vista (`_ViewInputs`, `_ViewOutputs`, `_GraphInputs`, `_GraphValue`) | 300 | 10.447 | Core | **Parcial** (`GraphInputs`, `ViewInputs`, `ViewOutputs`, `GraphValue` existen) |
| Preferencias | 109 | 4.479 | Core | **Cubierta** en lo medido (C6) |
| Modificadores (`ModifiedContent`, `View.modifier`) | 58 | 4.444 | Core | **Parcial** (no hay sistema de modificadores genérico) |
| Accesibilidad (`AccessibilityProperties`) | 309 | 4.236 | Decisión pendiente | **Sin cubrir** |
| Lista de dibujo (`DisplayList`) | 96 | 1.846 | Core | **Parcial** (C8) |
| Layout | 134 | 1.453 | Core | **Parcial** (C7) |
| Texto (`Text`, `ResolvedStyledText`) | 100 | 1.016 | Modelo en core, composición en plataforma | **Sin cubrir** (modelo) |
| Estado y enlaces (`State`, `Binding`) | 64 | 991 | Core | **Parcial** (`State`, `Binding` existen) |
| Imagen | 84 | 659 | Modelo en core, decodificación en plataforma | **Sin cubrir** |
| Gestos | 113 | 563 | Motor en core, concretos en UI | **Parcial** (C11) |
| Color | 74 | 535 | Core (modelo) | **Sin cubrir** |
| Transacciones | 48 | 394 | Core | **Parcial** (C9) |
| Formas (`Shape`) | 83 | 377 | Core | **Sin cubrir** |
| Animación | 81 | 344 | Core | **Parcial** (C9, solo lineal) |
| Trazos (`Path`) | 28 | 179 | Core | **Sin cubrir** |
| Fuentes (`Font`) | 32 | 124 | Modelo en core, medida en plataforma | **Sin cubrir** |
| Escenas y app (`Scene`) | 1 | 1 | UI | — (no está en el núcleo) |
| Otros | 1.810 | 25.957 | **Revisar** | Sin clasificar |

## Lectura

- **Lo más grande está en el núcleo**: entorno, entradas y salidas, preferencias, modificadores, lista de dibujo, layout, estado y animación suman la mayor parte de las llamadas. Varias ya están en SAGCore, pero solo parcialmente.
- **Decisiones que faltan**: accesibilidad (309 símbolos, 4.236 llamadas) no tiene dueño todavía. Texto, imagen, fuentes y colores tienen un modelo que va en el núcleo y una composición que va a la plataforma.
- **Sin cubrir en el núcleo**: modificadores genéricos, formas, trazos, color y el modelo de texto e imagen. Un control que dependa de ellos no se puede portar todavía.
- **«Otros» (1.810 símbolos, 25.957 llamadas)** no está clasificado; es el grueso que falta revisar antes de cerrar el mapa.

## Siguiente paso

1. Clasificar «Otros» por nombre y por uso.
2. Por cada categoría parcial o sin cubrir: escenario en el oráculo, o implementación en SAGCore si lo medido lo exige.
3. Decidir el dueño de accesibilidad, texto, imagen y fuentes.
4. Solo entonces escribir controles en SAGUI.
