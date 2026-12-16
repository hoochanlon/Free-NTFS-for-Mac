# Guía de Nigate

## Capítulo 1. Primeros pasos

Primero revisa para qué sirve Nigate y qué riesgos implica; después comprueba las dependencias.

### Información general y seguridad

Nigate es una app nativa de macOS desarrollada con Swift y SwiftUI. Requiere macOS 14 o posterior. Detecta las particiones NTFS mediante los servicios de disco de macOS y usa MacFUSE junto con `ntfs-3g` para montarlas en modo de lectura y escritura.

> [!IMPORTANT]
> Montar, reparar o formatear un disco puede afectar los datos que contiene. Primero respalda tus archivos importantes. Durante las transferencias, no desconectes la unidad ni fuerces la salida de la app. `ntfsfix` solo corrige algunos problemas de NTFS y no sustituye a `chkdsk` de Windows.

La app no desactiva Gatekeeper ni modifica la configuración de seguridad de todo el sistema. Al instalar MacFUSE o una extensión del sistema, sigue las indicaciones de macOS y verifica que el instalador provenga de una fuente confiable.

### Primeros pasos y dependencias

1. Abre **Dependencias** y selecciona **Verificar dependencias** para revisar el estado de macOS, Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` y el componente opcional `fswatch`.
2. Para montar volúmenes en modo de lectura y escritura, necesitas macOS 14 o posterior, MacFUSE y `ntfs-3g`. La lista de dependencias indica para qué sirve cada uno de los demás componentes y si es obligatorio.
3. Al seleccionar **Instalar todas las dependencias**, Nigate instala los componentes que faltan y omite los que ya tienes: Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` y el componente opcional `fswatch`. Es posible que macOS abra una ventana de instalación y te pida una contraseña. Autoriza la extensión del sistema de MacFUSE solo cuando macOS te lo solicite.
4. Después de la instalación o autorización, vuelve a verificar las dependencias. El montaje de volúmenes NTFS en modo de lectura y escritura y las acciones relacionadas no estarán disponibles hasta que MacFUSE y `ntfs-3g` estén listos. Si macOS indica que la app está dañada o si necesitas activar extensiones del sistema de archivos o autorizar una extensión del kernel, consulta las siguientes secciones.

## Capítulo 2. Preparar la Mac

### Diferencia entre quitar la cuarentena de una app y desactivar Gatekeeper en toda la Mac

#### “El archivo está dañado y debes moverlo al Basurero”

Como [Apple controla la ejecución del software transferido](https://developer.apple.com/developer-id/), al abrir una app descargada podría aparecer el mensaje “Este software está dañado y debes moverlo al Basurero”. Selecciona Cancelar.

![](images/1.jpg)

En **Aplicaciones → Terminal**, ejecuta este comando para quitar la cuarentena:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.jpg)

Sigue las indicaciones de la captura de pantalla.

![](images/3.jpg)

#### Permitir apps de cualquier sitio

Para desactivar Gatekeeper en toda la Mac, ejecuta el siguiente comando:

```bash
sudo spctl --master-disable
```

Cuando aparezca el mensaje `Globally disabling the assessment system needs to be confirmed in System Settings.`, sigue las indicaciones de la captura de pantalla.

![](images/4.jpg)

#### Resumen

`xattr -cr`: solo desbloquea esta app, por lo que es una opción más precisa y segura. (⭐⭐⭐⭐⭐ opción recomendada)

`spctl --master-disable`: desactiva Gatekeeper en toda la Mac y la deja completamente sin esta protección, lo que supone un riesgo alto. (⭐⭐⭐ no se recomienda, aunque los profesionales de TI pueden usarlo)

### Permitir extensiones del kernel de terceros

Cuando aparezca el aviso “Extensión del sistema bloqueada”, abre **Privacidad y seguridad** en Configuración del Sistema y permite la extensión del sistema de “Benjamin Fleischer”.

![](images/bc-3.jpg)

En la sección Seguridad de Privacidad y seguridad, haz clic para activar la extensión del sistema.

![](images/bc-1.jpg)

A continuación, se te pedirá que apagues la Mac e inicies en modo de recuperación. Haz clic en **Apagar** y sigue los pasos de la sección Desactivar SIP que aparece a continuación.

![](images/bc-2.jpg)

### Desactivar SIP

SIP es la sigla en inglés de Protección de la Integridad del Sistema (System Integrity Protection). Esta función, también conocida como Rootless, limita el control que incluso la cuenta root puede ejercer sobre el sistema. SIP está activada de forma predeterminada. En la siguiente captura se ve que está activada.

![](images/6.jpg)

Una vez que la Mac se apague, mantén presionado el botón de encendido hasta que aparezca **Cargando opciones de arranque**.

![](images/7.gif)

Sigue presionando el botón de encendido.

![](images/8.jpg)

Ya puedes soltar el botón de encendido.

![](images/9.jpg)

Selecciona una cuenta, haz clic en **Siguiente** e ingresa la contraseña de tu Mac.

![](images/10.jpg)

Haz clic en **Opciones** y continúa.

![](images/11.jpg)

En la barra de menús, selecciona **Utilidades → Utilidad de Seguridad de Arranque**.

![](images/12.jpg)

Como alternativa, abre Terminal, ejecuta `csrutil disable` y reinicia la Mac (método 2).

Para continuar con el método 1, haz clic en **Política de seguridad**.

![](images/13.jpg)

Selecciona **Seguridad reducida**, activa **Permitir que el usuario administre extensiones del kernel de desarrolladores identificados** y confirma el cambio.

![](images/14.jpg)

En Terminal, ejecuta `csrutil status` para verificar si SIP está activada o desactivada.

![](images/15.jpg)

### Activar las extensiones del sistema de archivos

En **General**, abre **Ítems de inicio y extensiones → Extensiones → Por categoría → Extensiones del sistema de archivos**. Haz clic en el ícono de información junto a esa opción o ejecuta el siguiente comando para ir directamente a esa sección. Activa ntfs-3g (si aparece), macFUSE y las opciones relacionadas.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.jpg)

## Capítulo 3. Conocer el disco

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

**Los cuadros Expulsar y Formatear enumeran las particiones de datos detectadas en el mismo disco y sus formatos, cuando se reconocen.** Antes de confirmar, verifica el identificador del disco completo en el título y los nombres de los volúmenes debajo. Si solo quieres desmontar un volumen, cancela y elige **Desmontar**. **Si quieres formatear solo una partición, debes cancelar.** Luego usa Administración de discos en Windows y verifica con cuidado qué partición seleccionas.

### Particiones mixtas

Un disco puede tener particiones de datos NTFS y de otros formatos. Por ejemplo, `disk5` contiene Ventoy (disk5s1 · ExFAT) y SanDisk (disk5s2 · NTFS). Las particiones reservadas como EFI por sí solas no hacen que un disco sea mixto.

`Windows_NTFS` es un tipo de partición. Para comprobar el sistema de archivos real, mira el campo **File System Personality** en la salida de `diskutil info` de cada partición.

Solo los volúmenes NTFS tienen tarjetas de acciones, así que aquí solo SanDisk tiene una. El borde compartido y la insignia `disk5` agrupan las tarjetas por disco físico. La insignia **ExFAT** se refiere a otra partición de ese disco (Ventoy), no al formato ni a los permisos de SanDisk. Si el grupo está contraído, el espacio usado solo cuenta los volúmenes NTFS.

Pasar a **Lectura y escritura** o elegir **Desmontar** afecta solo a SanDisk. **Expulsar** desconecta todo el dispositivo, incluido Ventoy. **Formatear borra de forma permanente todas las particiones y datos de `disk5`, incluso las que no aparecen en la lista. Primero respalda todo el disco.** En cualquiera de los dos cuadros, verifica que el destino sea el disco completo (`disk5`), no una partición como `disk5s2`.

## Capítulo 4. Interfaz y estado

La barra de título, la barra de menús y las tarjetas de volumen usan los mismos íconos y colores.

### Guía de íconos

**Navegación**

- {sf:puzzlepiece.extension} Dependencias
- {sf:externaldrive} Dispositivos NTFS
- {sf:questionmark.circle} Ayuda
- {sf:gearshape} Configuración

**Barra de título**

- {sf:cup.and.saucer.fill} Modos de reposo
- {sf:lock.shield} Protección del estado (mantén presionado 3 segundos)
- {sf:power} Salir
- {sf:heart.fill} Apoyo
- {icon:cyber-eye} Ojo cibernético
- {sf:info.circle} Acerca de
- {sf:sun.max.fill} Apariencia clara
- {sf:moon.fill} Apariencia oscura

**Indicador de estado**: el punto pequeño junto al título.

- {sf:circle.fill:green} Verde: todos los volúmenes montados en lectura y escritura
- {sf:circle.fill:orange} Naranja: todos los volúmenes montados en solo lectura
- {sf:circle.fill:gray} Gris: nada montado (no se reconoció ningún volumen NTFS o todos están desmontados)
- {sf:circle.fill:red} Rojo: falta una dependencia esencial (solo barra de título; el ícono de la barra de menús no se pone rojo por esto)

Varios estados aparecen en segmentos de igual ancho de izquierda a derecha: verde, naranja y luego gris, sin importar la cantidad de volúmenes. El color del ícono de la barra de menús se describe en la siguiente sección.

**Acciones del dispositivo**

- {sf:arrow.clockwise} Actualizar
- {sf:externaldrive} Montar
- {sf:pencil} Lectura y escritura
- {sf:eye} Restablecer solo lectura
- {sf:eject} Desmontar volumen
- {sf:externaldrive.badge.xmark} Expulsar todo el dispositivo
- {sf:wrench.and.screwdriver} Reparar
- {sf:character.cursor.ibeam} Cambiar el nombre
- {sf:internaldrive} Formatear todo el disco

Cada ícono de acción tiene una etiqueta de texto. El ícono de la unidad y la etiqueta de estado en cada tarjeta son verdes para lectura y escritura, naranjas para solo lectura y grises si el volumen no está montado.

### Indicador de estado dinámico

El ícono de Nigate en la barra de menús cambia de color según el estado de montaje de los discos. Los colores aparecen en bandas del mismo ancho sobre el ícono, de izquierda a derecha, en el mismo orden que los puntos de la barra de título. Al leer, escribir o eliminar datos, el brillo de la banda correspondiente aumenta y disminuye suavemente. Haz clic en el ícono para abrir la lista de volúmenes. Al cerrar la ventana principal, la app permanece en la barra de menús.

Si desactivas **Estado dinámico en la barra de menús** en **Configuración → Estado y avisos** o aún no hay volúmenes NTFS en la lista, el ícono conserva su color original. Con **Reducir movimiento** en Accesibilidad, el ícono sigue cambiando de color, pero no pulsa.

- **Blanco**: todos los volúmenes montados están en lectura y escritura y no hay transferencias.
- **Pulso verde** (blanco a verde): un volumen de lectura y escritura está leyendo, escribiendo o copiando.
- **Naranja**: todos los volúmenes montados están en solo lectura. La actividad en un volumen de solo lectura hace pulsar esa banda naranja de claro a oscuro; no se vuelve verde.
- **Gris**: no hay ningún volumen NTFS montado.
- **Bandas verde / naranja / gris**: varios estados de montaje comparten segmentos de igual ancho de izquierda a derecha, sin importar la cantidad. Las bandas activas pulsan.
- **Pulso rojo** (blanco a rojo): se están eliminando archivos. Si también hay una transferencia, el ícono queda verde a la izquierda y rojo a la derecha, y ambas bandas pulsan. El rojo de la barra de título indica una dependencia esencial faltante; no es el mismo rojo que el de la barra de menús.

### Anillo de progreso

Al montar, copiar o desmontar, la ventana principal muestra el progreso de la operación y un arco corto recorre el orificio del ícono de la barra de menús.

En **Configuración → Estado y avisos**, la opción **Anillo de progreso en la barra de menús** está activada de forma predeterminada. Si la desactivas, solo se oculta el arco. Esto no afecta al indicador de progreso de la ventana principal, al indicador de actividad del disco ni a la operación en curso.

Al formatear, el anillo se comporta de otra manera:

- Después de **Formatear**, **el anillo aparece en cuanto se muestra la confirmación**. El disco aún no se borra; el anillo solo indica que Nigate espera la confirmación.
- Cancelar, cerrar el cuadro o cerrar la ventana detiene el anillo.
- Si confirmas, el anillo sigue hasta que termina el formato de todo el disco.

## Capítulo 5. Usar la lista de volúmenes

Cuando conectas una unidad NTFS, Nigate la analiza y muestra los volúmenes reconocidos en **Dispositivos NTFS**. Cada tarjeta muestra el nombre del volumen, el identificador del disco o la partición que lo contiene, el punto de montaje, el espacio disponible y la capacidad total del volumen. Selecciona **Actualizar** para repetir el análisis. Con los controles de acciones en grupo, puedes montar varios volúmenes, restablecer el modo de solo lectura, desmontarlos o expulsar los discos correspondientes si admiten la operación elegida.

### Qué hace cada acción

- **Solo lectura**: puedes leer los archivos, pero no modificarlos. El inicio rápido o la hibernación de Windows pueden dejar el sistema de archivos en un estado inseguro. Apaga Windows por completo antes de volver a conectar la unidad a tu Mac.
- **Montar en modo de lectura y escritura**: selecciona **Lectura y escritura** y autoriza la operación como administrador. Nigate desmonta el volumen antes de volver a montarlo con `ntfs-3g`. Primero cierra las apps que estén usando el volumen.
- **Restablecer el modo de solo lectura**: Nigate desmonta el volumen de lectura y escritura y le pide a macOS que lo monte en modo de solo lectura. Si eliges este modo manualmente, el montaje automático no lo cambiará por un tiempo.
- **Desmontar**: desmonta el sistema de archivos sin desconectar el dispositivo. Actualiza la lista de dispositivos para volver a montarlo.
- **Expulsar**: solicita a macOS que expulse el dispositivo. Antes de desconectarlo, espera a que el sistema confirme que la operación se realizó correctamente. Primero cierra las apps que estén usando la unidad.
- **Reparar**: respalda tus archivos primero, ya que podrías perder datos. Con autorización de administrador, Nigate desmonta el volumen, lo que interrumpe la lectura y escritura en curso, y ejecuta `ntfsfix` para corregir problemas básicos. Si la reparación tiene éxito, el volumen siempre se monta en modo de solo lectura. Para escribir, activa **Lectura y escritura** manualmente. Si la reparación falla, anota el error y evita repetirla si la unidad contiene datos importantes.
- **Cambiar nombre**: ingresa una nueva etiqueta para el volumen. Nigate desmonta el dispositivo, actualiza la etiqueta NTFS y el nombre de la partición y luego restablece el modo anterior, ya sea de solo lectura o de lectura y escritura. El nombre debe tener entre 1 y 32 caracteres y no puede incluir `\\ / : * ? " < > |`. No transfieras archivos durante esta operación.

### Diferencia entre desmontar y expulsar

| Acción | Montaje del sistema de archivos | Conexión del dispositivo | Cómo volver a usarlo |
| --- | --- | --- | --- |
| Desmontar | Se desmonta el sistema de archivos | El dispositivo sigue conectado | Actualiza la lista y vuelve a montarlo |
| Expulsar | Se desmonta al expulsar el dispositivo | Se le solicita al sistema que desconecte el dispositivo | Vuelve a conectar el dispositivo |

Desmontar una unidad no equivale a desconectarla de forma segura. Selecciona **Expulsar** y espera la confirmación antes de desconectarla físicamente.

### Formateo

Al formatear, se eliminan todas las particiones y todos los datos del disco. Esta acción no se puede deshacer. Nigate vuelve a crear la estructura de todo el disco con un mapa de particiones GPT y un sistema de archivos NTFS. No se limita a borrar el volumen seleccionado. Primero respalda tus datos y verifica que la unidad y su capacidad correspondan al disco que quieres formatear.

Por seguridad, solo se permite el formateo cuando macOS confirma que seleccionaste un disco físico externo completo, que no es el disco de arranque y que tampoco es un disco interno, virtual o sintetizado ni una imagen de disco. La información del dispositivo, la partición y el protocolo debe estar completa y ser coherente. Si falta algún dato, se desconoce o hay contradicciones, se bloquea el formateo. Mientras se formatea el disco, no desconectes la unidad, no apagues la Mac ni fuerces la salida de la app.

### Montaje automático en modo de lectura y escritura

Al analizar los volúmenes NTFS, Nigate vuelve a montar en modo de lectura y escritura los que **ya están montados en modo de solo lectura**. No es necesario que la ventana esté abierta. Se omiten los dispositivos que no están montados, los que ya están en modo de lectura y escritura y los que no se reconocen. El montaje automático puede requerir autorización de administrador.

Volver a solo lectura cambia el modo de montaje sin reparar el volumen. Si eliges esta opción o la reparación manual tiene éxito, el volumen queda en modo de solo lectura durante la conexión actual hasta que actives **Lectura y escritura** manualmente.

## Capítulo 6. Configuración de la app

Aquí están el inicio de sesión, el idioma, la apariencia y la prevención del reposo.

### Configuración

En **General**, elige el idioma de la interfaz y configura **Abrir al iniciar sesión** y **Pestaña al iniciar**.

En **Configuración → Estado y avisos** puedes activar o desactivar cada opción por separado:

- **Avisos en la Dynamic Island**: muestra el progreso de las operaciones y los mensajes temporales en la parte superior de la ventana principal.
- **Anillo de progreso en la barra de menús**: está activado de forma predeterminada. Si lo desactivas, solo se oculta el anillo de la barra de menús.
- **Estado dinámico en la barra de menús**: el ícono cambia de color según el estado de montaje de los discos y pulsa al leer, escribir o eliminar datos.

En **Operaciones y seguridad**, activa **Recordar la contraseña hasta salir** para reutilizar la contraseña de administrador al montar volúmenes y realizar otras operaciones. La contraseña solo se conserva en la memoria hasta que sales de la app y no se guarda en el llavero. El botón **Olvidar la contraseña actual**, a la derecha de **Contraseña actual**, está desactivado si no hay ninguna contraseña en la memoria. Si desactivas la opción de recordar la contraseña o la borras de la memoria, Nigate te la volverá a pedir la próxima vez que necesite autorización.

En **Operaciones y seguridad**, la opción **Confirmar operaciones por lotes** está activada de forma predeterminada. Solo se pide confirmación si la operación afecta a varios dispositivos. Varios volúmenes del mismo dispositivo cuentan como un solo dispositivo.

La sección **Avanzado** está contraída de forma predeterminada. Haz clic en cualquier parte de la fila del título para expandirla o contraerla. El interruptor **Prevención inteligente del reposo** solo controla el modo inteligente (ícono verde azulado). Para elegir **Nunca entrar en reposo** (ícono café), haz clic en la taza de café de la barra de título.

El **Motor de montaje** predeterminado es `ntfs-3g` (compatibilidad). FSKit requiere macOS 15.4 o posterior y la extensión de FSKit de Nigate instalada y activada. Aunque la actives en Configuración del Sistema, solo podrás elegir FSKit cuando la extensión esté lista.

Al cerrar la ventana, Nigate sigue en la barra de menús. Usa su ícono para volver a abrir la ventana o administrar los dispositivos NTFS. Tus preferencias de idioma y apariencia se guardan automáticamente. También puedes controlar la prevención del reposo desde la barra de título.

**Fondos personalizados**: haz clic en {icon:cyber-eye} **Ojo cibernético** en la barra de herramientas superior y elige **Agregar imagen o video** en **Configuración del fondo**. El máximo es de 10 MB por imagen y 200 MB por video. Puedes tener hasta 11 fondos personalizados en total, sin contar los fondos incluidos. Si el contenido del archivo es idéntico, la app no vuelve a importar la imagen aunque le cambies el nombre. Si llegas al límite, usa **Eliminar fondo** para quitar primero un fondo personalizado anterior.

Para eliminar varios fondos a la vez, haz clic en **Seleccionar varios** en **Fondos personalizados**. Marca las imágenes o los videos que quieras eliminar o haz clic en **Seleccionar todo**. Haz clic en **Eliminar lo seleccionado** y confirma. Solo se eliminan las copias de la app. Los archivos originales quedan intactos.

### Prevención del reposo y protección del estado

Haz clic en el ícono de la taza de café en la barra de título para alternar entre los modos **Permitir reposo → Nunca entrar en reposo → Prevención inteligente del reposo → Permitir reposo**. La opción predeterminada es Prevención inteligente del reposo. La protección del estado bloquea este control.

- **Permitir reposo**: Nigate no impide que la Mac entre en reposo.
- **Nunca entrar en reposo**: impide en todo momento que la Mac entre en reposo por inactividad, incluso cuando la unidad está inactiva. Usa este modo para tareas de larga duración.
- **Prevención inteligente del reposo**: Nigate solo supervisa los discos montados. Mientras detecta actividad en el disco, impide que la Mac entre en reposo. Unos 20 segundos después de que termina la actividad, vuelve a permitir el reposo. Si no hay discos montados, Nigate no impide el reposo de forma continua.

Cuando sales de la app, Nigate deja de impedir el reposo. Mantén presionado el escudo de la barra de título durante 3 segundos para activar o desactivar la protección del estado. Esta función ayuda a evitar cambios accidentales, pero no protege contra fallas de los discos ni pérdidas de datos.

## Capítulo 7. Solución de problemas

### ¿Por qué mi volumen está en modo de solo lectura?

De forma predeterminada, macOS monta los volúmenes NTFS en modo de solo lectura. En la página Dependencias, verifica que MacFUSE y `ntfs-3g` estén listos y selecciona **Lectura y escritura**. Si usaste el inicio rápido o la hibernación de Windows, primero vuelve a conectar la unidad al equipo con Windows y apágalo por completo.

### El montaje falla o se agota el tiempo de espera

Vuelve a verificar las dependencias, cierra las demás apps que estén usando la unidad y comprueba que hayas autorizado la operación como administrador. Si Windows no se apagó correctamente, es posible que el sistema de archivos presente inconsistencias. Si se agota el tiempo de espera, actualiza la lista de dispositivos antes de volver a intentarlo. Evita hacer varios intentos seguidos mientras se transfieren archivos.

### Error `Resource busy`

Cierra las ventanas del Finder y las apps que estén usando el volumen y vuelve a intentar la operación original. Si sospechas que hay un problema con el sistema de archivos, respalda tus datos importantes antes de seleccionar **Reparar** en la tarjeta del dispositivo y autorizar la operación como administrador. Si el problema persiste, anota el error y solicita ayuda en lugar de ejecutar comandos destructivos en Terminal sin tener la certeza de que el identificador del disco sea el correcto.

### Aparece `umount: Operation not permitted` aunque la contraseña sea correcta

El problema no es la contraseña. Para montar el volumen en modo de lectura y escritura, primero hay que desmontarlo. En las versiones más recientes de macOS, Disk Arbitration suele denegar la ejecución de `sudo umount`. En ese caso, Nigate usa `diskutil unmount`. Si el problema persiste:

1. Cierra las ventanas del Finder y las apps que estén usando el disco.
2. En **Configuración del Sistema → Privacidad y seguridad**, permite que Nigate acceda a **Volúmenes extraíbles**.
3. Si es necesario, también otórgale **Acceso total al disco**. Luego sal por completo de Nigate y vuelve a abrir la app.
4. Ingresa la contraseña que usas para iniciar sesión en tu Mac, no la de iCloud ni un PIN distinto que uses para desbloquear la pantalla.

### ¿Por qué el volumen sigue en modo de solo lectura después de repararlo?

Es normal que el volumen quede en modo de solo lectura tras una reparación manual exitosa. Para escribir, activa **Lectura y escritura** manualmente. Si no puedes activar este modo, ten en cuenta lo siguiente. Las funciones de `ntfsfix` son limitadas y es posible que solo se reparen algunos metadatos. En Windows, ejecuta `chkdsk` con privilegios de administrador para revisar la unidad. Si no puedes acceder a datos importantes, deja de escribir en la unidad y da prioridad a la recuperación de los datos.

### MacFUSE está desactualizado o su extensión está bloqueada después de actualizar macOS

En la página Dependencias, despliega la sección MacFUSE y sigue los pasos de actualización que se indican ahí. Autoriza la extensión verificada en **Configuración del Sistema → Privacidad y seguridad**. Los nombres de las opciones varían según la versión de macOS. No dejes Gatekeeper desactivado. Si algún paso de la documentación requiere un cambio temporal en la configuración de seguridad, sigue las advertencias y restablece la configuración en cuanto termines. Si tu Mac con chip de Apple sigue sin poder cargar la extensión del kernel, consulta la sección **Desactivar SIP** más arriba.

### ¿Dónde está mi dispositivo después de desmontarlo?

Al desmontar el sistema de archivos, el dispositivo sigue conectado. Actualiza la lista de dispositivos para volver a montarlo. Selecciona **Expulsar** antes de desconectarlo.

Para obtener más ayuda, consulta el [centro de solución de problemas](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Al reportar un problema, incluye la versión de macOS, los detalles del dispositivo, la operación que realizaste y el mensaje de error completo. Nunca incluyas contraseñas ni el contenido de tus archivos personales.

## Especial: Cyberpunk 2027

### Cambia el fondo con el Ojo cibernético

Haz clic en {icon:cyber-eye} **Ojo cibernético** en la barra de herramientas superior para abrir **Configuración del fondo**. Para aplicar este tema, ve a **Fondos incluidos** y selecciona la escena nocturna marcada con un recuadro azul en la imagen de abajo. Si prefieres usar tu propia imagen o video como fondo, haz clic en **Agregar imagen o video**.

![Vista previa del tema aplicado con el Ojo cibernético](images/cyberpunk2027.jpg)

### En cuanto entregue este pedido

> [!CHAT-LEFT] David: Lucy, en cuanto entregue este pedido, nos consigo un depa en Country Garden.
> [!CHAT-RIGHT] Lucy: David, primero desactiva la aceptación automática de pedidos.
> [!CHAT-SYSTEM] Sistema: Tienes un nuevo pedido de comida a domicilio. Atiéndelo lo antes posible.

![Vista de la calle](images/street2027.jpg)

### Más allá de Night City

En Night City, David tiene un Sandevistan. En la vida real, solo tiene una moto eléctrica y una cuenta regresiva que lo trae con el alma en un hilo en cada entrega.

En Night City, Lucy sueña con escapar de la ciudad. En la vida real, tal vez solo espera que hoy su turno termine un poco antes y que, pese al dolor, las piernas y los pies le aguanten para volver caminando al cuarto que renta.

Ojalá en este mundo David y Lucy puedan ir juntos a la Luna.

### El último monólogo

A David Martínez nunca se le pasó por la cabeza gobernar Night City. Ni una sola vez. Al principio, si apretó los dientes y dejó que le metieran a la fuerza un Sandevistan en la columna, fue solo para terminar de pagar la colegiatura y la renta por las que su mamá se había matado trabajando. Después, si se jugó la vida aceptando un encargo de alto riesgo tras otro, fue solo para juntar lo suficiente para comprarle a Lucy, la chica que amaba, un boleto a la Luna. Creía que si corría lo bastante rápido, aguantaba lo que le echaran y se hacía instalar el equipo más caro, podría salir por su propio esfuerzo de esa ciudad que se comía viva a la gente.

Pero no fue sino hasta el final, cuando Adam Smasher lo hizo pedazos en la azotea de la Torre Arasaka, que lo entendió: en una pista de carreras donde las reglas mismas están diseñadas para obligarte a acelerar sin parar, que alguien común y corriente intente ganar el juego llevando su cuerpo más allá del límite es, de por sí, una apuesta en la que está condenado a perderlo todo.
