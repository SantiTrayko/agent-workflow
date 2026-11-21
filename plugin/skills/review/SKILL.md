---
name: review
description: Fase 4 del flujo. Orquesta revisores independientes en paralelo (code review, y según el diff diseño y seguridad, más resumen de decisiones y verificación de UI con Playwright), verifica los hallazgos graves contra el código y consolida todo en review.md. Usar con /flow:review.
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

## 1. Decidir qué corre, mirando el diff
Antes de lanzar nada, por repo, con `<repo>.diff` y `git -C $T/.wt/<repo> diff --cached --stat <base>`:

- **Code review:** siempre.
- **Diseño** corre si "Reviewer de diseño" no es `no` **y** el diff agrega archivos de código nuevos o tiene más de ~150 líneas de lógica.
- **Seguridad:**
  - `siempre` → corre. `no` → no corre.
  - `auto` → corre si pasa cualquiera de estas: el diff toca rutas o nombres sensibles (`auth`, `login`, `session`, `permission`, `role`, `token`, `password`, `crypto`, `middleware`, `migration`, `query`, `sql`, `upload`, `webhook`, `cors`, `config`, `.env.example`, `Dockerfile`, manifests o lockfiles de dependencias); un escaneo encontró algo; o el spec o la config marcan datos sensibles en el alcance del ticket.
- **Resumen de decisiones:** subagente `decisions-summarizer` con la ruta de `$T`. Siempre.
- **Verificación de UI:** solo si el ticket toca interfaz y la config no la desactiva. Necesita la "URL para probar la UI" en `status.md` (o el dev server de la config) y el server levantado; si falta, pedíselo al usuario o salteá el paso dejándolo anotado. Subagente `ui-verifier` con la ruta de `$T`.

Anotá qué se salteó y por qué: va a "Qué corrió".

## 2. Lanzar todo junto
Code, diseño, seguridad, `decisions-summarizer` y `ui-verifier` arrancan en paralelo, en el mismo paso. Ninguno recibe la salida de otro revisor: los duplicados se resuelven al consolidar. Seguridad recibe además `scan-<repo>.txt` si existe.

**Cómo lanzar un revisor** (vale para code, diseño y seguridad), guardando la salida en `$T/review-<tipo>-<repo>.md` (`<tipo>` = `code`, `design` o `security`) y su duración en `$T/review-artifacts/durations.txt`:
- **Motor `opencode`**, desde el worktree, con el contexto adjunto porque está fuera del repo:
  ```bash
  cd "$T/.wt/<repo>" && s=$(date +%s) && opencode run --agent review-<tipo> -m <modelo de la config> \
    -f "$T/spec.md" -f "$T/plan.md" -f "$T/decisions.md" -f "$T/review-artifacts/<repo>.diff" [más adjuntos] \
    "Modo local. Worktree: $T/.wt/<repo>. Base: <base>. Guidelines: <ruta de la config>. Revisá el diff adjunto según tu skill." \
    > "$T/review-<tipo>-<repo>.md" 2>&1; echo "<tipo> <repo> $(( $(date +%s) - s ))s" >> "$T/review-artifacts/durations.txt"
  ```
- **Motor `claude`:** subagente `reviewer` indicándole la skill (`review-<tipo>`), el worktree, la base, la ruta de `$T` y qué archivos leer. Modelo: el de la config si es un modelo de Claude; si no, `sonnet` para code y `opus` para diseño y seguridad. Guardá su respuesta tal cual en el archivo, y como duración la que reporta el subagente al terminar (o la diferencia entre el lanzamiento y la respuesta).

**Red de seguridad (TRIAGE):** cuando termina cada `review-code-<repo>.md`, leé su última línea `TRIAGE:`. Si dice `diseño=sí` o `seguridad=sí` para algo que no lanzaste y la config no lo desactiva, lanzalo en ese momento con el mismo mecanismo y anotalo en "Qué corrió" ("lanzado por TRIAGE"). Si la línea falta o no se entiende, no lances nada extra (ya decidiste con el diff): marcá el code review de ese repo como **incompleto** en "Qué corrió" y preguntale al usuario si lo volvés a correr.

## 3. Consolidar en `$T/review.md`
**Antes de listar un BLOCKER o MAJOR** de cualquier revisor, confirmalo contra el código del worktree: abrí el archivo y la línea, seguí el escenario que describe y comprobá que pase. Si no se sostiene, bajalo de severidad o descartalo, y anotalo en "Ajustes al consolidar". Nunca subas la severidad sin evidencia nueva del código o de los datos. MINOR y NIT pasan sin verificar.

- **Veredicto:** listo para PR / necesita cambios.
- **Qué corrió:** por repo, una tabla `Revisor | Motor / modelo | Duración | Hallazgos crudos | Verificados | Nota`. Crudos: los `[BLOCKER|MAJOR|MINOR|NIT]` (o `DR-n` / `SR-n`) del `review-*-<repo>.md`. Verificados: los que quedan en review.md después de deduplicar y verificar. Debajo, el tamaño del diff por repo (`git -C $T/.wt/<repo> diff --cached --shortstat <base>`: archivos, líneas agregadas y borradas) y los revisores salteados, lanzados por TRIAGE o incompletos, con el motivo (ej. "seguridad: salteada, el diff no toca rutas sensibles").
- **Ajustes al consolidar:** hallazgos bajados de severidad, descartados o fusionados por duplicados, con el motivo (hallazgo → qué cambió → por qué).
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
