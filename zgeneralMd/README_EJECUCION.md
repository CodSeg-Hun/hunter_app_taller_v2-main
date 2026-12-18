# Cómo ejecutar la app

Todos los comandos se ejecutan desde la carpeta del proyecto (`hunter_demo-main` o `Hunter_app_taller_v2`).

**Índice**

1. [Antes de empezar: configurar las credenciales](#1-antes-de-empezar-configurar-las-credenciales) (una sola vez)
2. [Ejecutar en el celular](#2-ejecutar-en-el-celular)
3. [Ejecutar en Chrome](#3-ejecutar-en-chrome)
4. [Ejecutar desde VS Code](#4-ejecutar-desde-vs-code)
5. [Ver los logs](#5-ver-los-logs)
6. [Generar la APK de producción](#6-generar-la-apk-de-producción)
7. [Cambiar el usuario o la clave de servicio](#7-cambiar-el-usuario-o-la-clave-de-servicio)

---

## 1. Antes de empezar: configurar las credenciales

La app se conecta a ApiTaller con un **usuario y una clave de servicio**. Van en `config/desa.json`, un archivo que **no se sube a Git** (cada PC tiene el suyo).

> El usuario y la clave de servicio **no son un token y no vencen**. El token lo pide y lo renueva la app sola (dura ~1 hora).

**Solo se hace la primera vez** (PC nueva o proyecto `Hunter_app_taller_v2`):

**Paso 1.** Crear `config/desa.json` (copiando `config/desa.example.json`) con el usuario y la clave de servicio:

```json
{
  "API_BASE_URL": "https://hunterapi.hunter.com.ec:9444/ApiTallerDesa",
  "API_USUARIO": "<usuarioAPI>",
  "API_CLAVE": "<passAPI>",
  "MODO_DEBUG": false
}
```

`MODO_DEBUG`: con `true` la app muestra lo que envía (**JSON a enviar**) y lo que recibe (**Respuesta del servidor**) en cada guardado; con `false` es la versión del usuario final, sin esas ventanas. Se cambia en el archivo y se **relanza** la app (hot reload no basta).

**Paso 2.** Comprobar que funciona contra Desa:

```
flutter test test/live/login_live_test.dart --plain-name "paso 1"
```

Debe decir `Paso 1 OK: token obtenido`.

---

## 2. Ejecutar en el celular

**Ver qué celulares están conectados** (la primera columna es el ID):

```
adb devices -l
```

**Ejecutar** (cambiar `R5CY415LV8E` por el ID de tu celular):

```
flutter run -d R5CY415LV8E --dart-define-from-file=config/desa.json
```

Teclas en la terminal: `r` hot reload · `R` hot restart · `q` salir.

**Depuración inalámbrica** (celular y PC en la misma red Wi-Fi):

```
adb pair <IP>:<PUERTO_PAIRING>
adb connect <IP>:<PUERTO>
```

---

## 3. Ejecutar en Chrome

| Modo | Comando | Para qué sirve |
|---|---|---|
| **Debug** (día a día) | `flutter run -d chrome --dart-define-from-file=config/desa.json` | Para **desarrollar**: hot reload (`r`, los cambios se ven en 1 a 2 s), breakpoints y logs del API en la terminal (`[API] → ...`). La app va más lenta. |
| **Release** (versión final) | `flutter run -d chrome --release --dart-define-from-file=config/desa.json` | Para **ver cómo queda el producto final**: la app va rápida, pero sin hot reload, sin breakpoints y sin logs. Cada cambio exige relanzar (~40 s). |

En debug, espera a que la terminal muestre `Flutter run key commands` y dale a Chrome unos segundos más para cargar.

---

### ⚠️ Importante: no olvidar `--dart-define-from-file=config/desa.json`

Sin ese parámetro (en el celular o en Chrome) la app entra en **modo demo**:

- No se conecta a ApiTaller.
- Solo acepta los usuarios de ejemplo `admin`, `tecnico` y `recepcion`, todos con clave `1234`.
- Con tu usuario real responde **"Usuario o contraseña incorrectos"**.

---

## 4. Ejecutar desde VS Code

`Ctrl+Shift+D` → elegir la configuración → `F5`.

| Configuración | Qué hace |
|---|---|
| **Hunter (ApiTaller Desa)** | Debug contra Desa. Es la del día a día. El dispositivo (celular o Chrome) se elige abajo a la derecha, en la barra de estado. |
| **Hunter (Chrome release, ApiTaller Desa)** | Release en Chrome contra Desa. |
| **Hunter (demo, sin backend)** | Modo demo con usuarios de ejemplo. |

Los logs salen en **Debug Console** (`Ctrl+Shift+Y`). Escribir `flutter` en la caja **Filter** para quitar el ruido.

---

## 5. Ver los logs

**Opción A: en la misma terminal.** `flutter run` ya muestra los logs de la app.

**Opción B: logs limpios, sin ruido del sistema** (dos terminales):

Terminal 1, compilar y hot reload:

```
flutter run -d R5CY415LV8E --dart-define-from-file=config/desa.json
```

Terminal 2, solo los `print` de la app:

```
adb -s R5CY415LV8E logcat -T 1 -s flutter
```

**Opción C: en una ventana aparte de PowerShell:**

```
Start-Process powershell -ArgumentList '-NoExit','-Command',"& '$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe' -s R5CY415LV8E logcat -T 1 -s flutter"
```

El comando `adb ... logcat` también sirve para ver los logs de una app ya instalada, sin `flutter run`.

---

## 6. Generar la APK de producción

La APK que se entrega (Desa o producción), cómo distribuirla e instalarla en los equipos está en **[`GENERAR_APK.md`](GENERAR_APK.md)**.

**Reglas para producción:**

- **No usar `flutter run` contra producción.** En debug se podrían guardar recepciones o subir fotos reales por error.
- **Usar credenciales de servicio propias de producción** (`config/prod.json`), distintas de las de Desa.
- **Guardar la carpeta `build/symbols/<versión>` de cada versión entregada.** Sin ella no se pueden leer los errores de la APK ofuscada.

---

## 7. Cambiar el usuario o la clave de servicio

1. En `config/desa.json` (o `config/prod.json`) cambiar `API_USUARIO` y `API_CLAVE`.
2. **Relanzar la app.** El valor entra al compilar; hot reload no basta.
3. Comprobar con `flutter test test/live/login_live_test.dart --plain-name "paso 1"`.

**Notas:**

- `config/desa.json` y `config/prod.json` no se suben a Git ni se replican a `Hunter_app_taller_v2`: allá hay que repetir estos pasos.
- Si la clave tiene `"` o `\`, en el JSON se escriben `\"` y `\\`. El resto de caracteres especiales (`!`, `%`, `@`, `#`) van tal cual.
- Todo lo que va en `config/*.json` queda dentro de la APK y puede extraerse. Para producción la solución real es que el servidor guarde las credenciales de servicio (ver la spec 001).
