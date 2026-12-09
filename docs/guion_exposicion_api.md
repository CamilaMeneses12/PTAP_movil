# Guion: exposición del API del Asistente PTAP (10 minutos)

**Responsables:** Karol, Juan y Camila
**Qué se muestra:** el API en Google Chrome (Swagger, `http://localhost:3100/docs`) y, al mismo tiempo, el código en el editor.

| Parte | Responsable | Tiempo | Módulos |
|---|---|---|---|
| 1 | Karol | 0:00 – 3:20 | Presentación, arranque del API, salud, **usuarios** (registro, entrar, token, roles) |
| 2 | Juan | 3:20 – 6:40 | **planta** (parámetros) y **registros** (crear, listar, estados) |
| 3 | Camila | 6:40 – 10:00 | **chat** con IA, servidor **MCP** y cierre |

Cada bloque tiene dos columnas en la práctica: lo que se **dice** (texto normal) y lo que se **muestra** (en `[PANTALLA: ...]`).

---

## Antes de grabar (lista de chequeo)

1. Docker Desktop abierto (la base `ptap_ia` corre en el puerto 5433).
2. En la carpeta `backend`: `npm start`. Debe salir *"API del Asistente PTAP en http://localhost:3100"*.
3. Chrome abierto en `http://localhost:3100/docs`.
4. Editor abierto en `backend/src`, con letra grande (zoom) para que se lea en el video.
5. Tener a mano el correo y la clave del administrador que crea la semilla (`backend/.env`). **No mostrar el `.env` en pantalla.**
6. Usar un correo nuevo para el registro de la demo (por ejemplo `karol.demo@ptap.test`), porque si ya existe el API responde 409.

---

## PARTE 1 — KAROL (0:00 – 3:20)

### Presentación (0:00 – 0:40)

[PANTALLA: Swagger abierto en Chrome, vista general con todas las secciones]

> Hola, somos Karol, Juan y Camila. Les vamos a presentar el API del Asistente PTAP, el servidor que usa nuestra app móvil para la planta de tratamiento de agua potable.
>
> El API está hecho en NestJS con TypeScript y guarda todo en PostgreSQL. Lo que ven en pantalla es Swagger: la documentación interactiva del API. Desde aquí podemos probar cada ruta sin escribir código.
>
> El API tiene cinco módulos: salud, usuarios, planta, registros y chat. Además tiene un servidor MCP para conectar asistentes de IA. Yo les voy a mostrar cómo arranca el API y el módulo de usuarios.

### Cómo arranca el API (0:40 – 1:10)

[PANTALLA: `src/main.ts`, líneas 13 a 30]

> Este es `main.ts`, el punto de entrada. En la línea 13 activamos `helmet`, que agrega encabezados de seguridad. En la línea 18 está la validación global: si alguien envía un campo que no está declarado, el API lo rechaza. Y en las líneas 21 a 30 se genera esta documentación de Swagger en la ruta `/docs`.

[PANTALLA: Chrome → sección **salud** → `GET /api/salud` → *Try it out* → *Execute*]

> La primera ruta es `GET /api/salud`. La app la consulta para saber si el servidor está al alcance. Responde `estado: ok` y nos dice si la base de datos está conectada.

### Registro de un usuario (1:10 – 2:10)

[PANTALLA: Chrome → sección **usuarios** → `POST /api/auth/registro` → *Try it out*]

> Ahora vamos a registrar un usuario. Escribo el nombre, el correo y la clave.

[Escribir en el cuerpo: `{"nombre": "Karol Demo", "correo": "karol.demo@ptap.test", "clave": "AguaClara2026"}` → *Execute*]

> El API responde 201 con el usuario creado. Fíjense que el rol es `operario` aunque no lo enviamos, y que la clave no aparece en la respuesta.

[PANTALLA: cambiar al editor, `src/usuarios/dto.ts`, líneas 6 a 22]

> Así se ve en el código. Este es el `RegistroDto`: define qué datos recibe el registro. El correo debe ser válido y la clave debe tener entre 10 y 72 caracteres, con al menos una letra y un número. Si no cumple, el API responde 400 con el mensaje en español.

[PANTALLA: `src/usuarios/auth.service.ts`, líneas 25 a 40]

> Y este es el servicio. En la línea 27 revisa que el correo no exista; si existe, responde 409. En la línea 34 la clave se guarda cifrada con scrypt: nunca guardamos la clave real. Y en la línea 36 el rol queda fijo en `operario`: nadie puede registrarse como administrador por su cuenta.

### Entrar y usar el token (2:10 – 3:20)

[PANTALLA: Chrome → `POST /api/auth/entrar` → mismo correo y clave → *Execute*]

> Ahora entro con ese usuario. El API me devuelve un token JWT que dura 8 horas.

[Copiar el token → botón **Authorize** (arriba a la derecha) → pegarlo → *Authorize*]

> Copio el token y lo pego en el botón Authorize. Desde ahora Swagger lo envía en cada petición.

[PANTALLA: `GET /api/auth/yo` → *Execute*]

> `GET /api/auth/yo` me dice quién soy según el token.

[PANTALLA: `GET /api/usuarios` → *Execute* → aparece 403]

> Pero si intento listar los usuarios me sale 403, porque esa ruta es solo para administradores.

[PANTALLA: `src/usuarios/auth.guard.ts`, líneas 21 a 33]

> Esto lo controla la guardia. Primero pregunta quién es: sin token, responde 401. Después pregunta si su rol puede hacer eso: si no, responde 403. Y en `usuarios.module.ts`, línea 22, la registramos como `APP_GUARD`, así protege todas las rutas del API, no solo las de usuarios.
>
> Con este usuario operario, Juan les va a mostrar cómo se registran las mediciones de la planta.

---

## PARTE 2 — JUAN (3:20 – 6:40)

### Planta y parámetros (3:20 – 4:10)

[PANTALLA: Chrome → sección **planta** → `GET /api/planta` → *Execute*]

> Gracias, Karol. El módulo planta es público, no necesita token. `GET /api/planta` devuelve los datos de la planta: nombre, ubicación, fuente de agua y la norma de referencia.

[PANTALLA: `GET /api/parametros` → en `buscar` escribir `cloro` → *Execute*]

> `GET /api/parametros` lista lo que se mide en la planta con sus rangos permitidos, según la Resolución 2115 de 2007. Puedo buscar, por ejemplo "cloro", y me sale el cloro residual libre, entre 0,3 y 2 mg/L.

[PANTALLA: `src/planta/planta.service.ts`, líneas 11 a 17 y 30 a 36]

> En el servicio, la búsqueda ignora tildes y mayúsculas, y la función `rangoTexto` arma el rango en texto legible, como "máx. 2 NTU".

### Crear un registro (4:10 – 5:30)

[PANTALLA: Chrome → sección **registros** → `POST /api/registros` → *Try it out*]

> Ahora el módulo principal: registros. Aquí sí se necesita token, y estoy usando el del operario que creó Karol. Voy a registrar una medición fisicoquímica con dos valores: un pH normal y una turbidez alta.

[Escribir: `{"tipo": "fisicoquimico", "valores": [{"parametro": "ph_tratada", "valor": 7.2}, {"parametro": "turbidez_tratada", "valor": 3.5}], "observacion": "Muestra del tanque de almacenamiento"}` → *Execute*]

> El API responde con el código del registro, por ejemplo `R-0001`, el responsable, que sale del token, y cada valor con su rango. La turbidez quedó marcada como **fuera de rango**, porque el máximo es 2 NTU. El registro se guarda igual, pero queda marcado para revisión. Y su estado inicial es `pendiente`.

[PANTALLA: `src/registros/dto.ts`, líneas 31 a 50]

> En el código, este es el `CrearRegistroDto`. Fíjense en el comentario de la línea 31: el autor no va en el cuerpo, sale del token, así nadie puede registrar a nombre de otro.

[PANTALLA: `src/registros/registros.service.ts`, líneas 58 a 101]

> Y este es el servicio. En la línea 59 revisa que el rol pueda escribir: el consultor SIGA solo consulta. En la línea 67 todo va dentro de una transacción: si un valor falla, no queda un registro a medias. En la línea 71 busca cada parámetro en el catálogo, y en la línea 86 compara el valor con el mínimo y el máximo para marcarlo fuera de rango.

### Consultar y cambiar estado (5:30 – 6:40)

[PANTALLA: `GET /api/registros` con `fuera_de_rango = true` → *Execute*]

> Con `GET /api/registros` listo los registros. Si activo `fuera_de_rango`, solo salen los que tienen alertas. Un operario solo ve los suyos; el administrador y el consultor ven los de toda la planta.

[PANTALLA: `PATCH /api/registros/{codigo}/estado` → código `R-0001` → `{"estado": "aprobado"}` → *Execute* → 403]

> Si como operario intento aprobar mi registro, el API responde 403.

[Cambiar el cuerpo a `{"estado": "anulado"}` → *Execute* → 200]

> Pero sí puedo anularlo mientras está pendiente.

[PANTALLA: `src/registros/registros.service.ts`, líneas 19 a 25 y 110 a 115]

> En el código, el objeto `SIGUIENTE` define los cambios permitidos: de pendiente a revisado o anulado, de revisado a aprobado o anulado. Lo que no está en esa lista, el API lo rechaza. Y en la línea 110 está la regla del operario.
>
> Además, si un operario pide el registro de otra persona, el API le responde 404 y no 403, para que ni siquiera sepa que existe. Ahora Camila les muestra el asistente con inteligencia artificial.

---

## PARTE 3 — CAMILA (6:40 – 10:00)

### Preguntar al asistente (6:40 – 7:50)

[PANTALLA: Chrome → sección **chat** → `POST /api/chat` → *Try it out*]

> Gracias, Juan. El módulo chat es el asistente de la app. Le escribo una pregunta en el campo `mensaje`.

[Escribir: `{"mensaje": "¿Cuál es el rango del cloro residual y tengo registros fuera de rango?", "modo": "auto", "sesion": "app"}` → *Execute*]

> El asistente responde en texto con los rangos reales de la planta y con los registros de este usuario. En los encabezados de la respuesta, `X-Proveedor` y `X-Modelo` dicen qué modelo contestó.
>
> El campo `modo` tiene tres opciones: `nube` usa un modelo en la nube (Groq), `local` usa un modelo que corre en el servidor (Ollama) y `auto` intenta primero la nube y, si falla, pasa al local. Así la app sigue funcionando sin internet.

[PANTALLA: `src/chat/dto.ts`, líneas 11 a 35]

> En el código, `ChatDto` define la pregunta, de 1 a 500 caracteres, el modo y la sesión. Por ser una clase, Swagger muestra el campo para escribir la pregunta y el API la valida.

### Cómo arma la respuesta (7:50 – 8:50)

[PANTALLA: `src/chat/chat.service.ts`, líneas 35 a 63]

> Lo más importante está aquí, en el método `sistema`. Antes de cada pregunta se arman las instrucciones para el modelo con datos vigentes: la planta, los parámetros y **solo los registros que esta persona puede ver**. Usa el mismo `listar` de registros que mostró Juan, con las mismas reglas por rol. Lo que no está en esas instrucciones, el modelo no lo puede revelar.

[PANTALLA: `src/ia/ia.service.ts`, líneas 54 a 60]

> En `ia.service.ts` está el cambio automático: recorre los proveedores en orden y usa el primero que responda. Si ninguno responde, el API devuelve 503.

[PANTALLA: Chrome → `GET /api/chat/historial` → `sesion = app` → *Execute*]

> Y la memoria del chat se guarda en la tabla `mensajes` de PostgreSQL. Con `GET /api/chat/historial` vemos la pregunta y la respuesta anteriores, así que la conversación no se pierde si se reinicia el servidor.

### Servidor MCP (8:50 – 9:30)

[PANTALLA: `src/mcp/herramientas.ts`, líneas 42 a 92]

> Por último, el servidor MCP en la ruta `/mcp`. No aparece en Swagger porque no es para personas: es para que asistentes de IA, como Claude Code, consulten y registren datos de la planta. Tiene herramientas como `consultar_parametros`, `consultar_registros` y `registrar_medicion`.
>
> Usa un token propio de 7 días, que se pide en `POST /api/auth/token-mcp`, y respeta los mismos permisos: en la línea 89 ven que al consultor SIGA ni siquiera se le crean las herramientas de escritura.

### Cierre (9:30 – 10:00)

[PANTALLA: volver a Swagger, vista general]

> En resumen, nuestro API tiene registro y acceso seguro con claves cifradas y tokens, permisos por rol en todas las rutas, registros con alertas de fuera de rango, un asistente de IA que funciona en la nube o sin internet, y un servidor MCP. Todas las reglas están en un solo lugar, así se cumplen igual desde la app, desde Swagger o desde un asistente.
>
> Gracias por su atención.

---

## Si algo falla durante la grabación

| Lo que pasa | Por qué | Qué hacer |
|---|---|---|
| 409 al registrar | El correo ya existe | Usar otro correo |
| 401 en cualquier ruta | Falta el token o venció (8 horas) | Entrar otra vez y pegarlo en **Authorize** |
| 400 al crear registro | Parámetro mal escrito o tipo equivocado | Copiar el `id` exacto de `GET /api/parametros` |
| 503 en el chat | Ni la nube ni Ollama respondieron | Revisar internet o que el contenedor `ollama` esté encendido; probar `modo: local` |
| Swagger no abre | El API no está corriendo | `npm start` en `backend` con Docker abierto |
