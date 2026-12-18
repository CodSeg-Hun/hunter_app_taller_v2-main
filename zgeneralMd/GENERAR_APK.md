# Generar y distribuir la APK

Guía para compilar la APK que se entrega a los usuarios e instalarla en los equipos (celulares y tablets). Todos los comandos se ejecutan desde la carpeta del proyecto (`hunter_demo-main`).

Para ejecutar la app mientras se desarrolla (celular, Chrome, logs) ver [`README_EJECUCION.md`](README_EJECUCION.md).

**Índice**

1. [Antes de compilar](#1-antes-de-compilar)
2. [Compilar](#2-compilar)
3. [Qué archivo entregar](#3-qué-archivo-entregar)
4. [Instalar en los equipos](#4-instalar-en-los-equipos)
5. [Verificar la versión instalada](#5-verificar-la-versión-instalada)
6. [Problemas comunes](#6-problemas-comunes)
7. [Lista de verificación](#7-lista-de-verificación)

---

## 1. Antes de compilar

### 1.1 Elegir el ambiente

Cada ambiente tiene su archivo en `config/` (no se sube a Git; cada PC tiene el suyo):

| Ambiente | Archivo | Para qué |
|---|---|---|
| Desa | `config/desa.json` | Pruebas de los usuarios contra ApiTaller Desa |
| Producción | `config/prod.json` | La APK definitiva para el taller |

Formato (copiar de `config/desa.example.json`):

```json
{
  "API_BASE_URL": "https://hunterapi.hunter.com.ec:9444/ApiTallerDesa",
  "API_USUARIO": "<usuario de servicio>",
  "API_CLAVE": "<clave de servicio>",
  "MODO_DEBUG": false
}
```

Para producción, `API_BASE_URL`, `API_USUARIO` y `API_CLAVE` son los de **producción** (credenciales de servicio propias, distintas de las de Desa). La URL debe ser `https://`: en release la app rechaza `http://`.

### 1.2 `MODO_DEBUG` en `false`

| `MODO_DEBUG` | Qué ve el usuario |
|---|---|
| `false` | Versión del usuario final: se envía directo y los errores salen con un mensaje simple. **Es la que se entrega.** |
| `true` | Además, las ventanas técnicas **JSON a enviar** y **Respuesta del servidor** en cada guardado. Solo para revisar errores. |

El valor queda fijo dentro de la APK al compilar: si se cambia el archivo hay que volver a compilar.

### 1.3 Subir la versión

En `pubspec.yaml`, subir el número después del `+`:

```yaml
version: 0.1.1+9   # antes 0.1.1+8
```

Ese número (versionCode) es el que Android usa para saber si la APK es una actualización. **Una APK con un número menor que la instalada no se instala.** Con el mismo número sí se instala encima, pero no se puede distinguir de la anterior.

---

## 2. Compilar

**PowerShell:**

```powershell
flutter build apk --release --obfuscate --split-debug-info=build/symbols/0.1.1+9 --dart-define-from-file=config/desa.json --dart-define=COMPILADO="$(Get-Date -Format 'dd/MM/yyyy HH:mm')"
```

**Git Bash:**

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols/0.1.1+9 --dart-define-from-file=config/desa.json --dart-define=COMPILADO="$(date '+%d/%m/%Y %H:%M')"
```

Para producción, cambiar `config/desa.json` por `config/prod.json`. Cambiar también `0.1.1+9` por la versión que se está compilando.

Tarda unos 2 minutos. Termina con:

```
√ Built build\app\outputs\flutter-apk\app-release.apk (49.5MB)
```

| Parte del comando | Para qué |
|---|---|
| `--release` | Versión rápida y liviana para usuarios (no la de desarrollo). |
| `--dart-define-from-file=config/...json` | Ambiente (URL y credenciales) y `MODO_DEBUG`. |
| `--dart-define=COMPILADO=...` | Fecha de compilación que se ve en el login («Versión instalada»). Sin ella no se sabe qué versión tiene cada equipo. |
| `--obfuscate --split-debug-info=build/symbols/<versión>` | Dificulta leer el código de la APK. Los símbolos quedan en esa carpeta: **guardarla mientras la versión esté en uso**; sin ella no se pueden leer los errores de esa APK. |

---

## 3. Qué archivo entregar

Entregar **`build/app/outputs/flutter-apk/app-release.apk`**, copiada con un nombre que diga versión y ambiente:

```
HunterTaller-0.1.1+9-Desa.apk
HunterTaller-0.1.1+9-Prod.apk
```

Las demás carpetas de `build/app/outputs/` **no** se entregan:

| Archivo | Qué es |
|---|---|
| `flutter-apk/app-release.apk` | **La APK a entregar.** |
| `apk/release/app-release.apk` | La misma APK, en la carpeta donde la deja Gradle (Flutter la copia a `flutter-apk/`). |
| `apk/debug/` y `flutter-apk/app-debug.apk` | Versión de desarrollo de `flutter run`: lenta y pesada (~150 MB). No es para usuarios. |
| `*.sha1`, `output-metadata.json`, `baselineProfiles/` | Datos internos de la compilación. |

Todo `build/` se regenera en cada compilación: guardar aparte (con su nombre) la APK entregada y su carpeta `build/symbols/<versión>`.

---

## 4. Instalar en los equipos

**Opción A: pasar el archivo.** Copiar la APK al equipo (cable, correo, carpeta compartida) y abrirla. La primera vez Android pide permitir **«Instalar apps de fuentes desconocidas»** para la app desde la que se abre (Archivos, Chrome, etc.).

**Opción B: por cable desde el PC** (con depuración USB activada en el equipo):

```
adb devices -l
adb -s <ID del equipo> install -r HunterTaller-0.1.1+9-Desa.apk
```

`-r` instala encima de la versión anterior **sin borrar los datos** de la app. Debe responder `Success`.

---

## 5. Verificar la versión instalada

- **En el equipo:** pantalla de login, **«Versión instalada»**: muestra la versión y la fecha de compilación (`COMPILADO`).
- **Desde el PC** (equipo conectado por cable):

  ```
  adb -s <ID del equipo> shell dumpsys package com.example.hunter_demo | findstr "versionCode lastUpdateTime"
  ```

  (en Git Bash, `grep -E "versionCode|lastUpdateTime"` en lugar de `findstr`)

---

## 6. Problemas comunes

| Síntoma | Causa | Solución |
|---|---|---|
| «App no instalada» o `INSTALL_FAILED_VERSION_DOWNGRADE` | La APK tiene un número de versión menor que la instalada. | Subir el `+N` en `pubspec.yaml` y volver a compilar. |
| «App no instalada» o `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | La APK está firmada con otra llave que la instalada (por ejemplo, compilada en otro PC). Hoy la app se firma con la llave de debug de cada PC. | Compilar siempre en el mismo PC, o desinstalar la app del equipo antes de instalar (**se borran sus datos**). |
| Salen las ventanas **JSON a enviar** / **Respuesta del servidor** | Se compiló con `"MODO_DEBUG": true`. | Poner `false` y volver a compilar. |
| «Usuario o contraseña incorrectos» con un usuario real | Se compiló sin `--dart-define-from-file`: la app quedó en modo demo. | Volver a compilar con el comando completo. |
| La fecha en «Versión instalada» no cambia | Se compiló sin `--dart-define=COMPILADO=...`, o el equipo tiene la APK anterior. | Compilar con el comando completo y verificar con `dumpsys` (sección 5). |

---

## 7. Lista de verificación

- [ ] `config/<ambiente>.json` correcto (URL, credenciales) y `"MODO_DEBUG": false`.
- [ ] Versión subida en `pubspec.yaml` (`+N`).
- [ ] Compilado con el comando completo (ambiente, `COMPILADO`, símbolos).
- [ ] APK copiada como `HunterTaller-<versión>-<ambiente>.apk`.
- [ ] Carpeta `build/symbols/<versión>` guardada.
- [ ] Instalada en un equipo de prueba y revisada la «Versión instalada» en el login.
- [ ] Cambios del código con commit en `main` (la APK entregada debe corresponder a un commit).
