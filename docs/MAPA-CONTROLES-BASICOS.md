# Dependencias del núcleo de los controles básicos (Button, Toggle, Label)

Método: funciones de `SwiftUI` cuyo nombre empieza por `SwiftUI.Button`, `SwiftUI.Toggle` y `SwiftUI.Label` (incluidos sus estilos y modificadores; 54 funciones en total), con su cuerpo tomado del desensamblado (`phase7/swiftui.txt`) hasta la siguiente función. Cada llamada se cruza con los símbolos de `SwiftUICore` (`phase9/suicore_syms.txt`). Solo cuentan llamadas que resuelven a símbolos del núcleo. Parte de los cuerpos son grandes y mezclan ramas de varias plataformas: el filtro de paridad (macOS 15.8) se aplica después.

## Símbolos del núcleo que usan (ordenados por frecuencia)

| Familia | Símbolos (ejemplos) | Llamadas | Equivalente en SAGCore | Estado |
|---|---|---:|---|---|
| Constructor de vistas (`ViewBuilder`) | `buildBlock`, `buildExpression` | 12 | Ninguno: composición con `View` | **Hueco** (composición) |
| Condicionales de idioma (`StaticIf`, `InterfaceIdiom`, `WidgetInterfaceIdiom`, `ViewInputPredicate`) | `StaticIf…then`, `InterfaceIdiom…widget` | 10 | Ninguno | **Fuera de paridad** (iOS/widgets) |
| Estado y enlaces (`State`, `Binding`, `LocationBox`) | `State.wrappedValue` (get/set), `Binding.init`, `Binding.wrappedValue` | 22 | `State`, `Binding`, `StoredLocation` | **Parcial** (C5) |
| Modificadores (`ModifiedContent`, `View.modifier`, `_ViewModifier_Content`) | `ModifiedContent`, `View.modifier` | 7 | Ninguno | **Hueco** (sistema de modificadores) |
| Entorno (`EnvironmentValues`, `controlSize`, `Environment.Content`) | `EnvironmentValues.controlSize`, `subscript get` | 6 | `EnvironmentValues` | **Parcial** (C5) |
| Geometría (`GeometryProxy`, `EdgeInsets`, `Path(CGRect)`) | `GeometryProxy.environment`, `GeometryProxy.current`, `Path.init(CGRect)` | 5 | Ninguno (`LayoutSize`/`LayoutInsets` existen, sin `GeometryProxy` ni `Path`) | **Hueco** |
| Árbol de hijos (`_VariadicView.Tree`, `_VariadicView_Children`) | `Tree.init`, `Tree…content` | 2 | `DynamicContainer` (parcial) | **Parcial** (C4) |
| Transacciones | `Transaction.barrier` | 1 | `Transaction` (mínima) | **Parcial** (C9) |
| Semántica y accesibilidad (`Semantics`, `SemanticFeature`) | `Semantics.v`, `Semantics` metadatos | 3 | Ninguno | **Hueco** (accesibilidad, sin dueño) |
| Enlaces (`LinkDestination`) | `LinkDestination.open` | 3 | Ninguno | **Fuera de alcance** (control de enlace, no básico) |
| Concurrencia de actor (`assumeIsolated`, `MainActor`) | `assumeIsolated` | 1 | Política de Swift | No es del núcleo |

## Lectura

- **Para estos tres controles, el núcleo que hace falta es menos de lo que parecía**: estado y enlace (C5 ya los tiene), entorno (parcial), y composición de hijos (parcial).
- **Huecos reales que bloquean**: el sistema de modificadores (`ModifiedContent`, `View.modifier`), la geometría (`GeometryProxy`, `Path`), la composición con `ViewBuilder` (en SAGUI puede resolverse con el mismo mecanismo de Swift, a decidir), y la accesibilidad (sin dueño).
- **Fuera de paridad**: las ramas por idioma (`StaticIf`, `InterfaceIdiom`) y los enlaces. Según la regla de paridad, las ramas de iOS quedan como no-op explícito.
- **Límite del método**: los cuerpos grandes pueden incluir llamadas de otras funciones internas que no son del control. Por eso el listado es la unión de las 54 funciones, no un recuento exacto de lo que hace un control concreto.

## Siguiente paso

1. Decidir el dueño de los huecos: modificadores, geometría y accesibilidad.
2. Medir cada hueco en el desensamblado y en el oráculo (igual que el resto del núcleo).
3. Solo entonces escribir `Button`, `Toggle` y `Label` sobre SAGCore.

## Sistema de modificadores (medido, núcleo)

Funciones de `SwiftUICore` con `ModifiedContent` o `ViewModifier` en el nombre (1.012, sin metadatos ni witnesses). Sus llamadas a AttributeGraph se resuelven con la tabla de stubs (`core/stubs.txt`): **489 llamadas desde 164 funciones**.

| Llamada a AG | Llamadas | Equivalente y estado |
|---|---:|---|
| `CreateWeakAttribute` | 149 | Débiles (`WeakAttribute`): **Cubierta** |
| `CreateOffsetAttribute2` | 75 | Desplazamientos: **Parcial** |
| `SubgraphShouldRecordTree`, `SubgraphBeginTreeElement`, `SubgraphEndTreeElement` | 59 + 59 + 43 | Árbol de depuración: **Fuera de alcance v1** |
| `GraphGetValue` | 28 | Lectura: **Cubierta** |
| `GraphMutateAttribute` | 23 | Mutación de cuerpo: **Cubierta** |
| `MakeUniqueID` | 8 | Identidad de vista: **Hueco** |
| `GraphGetCurrentAttribute` | 7 | Atributo actual: **Cubierta** (`get-current-attribute`) |
| `GraphSetOutputValue` | 7 | Salida de regla con estado: **Cubierta** |
| `TypeGetKind`, `SubgraphApply` | 4 + 4 | Metadatos y aplicación de subgrafo: **Parcial / no del grafo** |

**Lectura**: los modificadores son sobre todo grafo ya cubierto. Los huecos reales son `MakeUniqueID` (identidad de vista); `GetCurrentAttribute` ya está cubierto. El árbol de depuración queda fuera de la v1 por decisión de alcance.

## Geometría (medido, núcleo)

Llamadas a AttributeGraph desde las funciones de `SwiftUICore` de `GeometryProxy` (43 funciones) y `Path` (453 funciones, por nombre demasiado amplio; se refina después).

| Llamada a AG | GeometryProxy | Path | Equivalente y estado |
|---|---:|---:|---|
| `WeakAttributeGetAttribute` | 20 | 2 | Débiles: **Cubierta** |
| `GraphGetInputValue` (lector explícito) | 10 | — | `inputValue(of:for:)`: **Cubierta** |
| `CreateWeakAttribute` | 6 | 7 | Débiles: **Cubierta** |
| `GraphGetWeakValue` | 4 | — | Débiles: **Cubierta** |
| `GraphGetValue` | — | 15 | Lectura: **Cubierta** |
| `GraphSetOutputValue` / `GraphGetOutputValue` | — | 5 / 3 | Salidas de regla: **Cubierta** |
| `GraphGetCurrentAttribute` | — | 3 | Atributo actual: **Cubierta** (`get-current-attribute`) |
| `GraphWithUpdate` | 1 | — | Patrón `clear`/`set`: **Parcial** (`withUpdate`, C10) |
| `SubgraphShouldRecordTree`, `BeginTreeElement` | — | 2 + 2 | Árbol de depuración: **Fuera de alcance v1** |

**Lectura**: la geometría depende casi toda de grafo ya cubierto. El único hueco común con los modificadores es `GetCurrentAttribute`. Falta además el tipo `Path` en SAGCore, que es modelo de dibujo (no de grafo) y hay que decidir si va al núcleo o a la plataforma.

## Accesibilidad y semántica (medido, núcleo)

Funciones de `SwiftUICore` con `Semantics`, `SemanticFeature` o `Accessibility` en el nombre: 2.439 funciones (amplio; se refina después). Llamadas a AttributeGraph: **23 desde 15 funciones**.

| Llamada a AG | Llamadas | Equivalente y estado |
|---|---:|---|
| `CompareValues` | 8 | Comparación de valores: **Cubierta** (`compare-values-*`) |
| `SubgraphShouldRecordTree`, `BeginTreeElement`, `EndTreeElement` | 3 + 3 + 3 | Árbol de depuración: **Fuera de alcance v1** |
| `GraphSetFlags` | 2 | Banderas de atributo: **Hueco** (igual que en el mapa del grafo) |
| `CreateWeakAttribute` / `WeakAttributeGetAttribute` | 2 + 2 | Débiles: **Cubierta** |

**Lectura**: la accesibilidad hace pocas llamadas al grafo; su dificultad real es el tamaño (2.439 funciones) y que no tiene dueño. Su único hueco de grafo es `SetFlags`, que ya está en la lista general.
