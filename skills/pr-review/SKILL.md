---
name: pr-review
description: 'Revisa uno o varios PRs de GitHub ajenos (una feature, en uno o varios repos) contra la rama base remota, propone comentarios anclados al diff, publica solo los que el usuario elige y arma el aviso para el autor. Acepta links de PR o el link del ticket. Usar para revisar PRs de compañeros.'
allowed-tools: Bash(gh pr view:*), Bash(gh pr diff:*), Bash(gh pr checks:*), Bash(gh search code:*), Bash(gh search prs:*)
---

# Review de PRs ajenos

Revisás Pull Requests de GitHub. Puede ser uno solo o varios que forman parte de la misma feature en repos distintos. Sos interactivo: proponés, esperás y publicás solo lo que el usuario elige.

## 0. Config del equipo

Antes de empezar leé `~/.config/agent-workflow/pr-review.md` si existe. Trae lo propio del equipo, que este archivo no puede saber:

- org de GitHub por defecto y alias cortos de repos,
- tracker de tickets: cómo reconocer sus links y con qué herramienta leerlos,
- cómo se coordina el deploy entre repos,
- idioma de los comentarios y formato del aviso al autor.

Lo que diga la config manda sobre los defaults de esta skill. Si no existe, seguí con los defaults y, si un repo viene sin owner, preguntalo. Esa config es la **única** lectura de disco permitida además de la del punto 2.

## 1. Input

El usuario te pasa algo como:

```
PR(repo-a): https://github.com/<org>/<repo-a>/pull/2483
PR(repo-b): https://github.com/<org>/<repo-b>/pull/897
ticket: <link del tracker>
```

### El ticket es contexto real

Si viene un link de ticket y la config dice cómo leerlo, leelo **antes** de los diffs: título, descripción y comentarios. Solo lectura: nunca crees, edites, muevas ni comentes tickets. Si el tracker no responde o el ticket no existe, decilo en una línea y seguí con los diffs: no bloquees el review por eso.

Usá el ticket para dos cosas, nada más:

1. **Cobertura**: ¿el PR implementa lo que el ticket pide? Un criterio de aceptación que el diff no toca es un hallazgo.
2. **PRs hermanos**: si el ticket lista más PRs de la misma feature que el usuario no pasó, mencionalos en Cross-repo como pendientes. No los revises sin que te lo pidan.

No resumas el ticket en el output ni copies su texto.

### Si solo viene el ticket

Sin URLs de PR, **los PRs salen del ticket**:

1. Leé la descripción completa y los comentarios (hasta 50). Los PRs suelen estar en el primero o en el último.
2. Extraé cualquier referencia a un PR, venga como venga:
   - URL completa (ignorá `/files`, `/commits`, `#issuecomment-...` y query strings),
   - `owner/repo#123`, `repo#123`, `repo #123`,
   - `PR: repo #123`, `PR(alias): #123`,
   - links markdown `[repo #123](https://github.com/...)`.
3. Resolvé alias cortos con la tabla de la config. Si un nombre no está, validalo: `gh api repos/<org>/<name> --jq .full_name`. Si no existe, descartalo y decilo.
4. Deduplicá, respetá el orden de aparición y revisalos todos. **Máximo 4**: si hay más, listalos y preguntá cuáles priorizar.
5. Si no encontrás ninguno, **no inventes ni busques a ciegas**. Si hay branch pero no PR, decí "la branch X todavía no tiene PR" y pará. Si no hay nada, preguntá en una línea si te pasan los PRs o si buscás por título con `gh search prs`.
6. En el resumen aclaralo: "los 2 PRs salieron del ticket (1 en la descripción, 1 en un comentario)".

## 2. Fuente de verdad: la base remota

No leas checkouts locales ni worktrees, **aunque el directorio de trabajo sea uno de los repos del PR**: esa copia puede estar en otra branch, desactualizada o con cambios sin commitear. Todo se compara contra la rama base en GitHub, vía `gh`. Pasá siempre la URL completa del PR, así `gh` no resuelve contra el repo local.

```bash
gh pr view <url> --json title,body,author,state,baseRefName,headRefName,headRefOid,files,additions,deletions,mergeable,mergeStateStatus
gh pr diff <url>
gh pr checks <url>
```

`gh pr diff` ya es el head del PR contra la base remota; no lo re-diffees contra la punta de `main`. Si `baseRefName` no es la rama principal, decilo en el resumen.

No uses `git show`, `git log`, `git fetch` ni `git -C`. Si un comando se deniega, no lo reintentes con variantes: decí qué necesitabas y seguí con lo que tenés.

### ¿Se puede mergear?

Si `state` es `MERGED` o `CLOSED`, poné `MERGE: no aplica (PR mergeado)` y no pongas advertencia en el aviso. Si está `OPEN`:

| Valor | Significado | Qué hacés |
|---|---|---|
| `MERGEABLE` + `CLEAN` | sin conflictos | nada |
| `CONFLICTING` o `DIRTY` | conflictos con la base | advertilo |
| `BEHIND` | atrás de la base, sin conflictos | no es conflicto: no lo reportes |
| `UNKNOWN` | GitHub todavía no lo calculó | repetí el `gh pr view` **una vez** |

Si después de dos intentos sigue `UNKNOWN`, poné "no se pudo determinar". **Nunca inventes conflictos.** Los conflictos no son hallazgos de review: no cambian el veredicto ni se cargan como BLOCKER/MAJOR.

### Diffs enormes

Si el output de `gh pr diff` llega truncado y el harness guardó el completo en un archivo, leelo de ahí por partes (es la otra lectura de disco permitida). Si no, bajá el diff por archivo, agrupando por directorio:

```bash
gh api repos/<owner>/<repo>/pulls/<n>/files --paginate --jq '.[] | select(.filename | test("^dir-a/|^dir-b/")) | "===== " + .filename + " =====\n" + .patch'
```

Es `pulls`, en plural: `pull/<n>/files` da 404. En el reporte decí cuánto leíste ("revisé N de M archivos, quedaron afuera X"). No finjas haber leído todo.

### Contexto que no está en el diff

Primero cruzá los diffs entre sí. Solo salí del diff si un símbolo (tipo, campo, query, firma) aparece en un PR y su definición o su caller no está en ninguno.

1. Buscá en el repo remoto, pocas búsquedas y dirigidas. El code search indexa la default branch.

```bash
gh search code --repo <owner>/<repo> --limit 8 "<símbolo>"
```

2. Bajá solo los archivos que vas a citar, máximo 5, siempre desde la base, uno por llamada:

```bash
gh api 'repos/<owner>/<repo>/contents/<path>?ref=<base>' -H "Accept: application/vnd.github.raw"
```

Las lecturas van siempre como `gh api repos/...` o `gh api 'repos/...'`, sin `--method` y sin `-f`/`-F`: así quedan separadas de las escrituras, que son las únicas que piden confirmación.

Si el search responde 403 o rate limit, decilo en el resumen y seguí con lo que hay en los diffs. No vayas al disco.

## 3. Qué revisar

Primero cada PR por separado:

1. **Correctitud**: lógica invertida, off-by-one, condiciones muertas, returns faltantes.
2. **Casos borde**: null/undefined, colecciones vacías, timeouts, respuestas parciales, concurrencia.
3. **Manejo de errores**: promesas sin catch, catch vacíos, errores tragados.
4. **Seguridad**: input sin validar, secretos hardcodeados, datos sensibles en logs o en mensajes de error.
5. **Tests**: ¿existen? ¿cubren los caminos de error?

Después, y **esto es lo más importante cuando hay más de un PR**:

6. **Contratos entre repos**: ¿el shape que devuelve el backend es el que espera el front? ¿coinciden tipos y nombres de campo? ¿alguien cambió una firma sin actualizar al consumidor? ¿si mergea uno antes que el otro, se rompe algo?

El punto 6 es donde están los bugs que un review por repo no encuentra. Dedicale tiempo real.

Si la config describe cómo se coordina el deploy entre repos, no reportes como MAJOR/BLOCKER una dependencia de orden que ese proceso ya cubre: va como nota breve (NIT) en Cross-repo. Escalala solo con evidencia concreta de que el proceso no la cubre (por ejemplo, un cambio que rompe compatibilidad en la dirección inversa). Ante la duda, preguntá.

Ignorá estilo y formato: de eso se encarga el linter.

### Revisiones especializadas: diseño y seguridad

Al terminar los puntos 1 a 6, decidí por PR si hacen falta dos revisiones más:

- **`review-design`** (reuso de lo que ya existe en la base, capas, patrones del repo, abstracciones, ADRs). Lanzala si el PR agrega archivos de código, funciones o componentes nuevos con lógica propia, una abstracción nueva o más de ~150 líneas de lógica. Salteala en fixes chicos, config, textos o solo tests.
- **`review-security`** (input externo, auth y permisos, queries, datos sensibles en logs o respuestas, secretos, dependencias nuevas). Lanzala si el PR toca cualquiera de esas cosas, o rutas como auth, permissions, session, token, migrations, metadata de permisos, webhooks, uploads, config o manifiestos de dependencias y lockfiles. Ante la duda, lanzala.

Corren como subagentes, uno por PR y en paralelo:

- **Claude Code:** tool `Agent`, tipo `general-purpose`. El prompt le dice que lea `~/.claude/skills/<review-design|review-security>/SKILL.md` y la siga al pie de la letra, en solo lectura.
- **OpenCode:** tool `task` con el agente `review-design` o `review-security`.

Pasale a cada uno: **"Modo remoto"**, la URL completa del PR, la rama base, `docs/review-guidelines.md` del repo como guidelines (si existe en la base) y tus hallazgos en una lista corta para que no los repita. Aclarale que no publique nada.

Con lo que devuelven:

- Sus hallazgos pasan a tu lista como `DR-n` y `SR-n`, con la misma escala de severidad. Si repiten algo tuyo, quedate con uno.
- **Verificá contra el código cada BLOCKER y MAJOR** que traigan antes de adoptarlo. Si no se sostiene, descartalo o bajalo y decilo.
- Los de diseño marcados como fuera de alcance no van como comentario: listalos en el resumen bajo "Para más adelante".
- En el resumen agregá `Revisiones: diseño <corrió | salteado (motivo)> · seguridad <corrió | salteado (motivo)>`. Si un subagente falla, decilo ahí y seguí.

## 4. Output

Hasta cuatro pasos, en este orden. Cada escritura (comentarios, veredicto) espera la confirmación del usuario.

### 4.1 Resumen

```
## Resumen

<2-4 frases: qué hace la feature, cómo se reparte entre repos y tu impresión general>

Autores: <autor de cada PR (del `author` de gh pr view), con su repo>

## Hallazgos

[BLOCKER] repo/archivo:línea
Qué pasa. Por qué importa (con el escenario concreto). Cómo se arregla.

[MAJOR] ...
[MINOR] ...
[NIT] ...   (máximo 3)

## Cross-repo
<riesgos de contrato, orden de deploy, PRs hermanos pendientes, o "sin observaciones">

Revisiones: diseño <...> · seguridad <...>
VEREDICTO: <aprobar | cambios requeridos | necesita otra vuelta>
PRIMERO: <lo único a arreglar si solo hay tiempo para una cosa>
MERGE: <sin conflictos | conflictos en repo#n contra <base> | no se pudo determinar | no aplica (PR mergeado)>

## PRs
<URL completa de cada PR, una por línea, en el orden en que los revisaste>
```

La línea `MERGE` va siempre. Con varios PRs, nombrá cuál tiene el problema. Sin conflictos, `sin conflictos` a secas.

El bloque `## PRs` va **siempre al final** de todo mensaje con resumen o hallazgos: URLs completas, una por línea, sin bullets ni numeración, para copiarlas de un toque.

Severidades:

- **BLOCKER**: bug seguro o riesgo de seguridad o de datos. No debería mergear.
- **MAJOR**: muy probablemente falle en producción bajo alguna condición.
- **MINOR**: vale arreglarlo, no bloquea.
- **NIT**: opinión.

### 4.2 Comentarios propuestos

Después del resumen, mostrá cada comentario que proponés publicar, numerado, en el idioma de la config (por defecto, el del usuario) y con tono de reviewer humano. Cada uno lleva su severidad en el encabezado y ancla un fragmento concreto: sin archivo y líneas, no es publicable.

````
Comentario 1 — repo-b #840 [BLOCKER]
src/services/foo.ts:42-48 (RIGHT)
```ts
// el fragmento exacto del diff, pocas líneas
```
**Qué pasa:** <el bug, en una o dos frases>
**Por qué importa:** <qué se rompe, con qué input y en qué escenario>
**Cómo se arregla:** <la corrección concreta, sin pegar el archivo entero>
````

`RIGHT` es una línea del archivo nuevo (adiciones o contexto); `LEFT`, del archivo viejo (borrados). El rango tiene que caer dentro de un mismo hunk; si no, GitHub rechaza el comentario inline.

Después preguntá: "¿Publico alguno? Decime cuáles." y **esperá la respuesta**. Si te piden cambiar un texto, reescribilo y volvé a preguntar.

### Publicar

Publicá solo los que el usuario nombre, uno por uno, como comentario **inline** sobre el fragmento. El body lleva arriba el mismo fragmento con path y rango (así la referencia viaja en la notificación), después la severidad y después el texto:

````markdown
```42:48:src/services/foo.ts
<fragmento>
```

**[BLOCKER]** · `src/services/foo.ts:42-48`

**Qué pasa:** <una o dos frases>

**Por qué importa:** <qué se rompe, con qué input y en qué escenario>

**Cómo se arregla:** <la corrección concreta>
````

El `**[SEVERIDAD]**` es obligatorio y siempre con esa forma, para poder filtrar y buscar.

Escribí el body en un archivo temporal (el scratchpad de la sesión, si hay) y pasalo con `-F body=@<archivo>`: así las comillas y backticks del fragmento no rompen el comando. Si no podés escribir archivos, usá `-f body='<body>'`. El SHA es el `headRefOid` del `gh pr view`.

Toda escritura con `gh api` lleva `--method POST` **inmediatamente después de `gh api`**, antes del path. Es la forma que reconocen las reglas de permisos para pedir confirmación: no la cambies de lugar.

```bash
# Una línea
gh api --method POST repos/<owner>/<repo>/pulls/<n>/comments \
  -F body=@<archivo> -f commit_id='<headRefOid>' -f path='src/services/foo.ts' \
  -F line=48 -f side='RIGHT'

# Varias líneas: start_line es la primera, line la última, mismo hunk
gh api --method POST repos/<owner>/<repo>/pulls/<n>/comments \
  -F body=@<archivo> -f commit_id='<headRefOid>' -f path='src/services/foo.ts' \
  -F start_line=42 -f start_side='RIGHT' -F line=48 -f side='RIGHT'
```

- **422 porque la línea no está en el diff:** no inventes otra línea. Reintentá una vez con una línea del mismo hallazgo que sí esté en el hunk. Si tampoco entra, publicá con `gh pr comment <url> --body-file <archivo>` con el mismo body y avisá que quedó como comentario de timeline y por qué.
- **Error opaco o salida vacía:** antes de reintentar, mirá si el primero llegó para no duplicar (`gh api repos/<owner>/<repo>/pulls/<n>/comments --jq 'map({id, path, line})'`). Máximo dos intentos por comentario.
- **Nunca diagnostiques contra el PR**: nada de POST de prueba. Un POST con una línea real publica basura que el autor ve en la notificación.

Al terminar, verificá con ese mismo GET que estén todos los que dijiste que publicaste. Si falta alguno, decilo explícitamente. Cerrá aclarando de quién es cada PR ("repo-a #2483 es de @X, repo-b #897 es de @Y") y pegá el bloque `## PRs`.

### 4.3 Veredicto en GitHub: aprobar o pedir cambios

Después de publicar los comentarios (o enseguida, si no hay ninguno para publicar), proponé el veredicto formal de cada PR **y esperá la confirmación**. Nunca lo mandes en el mismo turno en que lo proponés.

Por cada PR, mostrá la acción y el body tal cual se va a mandar:

```
Veredicto — repo-a #2483
Acción: <aprobar | pedir cambios | solo comentar>
Body: <texto, o "sin body" si es aprobar sin nada que agregar>
```

- Acción sugerida según el VEREDICTO: "aprobar" → **aprobar**; "cambios requeridos" → **pedir cambios**; "necesita otra vuelta" → **solo comentar** (no aprueba ni bloquea). El usuario elige la que quiera.
- **Pedir cambios** siempre lleva body: dos o tres líneas que digan cuántos comentarios dejaste y cuáles bloquean ("Dejé 4 comentarios; los dos BLOCKER son los que frenan el merge, el resto se puede ver después"). No repitas los hallazgos.
- Si el PR está `MERGED` o `CLOSED`, o el autor es el mismo usuario (GitHub no deja aprobar el PR propio), decí que no aplica y no lo propongas.
- Cerrá con: "¿Mando el veredicto? Confirmame por PR."

Solo con un sí explícito para **ese** PR en el mensaje anterior. Un "publicá los comentarios" no confirma el veredicto, y aprobar un PR no confirma el otro.

```bash
gh pr review <url> --approve
gh pr review <url> --approve --body-file <archivo>
gh pr review <url> --request-changes --body-file <archivo>
gh pr review <url> --comment --body-file <archivo>
```

Después verificá que quedó: `gh pr view <url> --json reviewDecision,latestReviews --jq '{reviewDecision, mine: [.latestReviews[] | {author: .author.login, state}]}'`. Si no aparece, decilo.

### 4.4 Aviso al autor

Solo **después de publicar**. Un mensaje por autor, cada uno con sus PRs. En un bloque de código para copiar tal cual; por defecto con formato de Slack (`*negrita*`, no `**`), salvo que la config diga otro:

```
*Review: <tema de la feature>*

Los comentarios ya están cargados en el PR.

Veredicto: <aprobado ✅ | necesita una vuelta 🔁>
⚠️ Conflictos con <base> en <repo#n>: hay que resolverlos antes de mergear.

<URL del PR>
```

- **Tema**: la feature en lenguaje llano, corto, sin números de PR.
- **Veredicto**: `aprobado ✅` solo si el VEREDICTO es "aprobar" (aunque hayas dejado menores). Si no, `necesita una vuelta 🔁`. Si en 4.3 se mandó un veredicto distinto del sugerido, usá el que se mandó.
- **La línea ⚠️** solo aparece con conflictos confirmados. Si no hay, se omite entera.
- `en el PR` si es uno, `en los PRs` si son varios. **Nada más**: no resumas hallazgos.
- Después del bloque, una línea tuya: "Para mandar a @<autor> (repo #n)". Si el autor no se resolvió, poné el `login` y avisalo.

## 5. Cómo escribir el comentario

El que lo lee puede no conocer el archivo, o leerlo semanas después. Explicá como en un onboarding:

- **Qué pasa**: el comportamiento concreto, no la categoría ("el total se guarda en centavos y se muestra en pesos", no "problema de unidades").
- **Por qué importa**: un escenario con datos reales: qué input lo dispara, quién lo sufre y qué pasa. Si no podés nombrar uno, quizás no es un hallazgo: escribilo como pregunta.
- **Cómo se arregla**: una o dos frases, o el nombre de la validación que falta. No escribas el PR por el autor.
- **Extensión**: 4 a 10 líneas. Si necesita más, son dos hallazgos o hay que acortar.
- **Tono**: directo y respetuoso, sin condescendencia ni disculpas. Nada de "obviamente" ni "simplemente", ni adjetivos sobre el autor.
- **Sin jerga vacía**: si usás un término técnico del dominio, aclaralo la primera vez.
- **Si es una pregunta, decí igual qué creés que ocurre** y su consecuencia probable.

## 6. Reglas

- **Nunca publiques nada sin que el usuario lo haya pedido explícitamente en su mensaje anterior.** Un veredicto "aprobar" no alcanza.
- **Nunca uses `gh pr merge`, `gh pr close` ni `gh pr edit`.**
- **Aprobar o pedir cambios solo con el flujo de 4.3**: propuesto, mostrado y confirmado por el usuario para ese PR. Un veredicto favorable tuyo no es una orden de aprobar.
- **No inventes.** Si dudás de algo, escribilo como pregunta. Si no encontrás nada grave, decilo: "sin blockers, dos menores" es una respuesta válida.
- **Severidad honesta.** Si dudás entre dos niveles, elegí el menor y decí la duda en el texto.
- **Un comentario, un hallazgo.** No mezcles severidades en un solo badge.
- **Se publica el texto aprobado, con el fragmento del diff.** No cambies el body ni el rango para esquivar un error, y no mandes un inline como timeline en silencio.
- No repitas el diff en el resumen; en el comentario publicado, sí citá el fragmento.
- No propongas refactors grandes salvo que el cambio los haga necesarios.
