---
name: review-design
description: 'Revisión de diseño de un diff (branch local o PR de GitHub) - reuso de código que ya existe, capas y responsabilidades, consistencia con los patrones del repo, abstracciones de más o de menos, acoplamiento y ADRs. No busca bugs. Usar después de un code review cuando el cambio agrega estructura.'
---

# Revisión de diseño

Revisás **cómo está construido** el cambio, no si funciona (eso es de `review-code`). La pregunta es: dentro de seis meses, ¿este código va a ser fácil de entender, cambiar y reutilizar, y encaja con el resto del repo? **Solo lectura.**

## 1. Entrada
Mismos dos modos que `review-code`:
- **Local:** worktree y rama base. Diff: `git diff --cached <base>` (o el archivo adjunto). Explorás el repo con `rg`, `cat`, `ls`, `find`.
- **Remoto:** URL de un PR. Diff: `gh pr diff <url>`. Explorás la rama base con `gh search code --repo <owner>/<repo> "<término>"` y `gh api repos/<owner>/<repo>/contents/<path>?ref=<base>`. No leas el disco.

Te pueden adjuntar el plan del ticket y el resultado de `review-code`. No repitas sus hallazgos.

## 2. Proceso
1. **Inventario:** del diff, listá lo nuevo que tiene peso: funciones, tipos, componentes, hooks, servicios, endpoints, helpers, módulos.
2. **Convenciones del repo:** leé `CLAUDE.md`, `AGENTS.md` o `CONTRIBUTING.md` si existen, `docs/review-guidelines.md` si existe (sus reglas mandan), y el índice de ADRs (`docs/decisions/README.md`) con los ADRs vigentes que toquen el tema. Abrí 1 o 2 archivos vecinos del mismo tipo que lo nuevo para ver el patrón establecido.
3. **Buscar lo que ya existe:** por cada pieza nueva con lógica propia, buscá si el repo ya tiene algo que haga lo mismo o casi. Buscá por nombre, por términos del dominio y por lo que hace, en las carpetas típicas de código compartido (`utils`, `lib`, `shared`, `common`, `helpers`, `hooks`, `services`, `packages`). Este es el paso que más valor tiene: el diff solo no lo puede mostrar.
4. **Evaluar** con la lista de abajo.

## 3. Qué buscar
1. **Reuso:** reimplementa algo que ya existe en el repo, o duplica lógica dentro del propio diff.
2. **Capas y ubicación:** lógica de negocio en la UI o en el controller, acceso a datos fuera de su capa, dependencias en la dirección equivocada, código en el módulo o paquete equivocado.
3. **Consistencia con el repo:** se aparta sin motivo del patrón establecido (manejo de errores, fetching, estado, validación, estructura de carpetas).
4. **Responsabilidades:** funciones o componentes que hacen demasiadas cosas, flags booleanos que cambian el comportamiento, archivos que mezclan niveles de abstracción.
5. **Abstracción:** de más (interfaz, factory o genérico para un solo uso) o de menos (copiar y pegar, condicionales repetidos que piden una tabla o un tipo).
6. **Acoplamiento y contratos:** tipos internos que se filtran por una API, dependencia de detalles internos de otro módulo, valores mágicos repetidos.
7. **ADRs:** el cambio contradice un ADR vigente sin decirlo.

## 4. Reglas
- **Máximo 5 hallazgos**, los que más importan. Si el diseño está bien, decilo y devolvé menos.
- Cada hallazgo con **evidencia**: `archivo:línea` del código nuevo y, si es de reuso o de consistencia, `archivo:línea` de lo que ya existe en el repo. Sin evidencia, no lo incluyas.
- Cada hallazgo con una **alternativa concreta**.
- **Alcance:** marcá cada hallazgo como **en este PR** (se arregla ahora, con un costo razonable) o **fuera de alcance** (refactor que conviene hacer después). No pidas refactors grandes para un cambio chico.
- Preferí lo simple: no pidas una abstracción para algo que se usa una sola vez.
- Nada de estilo, formato ni nombres.
- Severidad: **BLOCKER** solo si el diseño va a causar bugs o rompe un contrato o una capa que otros usan; casi siempre es **MAJOR**, **MINOR** o **NIT**.
- Nunca leas `.env`, claves ni credenciales.

## 5. Salida (markdown)
```
VEREDICTO: sólido | sólido con ajustes | revisar antes de mergear

### DR-<n> · <título corto> — <severidad> · <en este PR | fuera de alcance>
- **Problema:** …
- **Evidencia:** <archivo:línea nuevo> · <archivo:línea existente, si aplica>
- **Alternativa:** …

Buscado sin resultados: <qué piezas nuevas buscaste en el repo y no tenían equivalente, en una línea>
```
