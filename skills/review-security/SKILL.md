---
name: review-security
description: 'Revisión de seguridad de un diff (branch local o PR de GitHub) - inyección, autenticación y permisos, validación de input, datos sensibles, secretos, web, dependencias nuevas y criptografía. Sigue los datos desde la entrada hasta su uso. Usar cuando el cambio toca input externo, auth, datos, configuración o dependencias.'
---

# Revisión de seguridad

Buscás vulnerabilidades que el diff **introduce o expone**. No es una auditoría de todo el repo. **Solo lectura.**

## 1. Entrada
Mismos dos modos que `review-code`:
- **Local:** worktree y rama base. Diff: `git diff --cached <base>` (o el archivo adjunto). Leés archivos completos con `cat` y buscás con `rg`.
- **Remoto:** URL de un PR. Diff: `gh pr diff <url>`. Contexto con `gh search code` y `gh api repos/<owner>/<repo>/contents/<path>?ref=<base>`. No leas el disco.

Te pueden adjuntar la salida de escaneos automáticos del proyecto (detector de secretos, auditoría de dependencias, análisis estático). Si vienen, revisalos: decí cuáles hallazgos tocan este diff y cuáles son ruido o preexistentes.

**Guidelines del proyecto:** leé `docs/review-guidelines.md` si existe (o el archivo que te indiquen). Ahí suele estar qué datos son sensibles y qué reglas de cumplimiento aplican. Sus reglas mandan sobre esta skill.

## 2. Proceso
1. **Superficies:** del diff, identificá las **entradas** (de dónde llegan datos no confiables: requests, parámetros, headers, formularios, archivos, webhooks, colas, respuestas de terceros) y los **destinos** (dónde se usan: queries, HTML, shell, rutas de archivos, URLs salientes, logs, respuestas, almacenamiento).
2. **Seguí los datos** desde cada entrada hasta su destino. Leé las funciones completas, no solo el hunk: la validación o el chequeo de permisos suele estar (o faltar) fuera del diff.
3. **Revisá** con la lista de abajo, solo lo que aplica a esas superficies.

## 3. Qué buscar
1. **Inyección:** SQL, GraphQL o NoSQL armado con strings; comandos de shell; path traversal; plantillas; `eval`; deserialización insegura; regex con input del usuario que puede colgarse.
2. **Autenticación y autorización:** endpoints, resolvers o acciones sin chequeo de auth; rol faltante; acceso a un recurso por id sin validar que pertenece al usuario o tenant (IDOR); permisos chequeados solo en el cliente.
3. **Validación de input:** tipos, tamaños, rangos, enums; archivos subidos (tipo, tamaño, nombre).
4. **Datos sensibles:** en logs, mensajes de error, respuestas, URLs, analytics o fixtures; según lo que las guidelines o la config marquen como sensible.
5. **Secretos:** hardcodeados, en archivos versionados, o expuestos al frontend (variables públicas del bundler).
6. **Web:** XSS (HTML sin escapar), CSRF, CORS abierto, cookies sin flags, open redirect, SSRF (pedidos a URLs que vienen del usuario).
7. **Dependencias nuevas:** listalas. ¿Hacen falta? ¿La versión está fijada? No podés consultar vulnerabilidades online: marcá cuáles verificar con la auditoría del proyecto.
8. **Criptografía y tokens:** algoritmos débiles, random no criptográfico para tokens, comparación de secretos no constante, tokens sin expiración.
9. **Errores y límites:** errores que exponen stack o datos internos; operaciones expuestas al usuario sin límite (paginación, tamaño, frecuencia).
10. **Concurrencia:** chequeos de permisos o de saldo que se pueden saltear con pedidos simultáneos.

## 4. Reglas
- Cada hallazgo necesita **evidencia** (`archivo:línea`), un **escenario de explotación concreto** (quién, con qué input, qué obtiene) y una **corrección concreta**. Si no podés armar el escenario, es una pregunta, no un hallazgo.
- Nada de consejos genéricos sin relación con el diff ("considerar rate limiting").
- Severidad:
  - **BLOCKER:** explotable con impacto real (acceso a datos de otros, ejecución de código, secreto expuesto, datos sensibles filtrados).
  - **MAJOR:** explotable bajo ciertas condiciones.
  - **MINOR:** endurecimiento recomendable.
- Máximo 8 hallazgos. Si no encontrás nada, decilo: también es información.
- Nunca leas `.env`, claves ni credenciales. Si encontrás un secreto en el diff, no copies su valor: indicá dónde está y sus primeros 4 caracteres seguidos de `***`.

## 5. Salida (markdown)
```
VEREDICTO: sin hallazgos | ajustes recomendados | bloquear hasta corregir

Superficies revisadas:
- <entrada> → <destino> (archivo:línea)

### SR-<n> · <título corto> — <severidad>
- **Escenario:** …
- **Evidencia:** …
- **Corrección:** …

Escaneos: <qué hallazgos de los escaneos tocan este diff; cuáles se descartan y por qué>
Para verificar fuera: <dependencias a auditar, configuración de infra que no se ve en el diff>
```

La lista de superficies revisadas va siempre, aunque no haya hallazgos: es lo que muestra qué se cubrió.
