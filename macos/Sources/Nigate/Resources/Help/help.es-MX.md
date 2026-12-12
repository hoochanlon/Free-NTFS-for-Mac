# Guía de Nigate

## Información general y seguridad

Nigate es una app nativa de macOS desarrollada con Swift y SwiftUI. Requiere macOS 14 o posterior. Detecta las particiones NTFS mediante los servicios de disco de macOS y usa MacFUSE junto con `ntfs-3g` para montarlas en modo de lectura y escritura.

Montar, reparar o formatear un disco puede afectar los datos que contiene. Primero respalda tus archivos importantes. Durante las transferencias, no desconectes la unidad ni fuerces la salida de la app. `ntfsfix` solo corrige algunos problemas de NTFS y no sustituye a `chkdsk` de Windows.

La app no desactiva Gatekeeper ni modifica la configuración de seguridad de todo el sistema. Al instalar MacFUSE o una extensión del sistema, sigue las indicaciones de macOS y verifica que el instalador provenga de una fuente confiable.

## Primeros pasos y dependencias

1. Abre **Dependencias** y selecciona **Verificar dependencias** para revisar el estado de macOS, Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` y el componente opcional `fswatch`.
2. Para montar volúmenes en modo de lectura y escritura, necesitas macOS 14 o posterior, MacFUSE y `ntfs-3g`. La lista de dependencias indica para qué sirve cada uno de los demás componentes y si es obligatorio.
3. Al seleccionar **Instalar todas las dependencias**, Nigate instala los componentes que faltan y omite los que ya tienes: Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` y el componente opcional `fswatch`. Es posible que macOS abra una ventana de instalación y te pida una contraseña. Autoriza la extensión del sistema de MacFUSE solo cuando macOS te lo solicite.
4. Después de la instalación o autorización, vuelve a verificar las dependencias. El montaje de volúmenes NTFS en modo de lectura y escritura y las acciones relacionadas no estarán disponibles hasta que MacFUSE y `ntfs-3g` estén listos. Si macOS indica que la app está dañada o si necesitas activar extensiones del sistema de archivos o autorizar una extensión del kernel, consulta las siguientes secciones.

## Conceptos básicos de la Mac

### Diferencia entre quitar la cuarentena de una app y desactivar Gatekeeper en toda la Mac

#### “El archivo está dañado y debes moverlo al Basurero”

Como [Apple controla la ejecución del software transferido](https://developer.apple.com/developer-id/), al abrir una app descargada podría aparecer el mensaje “Este software está dañado y debes moverlo al Basurero”. Selecciona Cancelar.

![](images/1.png)

En **Aplicaciones → Terminal**, ejecuta este comando para quitar la cuarentena:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.png)

Sigue las indicaciones de la captura de pantalla.

![](images/3.png)

#### Permitir apps de cualquier sitio

Para desactivar Gatekeeper en toda la Mac, ejecuta el siguiente comando:

```bash
sudo spctl --master-disable
```

Cuando aparezca el mensaje `Globally disabling the assessment system needs to be confirmed in System Settings.`, sigue las indicaciones de la captura de pantalla.

![](images/4.png)

#### Resumen

`xattr -cr`: solo desbloquea esta app, por lo que es una opción más precisa y segura. (⭐⭐⭐⭐⭐ opción recomendada)

`spctl --master-disable`: desactiva Gatekeeper en toda la Mac y la deja completamente sin esta protección, lo que supone un riesgo alto. (⭐⭐⭐ no se recomienda, aunque los profesionales de TI pueden usarlo)

### Permitir extensiones del kernel de terceros

Cuando aparezca el aviso “Extensión del sistema bloqueada”, abre **Privacidad y seguridad** en Configuración del Sistema y permite la extensión del sistema de “Benjamin Fleischer”.

![](images/bc-3.png)

En la sección Seguridad de Privacidad y seguridad, haz clic para activar la extensión del sistema.

![](images/bc-1.png)

A continuación, se te pedirá que apagues la Mac e inicies en modo de recuperación. Haz clic en **Apagar** y sigue los pasos de la sección Desactivar SIP que aparece a continuación.

![](images/bc-2.png)

### Desactivar SIP

SIP es la sigla en inglés de Protección de la Integridad del Sistema (System Integrity Protection). Esta función, también conocida como Rootless, limita el control que incluso la cuenta root puede ejercer sobre el sistema. SIP está activada de forma predeterminada. En la siguiente captura se ve que está activada.

![](images/6.png)

Una vez que la Mac se apague, mantén presionado el botón de encendido hasta que aparezca **Cargando opciones de arranque**.

![](images/7.gif)

Sigue presionando el botón de encendido.

![](images/8.png)

Ya puedes soltar el botón de encendido.

![](images/9.png)

Selecciona una cuenta, haz clic en **Siguiente** e ingresa la contraseña de tu Mac.

![](images/10.png)

Haz clic en **Opciones** y continúa.

![](images/11.png)

En la barra de menús, selecciona **Utilidades → Utilidad de Seguridad de Arranque**.

![](images/12.png)

Como alternativa, abre Terminal, ejecuta `csrutil disable` y reinicia la Mac (método 2).

Para continuar con el método 1, haz clic en **Política de seguridad**.

![](images/13.png)

Selecciona **Seguridad reducida**, activa **Permitir que el usuario administre extensiones del kernel de desarrolladores identificados** y confirma el cambio.

![](images/14.png)

En Terminal, ejecuta `csrutil status` para verificar si SIP está activada o desactivada.

![](images/15.png)

### Activar las extensiones del sistema de archivos

En **General**, abre **Ítems de inicio y extensiones → Extensiones → Por categoría → Extensiones del sistema de archivos**. Haz clic en el ícono de información junto a esa opción o ejecuta el siguiente comando para ir directamente a esa sección. Activa ntfs-3g (si aparece), macFUSE y las opciones relacionadas.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.png)

## Conoce tu disco: dispositivos, particiones, volúmenes e identificadores

**Dos tarjetas de volumen no siempre corresponden a dos dispositivos.** Por ejemplo, `Untitled` (`disk6s2`) y `Untitled 1` (`disk6s3`) están en el mismo disco externo, `disk6`. Si solo quieres dejar de usar el primer volumen por un rato, elige “Desmontar”. Si vas a desconectar el disco de la Mac, elige “Expulsar”. Se desconectarán ambos volúmenes.

### Del dispositivo a los archivos: ¿qué datos muestra la tarjeta?

| Término | Ejemplo | Qué significa |
| --- | --- | --- |
| Dispositivo (disco completo) | `disk6` | En este caso, es el disco externo que conectas a la Mac. Puede tener varias particiones. |
| Tabla de particiones | GPT | Indica qué particiones tiene el disco, dónde empieza cada una y cuánto espacio ocupa. |
| Partición | `disk6s2` | Una parte del espacio del disco. En este ejemplo, es la partición número 2. |
| Sistema de archivos | NTFS | La forma de organizar los archivos y las carpetas en ese espacio. Otros formatos comunes son exFAT y APFS. |
| Volumen | `Untitled` | Unidad de almacenamiento que puedes montar por separado para guardar archivos. Aquí es el volumen NTFS de la partición 2. |
| Nombre del volumen (etiqueta) | `Untitled` | El nombre que ves en pantalla. Puedes cambiarlo y varios volúmenes pueden tener el mismo nombre. |
| Identificador | `disk6s2` | Código que macOS usa en ese momento para distinguir discos o particiones. La tarjeta muestra el del disco o la partición que contiene el volumen. |
| Punto de montaje | `/Volumes/Untitled` | Ruta para acceder a los archivos del volumen una vez montado. Al desmontarlo, tanto el volumen como sus archivos permanecen en el disco. |

**Montar** un volumen significa que macOS lo incorpora a su estructura de carpetas para que puedas abrirlo en el Finder. Un volumen montado puede estar en modo de solo lectura o de lectura y escritura. Desmontarlo no es lo mismo que ponerlo en modo de solo lectura ni que desconectar el dispositivo.

### Cómo interpretar /dev/disk4, disk4s1 y disk4s2

| Ejemplo | Cómo interpretarlo |
| --- | --- |
| `disk4`, `/dev/disk4` | El primero es el identificador del disco completo y el segundo es la ruta del dispositivo en el sistema. El `4` lo asigna macOS; no es el número del puerto USB. |
| `disk4s1` | En un disco con particiones convencionales, `s1` indica la partición número 1. Puede ser la partición del sistema EFI y no contener archivos del usuario. |
| `disk4s2`, `/dev/disk4s2` | La partición número 2 del mismo disco y su ruta de dispositivo. `s2` no significa “segundo volumen NTFS” ni indica el tipo de sistema de archivos. |
| `/dev/disk6 (external, physical)` | Otro disco. `external` indica que es externo y `physical`, que es físico. El texto entre paréntesis no forma parte de la ruta. |

Las rutas de `/dev/` apuntan a discos o particiones. Para abrir los archivos, usa el punto de montaje en `/Volumes/`. **El número no es permanente**: al volver a conectar el disco o reiniciar la Mac, `disk4` podría pasar a ser `disk6` y otro dispositivo podría recibir el número anterior.

No siempre hay un volumen por partición. Un volumen NTFS puede ocupar todo un disco sin particiones y un contenedor APFS puede incluir varios volúmenes que comparten espacio. Si ves `synthesized` (disco lógico creado por el sistema), el número por sí solo no te dice a qué disco físico corresponde.

### ¿Cómo saber si dos volúmenes están en el mismo disco?

**En Utilidad de Discos:** elige “Visualización” > “Mostrar todos los dispositivos” y despliega el disco externo. Comprueba si ambos volúmenes aparecen bajo el mismo dispositivo de nivel superior. Verifica también el modelo y la capacidad total del disco. La tarjeta muestra la capacidad del volumen, que puede ser distinta de la del disco completo.

**En Terminal:** ejecuta `diskutil list`. Este ejemplo está simplificado; los números y las capacidades pueden variar en tu Mac. El comando solo muestra información, sin modificar el disco.

```text
/dev/disk6 (external, physical):
   #: TYPE                  NAME         SIZE       IDENTIFIER
   0: GUID_partition_scheme             *128.0 GB   disk6
   1: EFI                   EFI           209.7 MB  disk6s1
   2: Microsoft Basic Data  Untitled       70.0 GB  disk6s2
   3: Microsoft Basic Data  Untitled 1     57.8 GB  disk6s3
```

1. En `IDENTIFIER`, la última columna a la derecha, busca `disk6s2`, el identificador de la tarjeta. Mira el encabezado del grupo: tanto `disk6s2` como `disk6s3` aparecen bajo `/dev/disk6`. En cambio, `disk5s2` pertenece a otro disco. Aunque tenga el mismo nombre, no es el mismo volumen.
2. La fila `0` muestra el esquema de particiones y la capacidad total del disco, no otro volumen. La fila `1` corresponde a la partición del sistema EFI, que normalmente no aparece en la lista de volúmenes NTFS.
3. `Microsoft Basic Data` es un tipo de partición. Por sí solo, no indica que el volumen sea NTFS. Ejecuta `diskutil info disk6s2` (sustituye `disk6s2` por tu identificador) y revisa `Part of Whole` (disco al que pertenece, aquí `disk6`), `File System Personality` (sistema de archivos) y `Mount Point` (punto de montaje). Este comando también es de solo lectura.

### Si seleccionas un volumen, ¿qué se verá afectado?

Supongamos que usas la tarjeta de `Untitled` (`disk6s2`) y que el otro volumen es `Untitled 1` (`disk6s3`).

| Qué quieres hacer | Qué elegir | Qué sucede |
| --- | --- | --- |
| Cambiar el acceso a los archivos | Lectura y escritura / Restablecer el modo de solo lectura | Solo cambia el modo de montaje del volumen seleccionado. El otro no cambia. |
| Dejar de usar un volumen temporalmente | Desmontar | Solo se desmonta `Untitled`. Puedes seguir usando `Untitled 1` y el dispositivo sigue conectado. |
| Desconectar el disco de la Mac | Expulsar | Se desconectan todos los volúmenes de `disk6`. Primero cierra los archivos y espera a que terminen las transferencias. Desconecta el disco solo cuando se haya expulsado correctamente. |
| Borrar todo el disco | Formatear | Nigate vuelve a crear la tabla de particiones de `disk6` y **borra todas las particiones y todos los datos. Esta acción no se puede deshacer.** Antes, respalda los archivos importantes de todo el disco. |

**El cuadro de confirmación solo muestra los volúmenes NTFS detectados, no todo el contenido del disco.** Aunque solo aparezca un volumen, al expulsar el disco también se desconectan los volúmenes de otros formatos y al formatearlo se borran incluso las particiones que no aparecen en la lista. Antes de confirmar, verifica el identificador del disco completo en el título y los nombres de los volúmenes debajo. Si solo quieres desmontar un volumen, cancela y elige “Desmontar”. Si solo quieres formatear una partición, cancela, abre “Administración de discos” en Windows y verifica con cuidado que hayas seleccionado la partición correcta.

## Dispositivos y operaciones

Cuando conectas una unidad NTFS, Nigate la analiza y muestra los volúmenes reconocidos en **Dispositivos NTFS**. Cada tarjeta muestra el nombre del volumen, el identificador del disco o la partición que lo contiene, el punto de montaje, el espacio disponible y la capacidad total del volumen. Selecciona **Actualizar** para repetir el análisis. Con los controles de acciones en grupo, puedes montar varios volúmenes, restablecer el modo de solo lectura, desmontarlos o expulsar los discos correspondientes si admiten la operación elegida.

### Guía de íconos

- **Navegación**: la pieza de rompecabezas abre Dependencias; la unidad de disco, Dispositivos NTFS; el signo de interrogación, Ayuda; y el engrane, Configuración.
- **Barra de título**: la taza de café cambia el modo de reposo. Mantén presionado el escudo durante 3 segundos para activar o desactivar la protección del estado. El símbolo de encendido cierra la app, el corazón abre Apoyar al autor, el símbolo de información abre Acerca de y el sol o la luna cambia la apariencia.
- **Indicador de estado**: el punto de la barra de título y el ícono de la barra de menús usan los mismos colores. El verde indica que todos los dispositivos montados están en modo de lectura y escritura; el naranja, que todos están en modo de solo lectura; y el gris, que no hay ninguno montado, ya sea porque no se reconoció ningún dispositivo NTFS o porque solo quedan volúmenes desmontados. Si hay varios estados, el punto se divide en partes iguales, siempre en este orden de izquierda a derecha: verde (lectura y escritura), naranja (solo lectura) y gris (sin montar). El tamaño de cada parte no depende de la cantidad de dispositivos. Si falta una dependencia esencial, el punto de la barra de título se muestra en rojo.
- **Acciones del dispositivo**: la flecha circular actualiza la lista; el lápiz monta el volumen en modo de lectura y escritura; el ojo restablece el modo de solo lectura; el símbolo de expulsión desmonta el volumen; la unidad con una X expulsa el dispositivo; la llave y el desarmador permiten repararlo; el cursor de texto permite cambiar el nombre; el disco interno permite formatear; y la flecha curva permite restablecer el dispositivo. En la tarjeta de cada dispositivo, el ícono de la unidad y la etiqueta de estado aparecen en verde para lectura y escritura, en naranja para solo lectura y en gris si la unidad no está montada. Cada ícono de acción tiene una etiqueta de texto.

- **Solo lectura**: puedes leer los archivos, pero no modificarlos. El inicio rápido o la hibernación de Windows pueden dejar el sistema de archivos en un estado inseguro. Apaga Windows por completo antes de volver a conectar la unidad a tu Mac.
- **Montar en modo de lectura y escritura**: selecciona **Lectura y escritura** y autoriza la operación como administrador. Nigate desmonta el volumen antes de volver a montarlo con `ntfs-3g`. Primero cierra las apps que estén usando el volumen.
- **Restablecer el modo de solo lectura**: Nigate desmonta el volumen de lectura y escritura y le pide a macOS que lo monte en modo de solo lectura. Si eliges este modo manualmente, el montaje automático no lo cambiará por un tiempo.
- **Desmontar**: desmonta el sistema de archivos sin desconectar el dispositivo. Actualiza la lista de dispositivos para volver a montarlo.
- **Expulsar**: solicita a macOS que expulse el dispositivo. Antes de desconectarlo, espera a que el sistema confirme que la operación se realizó correctamente. Primero cierra las apps que estén usando la unidad.
- **Restablecer**: sirve para resolver problemas cuando el dispositivo está ocupado. Nigate desmonta la partición, ejecuta `ntfsfix` e intenta montarla en modo de solo lectura. Se requiere autorización de administrador y las reparaciones pueden poner en riesgo tus datos.
- **Reparar**: ejecuta `ntfsfix` para realizar reparaciones limitadas en el sistema de archivos y luego intenta restablecer el modo de montaje anterior. Si la reparación falla, anota el error y evita repetirla si la unidad contiene datos importantes.
- **Cambiar nombre**: ingresa una nueva etiqueta para el volumen. Nigate desmonta el dispositivo, actualiza la etiqueta NTFS y el nombre de la partición y luego restablece el modo anterior, ya sea de solo lectura o de lectura y escritura. El nombre debe tener entre 1 y 32 caracteres y no puede incluir `\\ / : * ? " < > |`. No transfieras archivos durante esta operación.

### Diferencia entre desmontar y expulsar

| Acción | Montaje del sistema de archivos | Conexión del dispositivo | Cómo volver a usarlo |
| --- | --- | --- | --- |
| Desmontar | Se desmonta el sistema de archivos | El dispositivo sigue conectado | Actualiza la lista y vuelve a montarlo |
| Expulsar | Se desmonta al expulsar el dispositivo | Se le solicita al sistema que desconecte el dispositivo | Vuelve a conectar el dispositivo |

Desmontar una unidad no equivale a desconectarla de forma segura. Selecciona **Expulsar** y espera la confirmación antes de desconectarla físicamente.

## Formateo

Al formatear, se eliminan todas las particiones y todos los datos del disco. Esta acción no se puede deshacer. Nigate vuelve a crear la estructura de todo el disco con un mapa de particiones GPT y un sistema de archivos NTFS. No se limita a borrar el volumen seleccionado. Primero respalda tus datos y verifica que la unidad y su capacidad correspondan al disco que quieres formatear.

Por seguridad, solo se permite el formateo cuando macOS confirma que seleccionaste un disco físico externo completo, que no es el disco de arranque y que tampoco es un disco interno, virtual o sintetizado ni una imagen de disco. La información del dispositivo, la partición y el protocolo debe estar completa y ser coherente. Si falta algún dato, se desconoce o hay contradicciones, se bloquea el formateo. Mientras se formatea el disco, no desconectes la unidad, no apagues la Mac ni fuerces la salida de la app.

## Montaje automático en modo de lectura y escritura

Al analizar los volúmenes NTFS, Nigate vuelve a montar en modo de lectura y escritura los que **ya están montados en modo de solo lectura**. No es necesario que la ventana esté abierta. Se omiten los dispositivos que no están montados, los que ya están en modo de lectura y escritura y los que no se reconocen. El montaje automático puede requerir autorización de administrador.

Si restableces manualmente el modo de solo lectura o usas **Restablecer**, Nigate recuerda que elegiste el modo de solo lectura para esa conexión y no lo cambia de inmediato. Si después montas el dispositivo manualmente en modo de lectura y escritura, se borra esa preferencia.

## Prevención del reposo y protección del estado

Haz clic en el ícono de la taza de café en la barra de título para alternar entre los modos **Permitir reposo → Nunca entrar en reposo → Prevención inteligente del reposo → Permitir reposo**. La opción predeterminada es Prevención inteligente del reposo. La protección del estado bloquea este control.

- **Permitir reposo**: Nigate no impide que la Mac entre en reposo.
- **Nunca entrar en reposo**: impide en todo momento que la Mac entre en reposo por inactividad, incluso cuando la unidad está inactiva. Usa este modo para tareas de larga duración.
- **Prevención inteligente del reposo**: Nigate solo supervisa los discos montados. Mientras detecta actividad en el disco, impide que la Mac entre en reposo. Unos 20 segundos después de que termina la actividad, vuelve a permitir el reposo. Si no hay discos montados, Nigate no impide el reposo de forma continua.

Cuando sales de la app, Nigate deja de impedir el reposo. Mantén presionado el escudo de la barra de título durante 3 segundos para activar o desactivar la protección del estado. Esta función ayuda a evitar cambios accidentales, pero no protege contra fallas de los discos ni pérdidas de datos.

## Configuración

En **Configuración** puedes elegir si quieres que Nigate recuerde la contraseña de administrador hasta que salgas de la app y si quieres que se abra al iniciar sesión. También puedes elegir la página de inicio, el idioma de la interfaz y la apariencia, así como activar las sugerencias que aparecen al colocar el puntero sobre los botones. Estas sugerencias están desactivadas de forma predeterminada. La contraseña solo se conserva en la memoria durante la sesión actual y no se guarda en el llavero. En cualquier momento puedes desactivar esta función o pedirle a Nigate que olvide la contraseña.

Al cerrar la ventana, Nigate sigue en la barra de menús. Usa su ícono para volver a abrir la ventana o administrar los dispositivos NTFS. Tus preferencias de idioma y apariencia se guardan automáticamente. También puedes controlar la prevención del reposo desde la barra de título.

## Solución de problemas

### ¿Por qué mi volumen está en modo de solo lectura?

De forma predeterminada, macOS monta los volúmenes NTFS en modo de solo lectura. En la página Dependencias, verifica que MacFUSE y `ntfs-3g` estén listos y selecciona **Lectura y escritura**. Si usaste el inicio rápido o la hibernación de Windows, primero vuelve a conectar la unidad al equipo con Windows y apágalo por completo.

### El montaje falla o se agota el tiempo de espera

Vuelve a verificar las dependencias, cierra las demás apps que estén usando la unidad y comprueba que hayas autorizado la operación como administrador. Si Windows no se apagó correctamente, es posible que el sistema de archivos presente inconsistencias. Si se agota el tiempo de espera, actualiza la lista de dispositivos antes de volver a intentarlo. Evita hacer varios intentos seguidos mientras se transfieren archivos.

### Error `Resource busy`

Cierra las ventanas del Finder y las apps que estén usando el volumen. Luego selecciona **Restablecer** en la tarjeta del dispositivo. Nigate desmonta la partición, ejecuta `ntfsfix` e intenta volver a montarla en modo de solo lectura. Se requiere autorización de administrador. Primero respalda tus datos importantes. Si el problema persiste, anota el error y solicita ayuda en lugar de ejecutar comandos destructivos en Terminal sin tener la certeza de que el identificador del disco sea el correcto.

### Aparece `umount: Operation not permitted` aunque la contraseña sea correcta

El problema no es la contraseña. Para montar el volumen en modo de lectura y escritura, primero hay que desmontarlo. En las versiones más recientes de macOS, Disk Arbitration suele denegar la ejecución de `sudo umount`. En ese caso, Nigate usa `diskutil unmount`. Si el problema persiste:

1. Cierra las ventanas del Finder y las apps que estén usando el disco.
2. En **Configuración del Sistema → Privacidad y seguridad**, permite que Nigate acceda a **Volúmenes extraíbles**.
3. Si es necesario, también otórgale **Acceso total al disco**. Luego sal por completo de Nigate y vuelve a abrir la app.
4. Ingresa la contraseña que usas para iniciar sesión en tu Mac, no la de iCloud ni un PIN distinto que uses para desbloquear la pantalla.

### La reparación no restableció el acceso de lectura y escritura

Las funciones de `ntfsfix` son limitadas y es posible que solo se reparen algunos metadatos. En Windows, ejecuta `chkdsk` con privilegios de administrador para revisar la unidad. Si no puedes acceder a datos importantes, deja de escribir en la unidad y da prioridad a la recuperación de los datos.

### MacFUSE está desactualizado o su extensión está bloqueada después de actualizar macOS

En la página Dependencias, despliega la sección MacFUSE y sigue los pasos de actualización que se indican ahí. Autoriza la extensión verificada en **Configuración del Sistema → Privacidad y seguridad**. Los nombres de las opciones varían según la versión de macOS. No dejes Gatekeeper desactivado. Si algún paso de la documentación requiere un cambio temporal en la configuración de seguridad, sigue las advertencias y restablece la configuración en cuanto termines. Si tu Mac con chip de Apple sigue sin poder cargar la extensión del kernel, consulta la sección **Desactivar SIP** más arriba.

### ¿Dónde está mi dispositivo después de desmontarlo?

Al desmontar el sistema de archivos, el dispositivo sigue conectado. Actualiza la lista de dispositivos para volver a montarlo. Selecciona **Expulsar** antes de desconectarlo.

Para obtener más ayuda, consulta el [centro de solución de problemas](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Al reportar un problema, incluye la versión de macOS, los detalles del dispositivo, la operación que realizaste y el mensaje de error completo. Nunca incluyas contraseñas ni el contenido de tus archivos personales.
