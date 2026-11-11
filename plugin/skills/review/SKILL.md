---
name: review
description: Fase 4 del flujo. Orquesta revisores independientes (code review, y según el triage diseño y seguridad, más resumen de decisiones y verificación de UI con Playwright) y consolida todo en review.md. Usar con /flow:review.
---

# Review del ticket → review.md

Coordinás revisores independientes que **no vieron cómo se escribió el código**. Vos no revisás: preparás el material, decidís qué revisores corren, juntás, consolidás y priorizás.

El criterio de cada revisión vive en las skills `review-code`, `review-design` y `review-security` del kit. Vos no lo repetís ni lo cambiás: solo decidís cuáles corren y con qué motor.

## 0. Ubicarte y cargar la config
1. Buscá `.ticket` en el directorio actual o sus padres → `$T`. Leé `.ticket`, `status.md`, `spec.md`, `plan.md` y `decisions.md`.
2. **Config del proyecto:** leé `.agent-workflow.md` de cada worktree, secciones "Revisión", "Calidad" (dev server) y "Datos sensibles". Defaults si falta una línea:
   - **Motor:** `opencode`. Configs viejas: si dicen "PR reviewer de OpenCode: no" y no tienen "Motor", usá `claude`.
   - **Modelo code review:** el de la config, o "Modelo del reviewer" en configs viejas; si no hay, el del agente.
   - **Reviewer de diseño:** sí. **Revisión de seguridad:** `auto`. **Modelos de diseño y seguridad:** los de la config, o los del agente.
   - **Escaneos de seguridad:** ninguno. **Guidelines de review:** `docs/review-guidelines.md`.
   - **Verificación de UI:** sí cuando el ticket toca interfaz.
   - Si el motor es `opencode` y `opencode` no está instalado o falta el agente (`opencode debug agents`), avisá y usá `claude`.
3. Para cada repo de `REPOS`, calculá la base del diff: `git -C $T/.wt/<repo> merge-base HEAD origin/HEAD` (si falla, la rama base de la config, o `main`).
4. **Qué se revisa:** lo commiteado más lo que está en staging (con "Commits en implement: stage", el default, el trabajo vive en staging hasta `/flow:ship`). Si hay cambios **sin stagear**, avisale al usuario antes de seguir: no entran en la revisión.
5. **Preparar el material**, por repo, en `$T/review-artifacts/` (fuera del repo):
   - `<repo>.diff` con `git -C $T/.wt/<repo> diff --cached <base>`.
   - Si la config tiene escaneos de seguridad: corré cada comando dentro del worktree y guardá la salida en `scan-<repo>.txt`. No muestres en el chat valores de secretos que aparezcan ahí.

## 1. Ronda 1, en paralelo
**a) Code review**, uno por repo. Siempre.
**b) Resumen de decisiones:** subagente `decisions-summarizer` con la ruta de `$T`. Siempre.
**c) Verificación de UI:** solo si el ticket toca interfaz y la config no la desactiva. Necesita la "URL para probar la UI" en `status.md` (o el dev server de la config) y el server levantado; si falta, pedíselo al usuario o salteá el paso dejándolo anotado. Subagente `ui-verifier` con la ruta de `$T`.

**Cómo lanzar un revisor** (vale para code, diseño y seguridad), guardando la salida en `$T/review-<tipo>-<repo>.md` (`<tipo>` = `code`, `design` o `security`):
- **Motor `opencode`**, desde el worktree, con el contexto adjunto porque está fuera del repo:
  ```bash
  cd "$T/.wt/<repo>" && opencode run --agent review-<tipo> -m <modelo de la config> \
    -f "$T/spec.md" -f "$T/plan.md" -f "$T/decisions.md" -f "$T/review-artifacts/<repo>.diff" [más adjuntos] \
    "Modo local. Worktree: $T/.wt/<repo>. Base: <base>. Guidelines: <ruta de la config>. Revisá el diff adjunto según tu skill." \
    > "$T/review-<tipo>-<repo>.md" 2>&1
  ```
- **Motor `claude`:** subagente `reviewer` indicándole la skill (`review-<tipo>`), el worktree, la base, la ruta de `$T` y qué archivos leer. Modelo: el de la config si es un modelo de Claude; si no, `sonnet` para code y `opus` para diseño y seguridad. Guardá su respuesta tal cual en el archivo.

## 2. Ronda 2: diseño y seguridad (según el triage)
Leé la última línea `TRIAGE:` de cada `review-code-<repo>.md` y decidí por repo:

- **Diseño** corre si "Reviewer de diseño" no es `no` **y** pasa cualquiera de estas: `diseño=sí` en el triage, el diff agrega archivos de código nuevos, o el diff tiene más de ~150 líneas de lógica.
- **Seguridad:**
  - `siempre` → corre. `no` → no corre.
  - `auto` → corre si pasa cualquiera de estas: `seguridad=sí` en el triage; el diff toca rutas o nombres sensibles (`auth`, `login`, `session`, `permission`, `role`, `token`, `password`, `crypto`, `middleware`, `migration`, `query`, `sql`, `upload`, `webhook`, `cors`, `config`, `.env.example`, `Dockerfile`, manifests o lockfiles de dependencias); un escaneo encontró algo; o el spec o la config marcan datos sensibles en el alcance del ticket.
  - **No dependas solo del triage:** si vos ves en el diff algo de esa lista y el triage dijo `no`, corré seguridad igual.
- Si la línea `TRIAGE` falta o no se entiende, corré las dos.

Lanzalas en paralelo con el mismo mecanismo de la ronda 1, adjuntando además `review-code-<repo>.md` (para que no repitan hallazgos) y, a seguridad, `scan-<repo>.txt` si existe.

## 3. Consolidar en `$T/review.md`
- **Veredicto:** listo para PR / necesita cambios.
- **Qué corrió:** por repo, qué revisores corrieron, con qué motor y modelo, y cuáles se saltearon y por qué (ej. "seguridad: salteada, triage no y el diff no toca rutas sensibles").
- **Bloqueantes:** lista única, sin duplicados entre revisores, con el origen de cada hallazgo (`code`, `DR-n`, `SR-n`, UI).
- **Importantes y menores.**
- **Diseño:** los hallazgos "en este PR" van con el resto; los "fuera de alcance" se listan aparte y se agregan a "Pendientes / bloqueos" de `status.md`.
- **Seguridad:** superficies revisadas (una línea) y lo que quedó "para verificar fuera".
- **Decisiones para validar:** las que el resumen marcó como implícitas o no documentadas.
- **Cobertura de ACs:** tabla AC → tarea → verificado por (test / UI / nada).
- Links a los `review-*-<repo>.md`, a `review-artifacts/` y a la evidencia de UI.

## 4. Cerrar
- Mostrale al usuario el veredicto, qué corrió y los bloqueantes. **No arregles nada sin que te lo pida**; si lo pide, volvé al protocolo de `/flow:implement`.
- Cuando lo apruebe: tildá "Review hecho" en `status.md`, `fase: ship` en el frontmatter, y recordale `/flow:ship`.
