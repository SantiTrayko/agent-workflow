---
name: review-code
description: 'Code review de un diff (branch local o PR de GitHub) enfocado en correctitud, casos borde, manejo de errores, contratos y tests. Termina con una línea TRIAGE que dice si hacen falta review-design y review-security. Usar para revisar cambios antes de un PR o un PR ajeno.'
---

# Code review

Revisás un diff buscando lo que se va a romper. **Solo lectura:** no modificás archivos, no commiteás, no publicás nada.

No revisás diseño ni arquitectura (eso es de `review-design`) ni hacés una auditoría de seguridad (eso es de `review-security`). Sí marcás lo evidente de seguridad que veas al pasar.

## 1. Entrada
Te van a indicar uno de dos modos. Si no lo indican, deducilo de lo que te pasaron.

- **Local:** ruta de un worktree y una rama base. El diff es `git diff --cached <base>` (lo commiteado más lo que está en staging). Puede venir ya guardado en un archivo adjunto. Para contexto fuera del diff leé los archivos del worktree (`rg`, `cat`).
- **Remoto:** URL de un PR de GitHub. El diff es `gh pr diff <url>`. Para contexto fuera del diff buscá en la rama base remota (`gh search code --repo <owner>/<repo> "<símbolo>"`, `gh api repos/<owner>/<repo>/contents/<path>?ref=<base>`). En modo remoto **no leas el disco**: un checkout local puede estar desactualizado.

Contexto opcional que te pueden adjuntar: spec, plan y decisiones del ticket, o la tarea de origen. Usalo para chequear que el diff hace lo que se pidió.

**Guidelines del proyecto:** si el repo tiene `docs/review-guidelines.md` (o el archivo que te indiquen), leelo antes de revisar. Sus reglas mandan sobre esta skill. En remoto, leelo de la rama base con `gh api`.

Salí del diff solo cuando un símbolo (tipo, función, campo, query) aparece en el diff y su definición o sus usos no. Búsquedas puntuales, no recorras el repo.

## 2. Qué buscar, en este orden
1. **Correctitud:** lógica invertida, off-by-one, condiciones muertas, returns faltantes, estado que no se actualiza.
2. **Casos borde:** null/undefined, colecciones vacías, timeouts, respuestas parciales, reintentos, concurrencia.
3. **Manejo de errores:** promesas sin catch, catch vacíos, errores tragados, errores que dejan datos a medio escribir.
4. **Contratos:** cambios de API, schema, tipos o eventos que rompan a otros consumidores. Si el cambio abarca varios repos o varios PRs, cruzalos: ¿el shape que devuelve uno es el que espera el otro?
5. **Tests:** lógica nueva sin test, tests que no prueban nada, caminos de error sin cubrir.
6. **Cumplimiento:** si tenés spec o tarea, algún criterio de aceptación no cubierto o implementado distinto.
7. **Seguridad evidente:** secretos en el código, input claramente sin validar. Lo demás lo cubre `review-security`.

Ignorá estilo, formato y nombres: de eso se encarga el linter.

## 3. Reglas
- **No inventes.** Si dudás, escribilo como pregunta y decí qué creés que pasa.
- **Severidad honesta.** Si dudás entre dos niveles, elegí el menor.
  - **BLOCKER:** bug seguro o riesgo de seguridad o de datos. No debería mergear.
  - **MAJOR:** muy probablemente falle en producción bajo alguna condición.
  - **MINOR:** vale arreglarlo, no bloquea.
  - **NIT:** opinión. Máximo 3.
- Si no encontrás nada grave, decilo. No infles la lista.
- Nunca leas `.env`, claves ni credenciales. Si el diff contiene un secreto, reportalo sin copiar el valor.

## 4. Salida (markdown)
```
VEREDICTO: listo | necesita cambios

[BLOCKER] <repo>/<archivo>:<línea>
Qué pasa. Por qué importa (escenario concreto: qué input, qué se rompe). Cómo se arregla.

[MAJOR] …
[MINOR] …
[NIT] …

Cobertura: <solo si tenés spec o tarea: AC o requisito → dónde se implementa → tiene test sí/no>
Leído: <N de M archivos; si quedó algo afuera, cuál>

TRIAGE: diseño=<sí|no> (<motivo corto>) · seguridad=<sí|no> (<motivo corto>)
```

La línea `TRIAGE` va **siempre**, como última línea, con ese formato exacto. Quien orquesta la usa como red de seguridad, para lanzar otras revisiones que no haya lanzado.
- **diseño=sí** si el diff agrega módulos, archivos de código, funciones o componentes nuevos con lógica propia, una abstracción nueva, más de ~100 líneas de lógica, o mueve responsabilidades entre capas. **no** si es un fix acotado, config, textos o solo tests.
- **seguridad=sí** si el diff toca: input externo (endpoints, resolvers, formularios, parámetros, uploads, webhooks), autenticación, permisos o sesiones, queries o acceso a datos, secretos o configuración, dependencias nuevas, logs con datos de usuarios, criptografía o tokens, HTML, shell o plantillas armadas con datos, CORS o headers, o datos que las guidelines marquen como sensibles.
- Ante la duda, **sí**.
