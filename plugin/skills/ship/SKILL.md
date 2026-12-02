---
name: ship
description: Fase 5 del flujo. Redacta los PRs de cada repo del ticket a partir de spec, plan, decisions y review, los muestra para aprobar, commitea lo que quedó en staging con tu aprobación y delega el push y la creación de PRs al subagente shipper (Haiku). Usar con /flow:ship.
disable-model-invocation: true
---

# Ship: commit, push y PRs

Vos redactás (requiere criterio) y hacés el commit; el subagente `shipper` pushea y crea los PRs (es mecánico y barato). Nada se commitea ni se pushea sin que el usuario lo apruebe.

## 0. Ubicarte y cargar la config
1. Buscá `.ticket` en el directorio actual o sus padres → `$T`. Leé `.ticket`, `status.md`, `spec.md`, `plan.md`, `decisions.md` y `review.md` si existe.
2. **Config del proyecto:** leé `.agent-workflow.md` de cada worktree, secciones "Tickets" (referencia en el PR, cómo escribir en una tarea, actualizar la tarea, links de PR en la tarea, mover la tarea, etiquetas según el diff), "Git" (formato de commit, commits en implement, rama base) y "Pull requests" (título, idioma, draft, secciones del cuerpo). Defaults si falta: título `<ID>: <resumen>`, español, draft sí, rama base = default del remoto.
3. Chequeos previos (avisá y preguntá si alguno falla, no frenes en seco):
   - "Review hecho" tildado en `status.md`. Si no, recomendá `/flow:review` primero.
   - `gh auth status` OK y cada repo tiene remoto en GitHub.
   - Cambios en staging: con "Commits en implement: stage" (el default) es lo esperado, se commitean en el paso 3. Cambios **sin stagear**: mostrálos y preguntá si entran al PR o se dejan afuera.

## 1. Promover decisiones a ADRs (antes de los PRs)
Las decisiones que sobreviven al ticket no se pueden quedar en la carpeta del ticket: van al repo como ADR. Saltealo si la config dice "Proponer ADRs al hacer ship: no".

1. Repasá `plan.md` (Decisiones de arquitectura, Challenge) y `decisions.md`. Proponé un ADR solo para decisiones que **un futuro ticket necesitaría conocer**: modelo de datos, contratos entre servicios, elección de tecnología o librería, patrones que se van a repetir, integraciones externas, restricciones de seguridad o de datos. **No** para detalles de implementación locales.
2. Mostrale al usuario la lista: título de una línea, repo donde iría y de dónde sale (D-n, sección del plan). Él elige cuáles van. También puede no ir ninguno.
3. Por cada ADR elegido, en el worktree del repo correspondiente (`$T/.wt/<repo>`):
   - Carpeta: la de la config (default `docs/decisions/`). Si no existe, creala con un `README.md` que tenga el título "Decisiones de arquitectura" y una tabla índice: Nº | Título | Estado | Fecha.
   - Número: el siguiente al mayor existente, con 4 dígitos (`0001`, `0002`…). Archivo `NNNN-titulo-en-kebab.md`, con esta estructura: título `# NNNN. Título`, y debajo Estado (aceptada / reemplazada por NNNN / deprecada), Fecha, Ticket (ID y link a la tarea si hay: `SOURCE_URL` o `ISSUE_URL`), y las secciones Contexto, Decisión, Alternativas consideradas y Consecuencias. Corto: media página como máximo.
   - Si reemplaza a un ADR vigente, marcá el viejo como "reemplazada por NNNN" y actualizá el índice.
   - Agregá la fila al índice.
   - Si la decisión cambia algo general del proyecto (stack, principios, arquitectura), proponé también la línea a actualizar en `CLAUDE.md`.
4. Stageá los ADRs en el worktree, así entran en el commit del paso 3 y en el mismo PR (en modo `por-tarea`, van en un commit aparte de tipo `docs`). Mencionalos en la sección Decisiones del cuerpo del PR.

## 2. Redactar un PR por repo → `$T/pr-<repo>.md`
- **Título:** según la config.
- **Cuerpo:** las secciones de la config. Default:
  - **Qué cambia:** 3-6 bullets de este repo.
  - **Por qué:** 1-2 líneas desde el spec.
  - **Decisiones:** las relevantes de `plan.md` y `decisions.md`, con link a esta parte del ticket si hay más.
  - **Cómo probar:** pasos concretos, desde los ACs y el plan de testing.
  - **Checklist:** tests, lint, ACs cubiertos (según `review.md`).
- **Vínculo con la tarea**, según "Referencia en el PR" de la config:
  - Issue de GitHub (`ISSUE` con valor): en el repo del issue (`ISSUE_REPO`), `Closes #<ISSUE>`; en los demás repos, `Refs <owner>/<ISSUE_REPO>#<ISSUE>`.
  - Otra plataforma (`SOURCE_URL` sin `ISSUE`): lo que diga la config; default, una línea `Ticket: <SOURCE_URL>`.
  - Sin issue ni link: nada.
- **Multi-repo:** dejá un placeholder `<!-- related-prs -->` al final; el shipper lo completa con los links de los otros PRs.
- Nunca incluyas secretos, datos sensibles ni rutas locales de la máquina.

Mostrale al usuario el título y cuerpo de cada PR y **esperá su aprobación** (puede pedir cambios).

## 3. Commit (solo con aprobación)
El shipper nunca commitea: si queda algo sin commitear, frena. Por cada worktree con cambios en staging:
1. Proponé el mensaje con el formato de commit de la config: uno por repo por defecto, o varios si el Log de `status.md` muestra grupos de tareas que se revisan mejor por separado. Mostrá el mensaje y `git diff --cached --stat`.
2. Commiteá solo cuando el usuario lo apruebe. Si quiere revisar el diff él mismo antes, frená ahí: el ship se retoma cuando vuelva.
3. Nunca agregues trailers de atribución (`Co-Authored-By` y similares).

## 4. Sincronizar con la rama base (antes del push)
El shipper no mergea ni rebasea: esto lo hacés vos, y nunca sin avisar. Por cada worktree:
1. `git fetch origin <base>` y simulá el merge sin tocar nada: `git merge-tree --write-tree --name-only HEAD origin/<base>`. Contá cuántos commits está detrás la branch.
2. Si está al día o mergea sin conflictos, decíselo al usuario y no mergees (salvo que lo pida). Igual revisá si la base trae cambios que afecten la feature aunque no conflictúen (ej. una constante o lista que la feature usa, una migración con el mismo schema o timestamp posterior) y mencionálos.
3. Si hay conflictos, **antes de mergear** mostrale al usuario:
   - qué trae la base en los archivos en conflicto (commits/PRs, en una línea cada uno);
   - por cada archivo en conflicto, la resolución que proponés (quedarte con un lado, combinar ambos, adaptar el cambio de la base a tu código) y por qué;
   - cambios de la base que alteran el comportamiento de la feature aunque no conflictúen, y si implican tocar algo más (doc, tests, constantes);
   - la estrategia: merge de `origin/<base>` en la branch por defecto (no reescribe commits ni requiere force push); rebase solo si el usuario lo pide.
   - **Remarcá en negrita lo crítico**: conflictos en lógica de negocio (no solo imports o formato), resoluciones donde se descarta código de algún lado, cambios de la base que modifican el alcance de la feature, migraciones o contratos entre repos afectados.
4. Mergeá solo con su aprobación. Después corré los chequeos de tipos y tests del área (sección "Calidad" de la config) y compará contra las fallas preexistentes de la base.
5. Reportá lo que se hizo en el merge: archivos resueltos y cómo, cambios extra que hiciste, resultado de los chequeos. Anotalo en el Log de `status.md`.

## 5. Delegar al subagente `shipper`
Pasale en el prompt, por repo: ruta del worktree, branch, rama base, título, ruta de `pr-<repo>.md` y si es draft. Más la ruta de `$T`. El shipper pushea, crea los PRs, completa los PRs relacionados y te devuelve las URLs.

## 6. Actualizar la tarea de origen
No lo saltees: si la tarea no muestra los PRs, nadie fuera del ticket llega al código. Solo aplica si `.ticket` tiene `SOURCE_URL` o `ISSUE` y "Actualizar la tarea" no es `no`. Escribí con lo que diga "Cómo escribir en una tarea"; si nombra una skill adaptadora, cargala y seguí sus reglas de plataforma.
1. **Links de PR** ("Links de PR en la tarea"):
   - `descripción`: releé la tarea justo antes de editar. Al principio de la descripción va este bloque, seguido de una línea en blanco:
     ```
     PR (<repo>): <url>      (una línea por repo; "PR: <url>" si es uno solo)
     Branch: <branch>
     ```
     Si la descripción ya empieza con ese bloque, reemplazalo (URLs nuevas, repos que falten); el resto queda idéntico. Re-ship con los mismos PRs no cambia nada.
   - `comentario`: el mismo bloque como comentario.
   - Si la plataforma no deja editar la descripción (bloqueada, truncada, sin permisos), comentalo y avisá.
2. **Stage** ("Mover la tarea"): si define un destino para `ship`, movela ahí. Nunca hacia atrás: si ya está en ese stage o más adelante, no la toques.
3. **Etiquetas** ("Etiquetas según el diff"): por cada repo, `git diff --name-only <base>...HEAD` y mapeá cada archivo con la regla de la config de ese repo. Las etiquetas resultantes que la tarea no tenga se agregan conservando las que ya tiene (nunca saques ninguna). Archivos que no matchean ninguna ruta: si parecen deployables (una app o servicio nuevo), avisá y preguntá qué etiqueta va, en vez de inventarla.
4. **Modo** ("Actualizar la tarea"): `preguntar` (default) → mostrá el bloque y el stage destino y esperá el OK; `automático` → hacelo y mostrá lo que quedó.
5. Si una escritura falla, decilo en una línea e imprimí el texto para pegarlo a mano. Anotá en el Log de `status.md` qué se actualizó.

## 7. Cerrar
- En `status.md`: agregá una sección **PRs** con la URL de cada uno, tildá "PR abierto", `fase: qa` en el frontmatter y línea en el Log.
- Pasale al usuario un mensaje corto para Slack, para pedir review al equipo, en un bloque de código (nunca blockquote) para que lo copie tal cual. Formato:
  ```
  :eyes: Review: <título de la tarea> → <SOURCE_URL o ISSUE_URL>
  • <repo>: <URL del PR>
  • <repo>: <URL del PR>
  <una línea opcional solo si hace falta: orden de deploy u otra dependencia entre PRs>
  ```
  Título y link salen de la tarea de origen (sin link, solo el título). Sin resumen de la feature: eso está en los PRs.
- Recordale que cuando los PRs se mergeen corra `ticket done` para sacar los worktrees y archivar el ticket.
