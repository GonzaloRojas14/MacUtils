# Instalación y permisos

Guía paso a paso para instalar MacUtils desde el `.dmg` y darle los permisos que usa. Los nombres de los menús van en inglés y, entre paréntesis, en español.

**Requisitos:** Mac con Apple Silicon (M1 o posterior) y macOS 26 (Tahoe) o posterior.

---

## 1. Descargar e instalar

1. Entrá a [Releases](https://github.com/GonzaloRojas14/MacUtils/releases/latest) y descargá **`MacUtils-x.y.z.dmg`**.
2. Abrí el `.dmg` con doble clic.
3. Arrastrá **MacUtils** a la carpeta **Applications** (Aplicaciones), que está en la misma ventana.
4. Expulsá el disco "MacUtils" (clic derecho → *Eject*) y, si querés, borrá el `.dmg`.

## 2. Abrirla por primera vez

MacUtils es gratis y de código abierto, pero no está firmada con la cuenta paga de Apple (Developer ID). Por eso macOS la bloquea la primera vez con un aviso como *"MacUtils" Not Opened* (*No se abrió "MacUtils"*). Es normal y se habilita **una sola vez**:

1. Abrí MacUtils desde Applications (Aplicaciones). Va a aparecer el aviso: tocá **Done** (*Aceptar*).
2. Abrí  → **System Settings** (*Ajustes del Sistema*) → **Privacy & Security** (*Privacidad y seguridad*).
3. Bajá hasta la sección **Security** (*Seguridad*). Vas a ver *"MacUtils" was blocked to protect your Mac* y un botón **Open Anyway** (*Abrir igual*). Tocalo.
4. Confirmá con Touch ID o tu contraseña y, en el aviso que sigue, tocá **Open Anyway** (*Abrir igual*).

Listo: vas a ver los números en la barra de menú, por ejemplo `6.0W · 36°`. Hacé clic ahí para abrir el popup.

> **¿Por qué pasa esto?** Apple solo deja abrir sin avisos las apps de desarrolladores con la cuenta paga (USD 99 por año) que además pasan su revisión automática (*notarización*). El código de MacUtils es público: podés leerlo entero o compilarlo vos (ver [abajo](#compilarla-vos)).

## 3. Permisos

**Todos son opcionales.** Sin ellos, MacUtils muestra todo igual; solo se limita la función que los usa. macOS los pide la primera vez que usás esa función.

| Permiso | Para qué lo usa | Cómo darlo |
|---|---|---|
| **Accessibility** (*Accesibilidad*) | Pegar solo al elegir del historial del portapapeles, y minimizar todas las ventanas con el atajo | Ver abajo |
| **System Audio Recording** (*Grabación de audio del sistema*) | Bajar o silenciar el volumen de cada app. macOS lo llama así, pero **no se graba ni se guarda nada**: solo se cambia el volumen | Aparece la primera vez que movés un volumen en la pestaña Sonido: tocá **Allow** (*Permitir*) |
| **Reminders** (*Recordatorios*) | Mostrar, agregar y tildar tus tareas (pestaña Tareas y ⌃⌥R) | Aparece al tocar **Conectar con Recordatorios**: tocá **Allow** (*Permitir*) |
| **Desktop, Documents, Downloads** (*Escritorio, Documentos, Descargas*) | Que la pestaña Limpieza encuentre instaladores viejos y carpetas `node_modules` | Aparece al tocar **Analizar**: tocá **Allow** (*Permitir*) en cada uno |

Leer temperaturas, consumo, RAM, batería y red **no necesita ningún permiso**.

### Activar Accesibilidad

1. En el popup de MacUtils: pestaña **Ajustes** → tarjeta **Portapapeles** → **Activar pegado automático…** (o apretá `⌃⌥D`).
2. macOS muestra *"MacUtils" would like to control this computer using accessibility features*: tocá **Open System Settings** (*Abrir Ajustes del Sistema*).
3. En **Privacy & Security → Accessibility** (*Privacidad y seguridad → Accesibilidad*), prendé **MacUtils** y confirmá con Touch ID o tu contraseña.

Si MacUtils no aparece en la lista: tocá **+** abajo, elegí **Applications → MacUtils** y prendela.

**Para comprobarlo:** en Ajustes de MacUtils tiene que decir *"Pegado automático activado"* en verde. Si no, salí de MacUtils (botón **Salir**) y volvé a abrirla.

### Revisar o quitar permisos

Todo está en **System Settings → Privacy & Security** (*Ajustes del Sistema → Privacidad y seguridad*), en **Accessibility**, **Screen & System Audio Recording**, **Reminders** y **Files & Folders** (*Accesibilidad*, *Grabación de pantalla y audio del sistema*, *Recordatorios*, *Archivos y carpetas*).

## 4. Atajos

| Atajo | Qué hace |
|---|---|
| `⇧⌘V` | Historial del portapapeles |
| `⌃⌥D` | Minimizar todas las ventanas y dejar el escritorio al frente |
| `⌃⌥R` | Anotar una tarea rápida: fecha, repetición, lista y prioridad escritas natural ("Gym todos los lunes a las 19 #Personal !!") |

Se pueden cambiar o apagar en la pestaña **Ajustes**.

## 5. Tareas en el escritorio

MacUtils guarda las tareas en Recordatorios de Apple, así que para verlas en el escritorio se usa el widget oficial:

1. Clic derecho en un lugar vacío del escritorio → **Edit Widgets…** (*Editar widgets…*).
2. Buscá **Reminders** (*Recordatorios*), elegí el tamaño y arrastralo adonde quieras.
3. Clic en el widget → **Edit "Reminders"** (*Editar "Recordatorios"*) para elegir la lista.

Para que se vea siempre con color (y no tenue cuando usás otra app): **System Settings → Desktop & Dock → Widget style → Full-color** (*Ajustes del Sistema → Escritorio y Dock → Estilo de los widgets → A todo color*).

## 6. Abrir al iniciar sesión

Pestaña **Ajustes** → **Abrir al iniciar sesión**. Lo administra macOS: lo ves y lo podés sacar en **System Settings → General → Login Items** (*Ajustes del Sistema → General → Ítems de inicio*).

## 7. Actualizar

Descargá el `.dmg` nuevo y arrastrá MacUtils a Applications (Aplicaciones). Cuando pregunte, elegí **Replace** (*Reemplazar*). Antes, salí de MacUtils con el botón **Salir**.

> Como la app no está firmada con la cuenta paga de Apple, macOS trata cada versión como una app nueva: **después de actualizar hay que repetir el paso 2 y volver a activar Accesibilidad** (en la lista vas a ver MacUtils: apagala y prendela, o sacala con **−** y agregala de nuevo).

## 8. Desinstalar

1. Popup de MacUtils → **Salir**.
2. Borrá **MacUtils** de Applications (Aplicaciones).
3. Opcional: sacala de **Privacy & Security → Accessibility** (con **−**) y borrá sus ajustes con:
   ```bash
   defaults delete io.github.gonzalorojas14.MacUtils
   ```

MacUtils no instala nada más: no hay procesos auxiliares, extensiones ni drivers.

## Compilarla vos

Si preferís no usar el `.dmg`, o querés revisar el código antes:

```bash
git clone https://github.com/GonzaloRojas14/MacUtils.git
cd MacUtils
./scripts/build-app.sh --install
```

Necesitás Xcode 26+ o las Command Line Tools con Swift 6.2+. Si tenés un certificado **Apple Development** (Xcode lo crea gratis al iniciar sesión con tu Apple ID en *Settings → Accounts*), el script firma con él y macOS **recuerda los permisos aunque la recompiles**. Como la compilaste vos, tampoco hace falta el paso 2.

## Problemas comunes

| Problema | Solución |
|---|---|
| "MacUtils is damaged and can't be opened" (*"MacUtils" está dañado*) | Pasa a veces con apps descargadas sin firma paga. En Terminal: `xattr -dr com.apple.quarantine /Applications/MacUtils.app` y abrila de nuevo |
| No veo los números en la barra | La barra puede estar llena: con el notch, los íconos de la derecha se esconden. Cerrá algún ícono de otra app o usá un administrador de barra de menú |
| El pegado automático no anda | Accesibilidad no está activada para esta versión: ver [Activar Accesibilidad](#activar-accesibilidad) |
| La pestaña Sonido no cambia el volumen | Revisá **Screen & System Audio Recording** (*Grabación de pantalla y audio del sistema*) en Privacidad y seguridad |
| La Limpieza no muestra instaladores ni dependencias | Faltan los permisos de Escritorio, Documentos o Descargas: **Files & Folders** (*Archivos y carpetas*) en Privacidad y seguridad |
