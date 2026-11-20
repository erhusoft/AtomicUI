# Mapa de llamadas: SwiftUI (capa de UI de Apple) → AttributeGraph

Fuente: `NativeAttributeGraphBackendProbe/phase7/swiftui.txt` (desensamblado de la imagen `SwiftUI`, macOS 15.8). Los recuentos son llamadas reales (`bl j__AG…`), no nombres. Cobertura: `docs/` del núcleo (`MAPA-CORE-MOTOR.md`) y oráculo `NativeProbe` (139 escenarios iguales a Apple).

Por qué importa: SwiftUI llama al grafo 5.944 veces. Un control que use una de estas llamadas sin tener su equivalente en SAGCore se rompería en silencio. Antes de portar cualquier control, cada llamada de la lista tiene que estar en una de estas columnas: **cubierta** (equivalente en SAGCore/motor y con escenario de oráculo), **parcial** (cubierta en parte), o **hueco** (no existe; bloquea los controles que la usen).

## Llamadas (orden por recuento)

| Llamada | Recuento | Equivalente en SAGCore / motor | Oráculo | Estado |
|---|---:|---|---|---|
| `GraphGetValue` | 3.138 | `value(of:)` | `direct-edge-*`, `dynamic`, `cut` | **Cubierta** |
| `GraphSetOutputValue` | 458 | `StatefulRule` (`SetOutputValue`) | `stateful-no-write-cut`, `stateful-has-value-and-revert` | **Cubierta** |
| `GraphGetOutputValue` | 284 | `context.hasValue` / valor previo | `stateful-has-value-and-revert` | **Cubierta** |
| `GraphClearUpdate` | 257 | `Graph.clearUpdate()` | `clear-set-update*` | **Cubierta** |
| `GraphCreateOffsetAttribute2` | 256 | offsets (`makeOffset…`) | `offset-*` (5 escenarios) | **Parcial** (faltan tamaños `0x10`/`0x20`/`0x30`) |
| `GraphSetUpdate` | 253 | `Graph.setUpdate()` | `clear-set-update*` | **Cubierta** |
| `GraphGetWeakValue` | 178 | `WeakAttribute.value` | `weak-attribute-in-rule`, `weak-attribute-outside-rule` | **Cubierta** |
| `CreateWeakAttribute` | 144 | `WeakAttribute(…)` | `weak-*` | **Cubierta** |
| `GraphSetFlags` | 130 | `setFlags(_:for:)` (motor) | `set-flags-bit3-and-mask`, `set-flags-high-bits`, `cc-create-…-flags-scoped` (bits 0 a 7) | **Cubierta** (125 llamadas en SwiftUICore: 40 con valor constante cubiertos; 84 con valor calculado cubiertos por el mecanismo bit a bit) |
| `GraphGetCurrentAttribute` | 107 | `Graph.currentAttribute` (motor) | `get-current-attribute` | **Cubierta** |
| `SubgraphSetCurrent` | 94 | `withSubgraph` (`SetCurrent`) | `subgraph-*` | **Parcial** |
| `SubgraphGetCurrent` | 89 | `Subgraph.current` | `subgraph-*` | **Parcial** |
| `WeakAttributeGetAttribute` | 77 | `WeakAttribute.attribute` | `weak-*` | **Cubierta** |
| `GraphMutateAttribute` | 47 | `mutateBody(of:as:invalidating:)` | `mutate-body-and-invalidate-value` | **Cubierta** |
| `GraphGetAttributeGraph` | 44 | `graph` de un atributo | `shared-context-ids` | **Cubierta** |
| `GraphSetValue` | 38 | `setValue(_:for:)` | `direct-edge-*` | **Cubierta** |
| `GraphGetFlags` | 31 | — | — | **Hueco** |
| `SubgraphIsValid` | 29 | `isValid` | `subgraph-*` | **Cubierta** |
| `GraphCurrentAttributeWasModified` | 27 | `Graph.currentAttributeWasModified` (motor) | `current-attribute-was-modified`, `current-attribute-was-modified-invalidate` | **Cubierta** |
| `SubgraphGetGraph` | 23 | `graph` de un subgrafo | `shared-context-subgraphs` | **Cubierta** |
| `GraphMakeUniqueID` | 22 | — (identidad propia de SAGCore) | — | **No necesario** (política de la UI) |
| `TupleElementOffset` | 21 | — (metadatos de tipo, no del grafo) | — | **No necesario** |
| `SubgraphAddChild` | 20 | `addChild` | `subgraph-add-child-*`, `subgraph-dynamic-reorder` | **Cubierta** |
| `GraphGetInputValue` | 20 | `inputValue(of:for:)` | `get-input-value-explicit-reader` | **Cubierta** |
| `SubgraphCreate` | 16 | `makeSubgraph` | `subgraph-*` | **Cubierta** |
| `GraphHasDeadlinePassed` | 15 | — (asíncrono, fuera de C10) | — | **Hueco** (asíncrono) |
| `GraphGetAttributeInfo` | 14 | — | — | **Hueco** |
| `GraphSetDeadline` | 12 | — (asíncrono) | — | **Hueco** (asíncrono) |
| `SubgraphInvalidate` | 10 | `invalidate` | `invalidate-in-rule` | **Cubierta** |
| `GraphGetAttributeSubgraph` | 9 | — | — | **Hueco** |
| `GraphAddInput` | 9 | — (dentro de `value(of:)`) | — | **Parcial** |
| `SubgraphCreate2` | 6 | `makeSubgraph` con padre secundario | `subgraph-add-child-secondary-parent*` | **Parcial** |
| `GraphGetDeadline` | 6 | — (asíncrono) | — | **Hueco** (asíncrono) |
| `GraphGetCounter` | 6 | `counter(for:)` | `get-counter*` | **Cubierta** |
| `GraphAnyInputsChanged` | 6 | `anyInputsChanged(excluding:)` | `any-inputs-changed*` | **Cubierta** |
| `CompareValues` | 5 | `Comparison` (`0x103`/`0x102`) | `compare-values-*` | **Cubierta** |
| `SubgraphRemoveObserver` | 4 | — | — | **Hueco** |
| `SubgraphRemoveChild` | 4 | `removeChild` | `subgraph-remove-child*` | **Cubierta** |
| `GraphRegisterDependency` | 4 | — | — | **Hueco** |
| `GraphCancelUpdate` | 4 | — | — | **Hueco** |
| `GraphWithUpdate` | 3 | `GraphHost.withUpdate` (patrón clear/set) | `clear-set-update*` (el patrón, no la API) | **Parcial** |
| `GraphStopProfiling`, `GraphStartProfiling`, `GraphResetProfile`, `GraphArchiveJSON`, `AddNamedTraceEvent` | 3 + 1 + 2 + 3 + 2 | — (trazas y perfiles: fuera de alcance) | — | **No necesario** |
| `GraphInvalidateAllValues` | 2 | — | — | **Hueco** |
| `GraphGetValueState` | 2 | — | — | **Hueco** |
| `TreeValueGetValue`, `SubgraphShouldRecordTree`, `SubgraphIsAncestor`, `SubgraphAddObserver` | 1 cada una | — | — | **Hueco** (árbol y observadores) |
| `GraphSetIndirectAttribute`, `GraphCreateIndirectAttribute`, `GraphPrefetchValue`, `GraphInvalidateValue`, `GraphCancelUpdateIfNeeded` | 1 cada una | `makeIndirect` parcial | `indirect-*` | **Parcial / Hueco** |

## Lectura

- **Cubiertas** (la mayor parte de las 5.944 llamadas): lectura y escritura de valores, reglas con estado, `clear`/`set` de actualización, débiles, subgrafos básicos, `anyInputsChanged`, `compareValues`, contadores y mutación de cuerpo.
- **Huecos que bloquean controles**: `GraphSetFlags`/`GraphGetFlags` (130 y 31 llamadas), `GraphGetCurrentAttribute` (107), `GraphCurrentAttributeWasModified` (27), y `GraphGetAttributeInfo`, `RegisterDependency`, `CancelUpdate`, `InvalidateAllValues`, `GraphGetValueState`, `GetAttributeSubgraph`. Son las que hay que entender antes de portar un control que las use.
- **Huecos asíncronos** (`Deadline`, `HasDeadlinePassed`): fuera de C10 por decisión de diseño; un control que dependa del plazo de render no se puede portar todavía.
- **No necesarios**: trazas, perfiles, archivado, identidad única y metadatos de tipo.

## Siguiente paso

1. Entender cada **hueco que bloquea** en el desensamblado: qué hace, con qué argumentos y en qué control aparece (con direcciones).
2. Decidir por cada uno: portar al motor (si es mecánico), implementar en SAGCore (si es política), o evitar el control que la necesita.
3. Solo entonces escribir el primer control.
