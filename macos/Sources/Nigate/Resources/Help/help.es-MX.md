# Guía de Nigate

## Capítulo 1. Primeros pasos

Primero revisa para qué sirve Nigate y qué riesgos implica; después comprueba las dependencias.

### Información general y seguridad

Nigate es una app nativa de macOS desarrollada con Swift y SwiftUI. Detecta las particiones NTFS mediante los servicios de disco de macOS. Para escribir en los volúmenes, Nigate usa `ntfs-3g` con macFUSE de forma predeterminada.

| Motor de montaje | Sistema | Requisitos |
| --- | --- | --- |
| ntfs-3g (compatibilidad), predeterminado | macOS 14+ | macFUSE y `ntfs-3g`. `fswatch` es opcional. |
| FSKit (experimental) | macOS 15.4+ | En la versión actual aparece en gris y no se puede seleccionar. La firma de la app no incluye el permiso que requiere FSKit. |

FSKit solo cambia la forma de montar los volúmenes. La reparación y el formateo aún pueden requerir herramientas externas.

> [!IMPORTANT]
> Montar, reparar o formatear un disco puede afectar los datos que contiene. Primero respalda tus archivos importantes. Durante las transferencias, no desconectes la unidad ni fuerces la salida de la app. `ntfsfix` solo corrige algunos problemas de NTFS y no sustituye a `chkdsk` de Windows.

La app no desactiva Gatekeeper ni modifica la configuración de seguridad de todo el sistema. Antes de instalar macFUSE o una extensión del sistema, verifica que el instalador provenga de una fuente confiable.

Si eliges **Con contraseña (predeterminada)**, Nigate recibe tu contraseña de administrador y se la pasa a macOS para que la verifique. Si eliges **Por el sistema**, macOS verifica tu identidad directamente y Nigate no recibe tu contraseña. Las versiones compiladas desde el código fuente o con firma ad hoc no admiten este último método.

### Primeros pasos y dependencias

1. En **Dependencias del sistema**, selecciona **Verificar dependencias**. Para el motor predeterminado, elige **Instalar dependencias con un clic** y sigue las indicaciones de Terminal y macOS para instalar los componentes que falten, incluidos Xcode Command Line Tools y Homebrew si son necesarios.
2. Después de instalar los componentes o autorizar la extensión de macFUSE, selecciona **Verificar dependencias** otra vez. Comprueba que `ntfs-3g` y macFUSE estén listos. En la versión actual, omite el paso de FSKit del capítulo 2.
3. Conecta la unidad, selecciona **Actualizar** en **Dispositivos NTFS** y verifica el nombre y el identificador del volumen. Si necesitas escribir en un volumen de solo lectura, selecciona **Lectura y escritura** y autoriza la operación cuando se te solicite.

## Capítulo 2. Preparar la Mac

> [!IMPORTANT]
> Las capturas y la animación de este capítulo ilustran versiones anteriores. No son instrucciones de instalación. No copies los comandos ni los ajustes de seguridad que aparecen en ellas.

### Verifica la descarga

Si no confías en el origen de la app o macOS indica que está dañada, no la abras. Vuelve a descargarla de la página oficial de versiones y verifica la descarga. Si el aviso persiste, no fuerces la apertura.

![](images/1.jpg)

### Autoriza solo Nigate

Si el único aviso es que macOS no puede verificar al desarrollador y ya comprobaste que la app es confiable, después de intentar abrirla ve a **Configuración del Sistema → Privacidad y seguridad**. Si aparece **Abrir de todos modos**, úsalo solo para Nigate. Mantén Gatekeeper activado.

![](images/2.jpg)

![](images/3.jpg)

![](images/4.jpg)

### Autoriza la extensión de macFUSE

Si macOS bloquea la extensión al instalar macFUSE, comprueba que el instalador y el desarrollador correspondan a la versión oficial. Solo entonces sigue las indicaciones de macOS para autorizar esa extensión. Guarda tu trabajo si necesitas reiniciar la Mac.

![](images/5.jpg)

![](images/6.jpg)

![](images/7.jpg)

#### Seguridad de arranque en una Mac con chip de Apple

**Seguridad reducida no equivale a desactivar la Protección de la Integridad del Sistema (SIP) ni es un paso habitual para instalar Nigate.** Solo si tu versión de macFUSE necesita cargar una extensión del kernel, consulta la documentación oficial de Apple y macFUSE para decidir si debes cambiar la política de seguridad de arranque. Mantén la SIP activada.

![](images/8.jpg)

![](images/9.gif)

![](images/10.jpg)

![](images/11.jpg)

![](images/12.jpg)

![](images/13.jpg)

![](images/14.jpg)

![](images/15.jpg)

![](images/16.jpg)

![](images/17.jpg)

### Activa la extensión de FSKit de Nigate (solo en versiones autorizadas)

Omite este paso en la versión actual. Aunque actives la extensión, FSKit seguirá sin estar disponible.

Si tu versión de Nigate está firmada con el permiso de FSKit y usas macOS 15.4 o posterior, ve a **Configuración del Sistema → General → Ítems de inicio y extensiones → Extensiones del sistema de archivos**. Activa **Nigate**, regresa a la app y selecciona **Verificar dependencias**. Espera a que el estado de FSKit cambie a **Disponible** y luego elige **Configuración → Experimental → Motor de montaje → FSKit**.

![](images/18.jpg)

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

**Cómo identificar el formato:** selecciona el volumen en Utilidad de Discos. APFS y exFAT no aparecen en la lista porque Nigate solo muestra volúmenes NTFS. **No formatees el disco para que Nigate lo reconozca.**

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

### ¿Qué diferencia hay entre la memoria y el almacenamiento? <!-- toc: Memoria y almacenamiento -->

El espacio disponible que muestra la tarjeta de Nigate indica **cuánto espacio queda en ese volumen para guardar archivos**, no cuánta memoria libre tiene tu Mac. Cuando abres una foto, la app la procesa en la memoria. Si guardas los cambios en un disco externo, cierras la app y expulsas el disco, podrás volver a abrir la foto con los cambios la próxima vez que lo conectes.

<!-- carousel -->
![La memoria RAM es un espacio de trabajo temporal y el disco guarda los archivos a largo plazo](images/19.jpg)
![Comparación de velocidad, capacidad y durabilidad de discos duros (HDD), SSD SATA, SSD M.2 NVMe y unidades externas](images/20.jpg)
![Usos y velocidades de transferencia típicas de los discos WD Green, WD Blue, WD Black, WD Red y WD Purple](images/21.jpg)
![Guía de compra de SSD: clasificación de marcas y comparación de tipos de memoria flash NAND](images/22.jpg)

| Característica | Memoria (RAM) | Almacenamiento (SSD / HDD) |
| --- | --- | --- |
| **Función** | Guarda temporalmente los programas y datos que usa la CPU | Conserva el sistema, las apps y los archivos a largo plazo |
| **Al cortar la corriente** | Se pierden los datos de la memoria | Se conservan los datos guardados |
| **Velocidad de lectura y escritura** | El tiempo de acceso suele medirse en nanosegundos | Un SSD NVMe puede alcanzar miles de MB/s en lectura y escritura secuenciales. Un HDD suele ser más lento |
| **Capacidades comunes** | 16 GB, 32 GB | 512 GB, 1 TB, 2 TB o más |
| **En qué influye** | En la fluidez al usar varias apps a la vez | En la velocidad de arranque y carga, y en cuántas apps puedes instalar y cuántos archivos puedes guardar |
| **Tipos comunes** | Módulos DDR4 o DDR5, o memoria integrada en la placa | SSD M.2 NVMe, SSD SATA, disco duro mecánico |

### ¿Qué significan los colores de los discos duros? <!-- toc: Colores de los discos WD -->

Western Digital (WD) usa colores para distinguir sus líneas de productos. No tienen relación con los indicadores de estado de Nigate. **La etiqueta del disco indica para qué se diseñó. Consulta la tarjeta del volumen para saber si puedes escribir en él en este momento.**

| Serie | Enfoque | Velocidad de giro habitual | Carga de trabajo | Usos típicos | Precio relativo |
| --- | --- | --- | --- | --- | --- |
| **WD Green (verde)** | Ahorro de energía | Unas 5400 rpm | Uso ligero e intermitente | Datos de consulta poco frecuente, descargas | Bajo |
| **WD Blue (azul)** | Uso doméstico general | 5400 o 7200 rpm | Lectura y escritura diarias | Computadoras de casa y oficina | Bajo |
| **WD Red / Red Plus / Red Pro (rojo)** | NAS | De 5400 a 7200 rpm aprox. | Funcionamiento continuo, optimizado para RAID | NAS de varias bahías, como los de Synology o QNAP | Medio a alto |
| **WD Black (negro)** | Alto rendimiento | Por lo general, 7200 rpm | Lectura y escritura frecuentes de archivos grandes | Videojuegos, edición de video, estaciones de trabajo | Alto |

El disco morado (WD Purple) que aparece en la tercera imagen del carrusel anterior está diseñado para la escritura continua, como la grabación de video de vigilancia. Las velocidades y los precios que se muestran son solo una referencia. La velocidad de giro y el plazo de garantía dependen del modelo. **El color por sí solo no indica cuánto durará un disco.**

## Capítulo 4. Interfaz y estado

La barra de título, la barra de menús y las tarjetas de volumen usan los mismos íconos y colores.

### Guía de íconos

**Navegación**

- {sf:puzzlepiece.extension} Dependencias　·　{sf:externaldrive} Dispositivos NTFS
- {sf:questionmark.circle} Ayuda　·　{sf:gearshape} Configuración

**Barra de título**

- {sf:cup.and.saucer.fill} Modos de reposo
- {sf:lock.shield} Protección del estado (mantén presionado o desliza)
- {sf:power} Salir　·　{sf:heart.fill} Apoyo
- {icon:cyber-eye} Ojo cibernético　·　{sf:info.circle} Acerca de
- {sf:sun.max.fill} Apariencia clara　·　{sf:moon.fill} Apariencia oscura

**Indicador de estado**: el punto pequeño junto al título.

- {sf:circle.fill:green} Verde: todos los volúmenes montados en lectura y escritura
- {sf:circle.fill:orange} Naranja: todos los volúmenes montados en solo lectura
- {sf:circle.fill:gray} Gris: nada montado (no se reconoció ningún volumen NTFS o todos están desmontados)
- {sf:circle.fill:red} Rojo: falta una dependencia esencial (solo barra de título; el ícono de la barra de menús no se pone rojo por esto)

Varios estados aparecen en segmentos de igual ancho de izquierda a derecha: verde, naranja y luego gris, sin importar la cantidad de volúmenes. El color del ícono de la barra de menús se describe en la siguiente sección.

**Acciones del dispositivo**

- {sf:arrow.clockwise} Actualizar　·　{sf:externaldrive} Montar
- {sf:pencil} Lectura y escritura　·　{sf:eye} Restablecer solo lectura
- {sf:eject} Desmontar volumen　·　{sf:externaldrive.badge.xmark} Expulsar todo el dispositivo
- {sf:wrench.and.screwdriver} Reparar　·　{sf:character.cursor.ibeam} Cambiar el nombre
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
- Cancelar, cerrar el cuadro o cerrar la ventana detiene el anillo. Si están activados los avisos en la Dynamic Island y los de cancelación, verás brevemente qué operación cancelaste. El aviso solo indica que cancelaste la confirmación; no deshace lo que ya se ejecutó.
- Si confirmas, el anillo sigue hasta que termina el formato de todo el disco.

## Capítulo 5. Usar la lista de volúmenes

Cuando conectas una unidad NTFS, Nigate la analiza y muestra los volúmenes reconocidos en **Dispositivos NTFS**. Cada tarjeta muestra el nombre del volumen, el identificador del disco o la partición que lo contiene, el punto de montaje, el espacio disponible y la capacidad total del volumen. Selecciona **Actualizar** para repetir el análisis. Con los controles de acciones en grupo, puedes montar varios volúmenes, restablecer el modo de solo lectura, desmontarlos o expulsar los discos correspondientes si admiten la operación elegida.

**Grupos de volúmenes:** al contraer un grupo, el número de volúmenes y las cifras de capacidad y uso solo incluyen los volúmenes NTFS de ese disco. Contraerlo no cambia el alcance de las acciones. **Expulsar todos desconecta todos los volúmenes de cada disco afectado, incluso los que no son NTFS.** Guarda los archivos y espera a que terminen las transferencias.

### Qué hace cada acción

- **Solo lectura**: puedes leer los archivos, pero no modificarlos. El inicio rápido o la hibernación de Windows pueden dejar el sistema de archivos en un estado inseguro. Apaga Windows por completo antes de volver a conectar la unidad a tu Mac.
- **Lectura y escritura**: cierra las apps que usen el volumen, selecciona **Lectura y escritura** y autoriza la operación cuando se te solicite. Nigate vuelve a montar el volumen con el motor elegido. Si el montaje con FSKit falla, no cambia automáticamente a `ntfs-3g`.
- **Volver a solo lectura**: Nigate vuelve a montar el volumen en modo de solo lectura según el motor elegido. No repara el volumen ni deshace los cambios ya guardados.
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

Si activas esta opción, Nigate revisa los volúmenes NTFS aunque la ventana esté cerrada. Es posible que necesites autorización de administrador.

| Estado del volumen NTFS | Qué hace Nigate |
| --- | --- |
| Montado en modo de solo lectura | Intenta volver a montarlo en modo de lectura y escritura. |
| Ya permite escribir o no está montado | Lo omite. |
| Elegiste **Volver a solo lectura** o la reparación manual tuvo éxito | Lo deja en modo de solo lectura durante esta conexión hasta que selecciones **Lectura y escritura**. |

## Capítulo 6. Configuración de la app

Aquí están el inicio de sesión, el idioma, la apariencia y la prevención del reposo.

### Configuración

En **General**, elige el idioma de la interfaz y configura **Abrir al iniciar sesión** y **Pestaña al iniciar**.

En **Configuración → Estado y avisos** puedes activar o desactivar cada opción por separado:

- **Avisos en la Dynamic Island**: muestra el progreso de las operaciones y los mensajes temporales en la parte superior de la ventana principal.
- **Mostrar cancelaciones en la Dynamic Island**: está desactivado de forma predeterminada. Si también activas **Avisos en la Dynamic Island**, verás brevemente el nombre de la operación que cancelaste.
- **Anillo de progreso en la barra de menús**: está activado de forma predeterminada. Si lo desactivas, solo se oculta el anillo de la barra de menús.
- **Estado dinámico en la barra de menús**: el ícono cambia de color según el estado de montaje de los discos y pulsa al leer, escribir o eliminar datos.

En **Configuración → Operaciones y seguridad**, elige cómo quieres que Nigate guarde tu contraseña de administrador:

- **Recordar la contraseña durante esta sesión** (opción predeterminada): Nigate la guarda cifrada solo en la memoria y la borra al salir de la app. Cerrar la ventana no equivale a salir de Nigate.
- **Recordar la contraseña siempre**: Nigate solo la guarda en el llavero de macOS si eliges expresamente esta opción. Es posible que macOS te pida autorización.

También puedes marcar **Recordar la contraseña** en el cuadro de diálogo de contraseña y elegir cómo guardarla. Si desmarcas la casilla, Nigate solo la usa para la operación actual, sin guardarla en la caché ni en el llavero.

En ambos casos, bloquear la pantalla no borra la contraseña. Puedes borrarla en cualquier momento con **Olvidar la contraseña actual**. Con `--fresh` no puedes guardarla de forma permanente.

La autorización por el sistema requiere una instalación protegida en Aplicaciones, firmada con un certificado Developer ID válido y con el controlador dedicado y el servicio auxiliar incluidos. Instala y administra el **Servicio auxiliar de autorización** en **Configuración → Experimental**. Una vez que macOS lo apruebe, ve a **Método de autorización** en la misma sección y vuelve a elegir **Por el sistema**. Al cambiar de método, se borra la contraseña recordada.

Este método solo admite particiones NTFS externas con un identificador verificable. Con `ntfs-3g` solo puedes montarlas en modo de lectura y escritura, desmontarlas o volver al modo de solo lectura. Nigate no cambia automáticamente a la autorización con contraseña.

Si activas **Mantener la autorización durante esta sesión**, la autorización vence cuando sales por completo de Nigate o se pierde la conexión con el servicio auxiliar. Puedes hacer clic en **Revocar autorización** en cualquier momento. Es posible que macOS vuelva a pedirte que verifiques tu identidad.

En **Operaciones y seguridad**, la opción **Confirmar operaciones por lotes** está activada de forma predeterminada. Solo se pide confirmación si la operación afecta a varios dispositivos. Varios volúmenes del mismo dispositivo cuentan como un solo dispositivo.

En **Operaciones y seguridad → Modo de reposo**, elige **Permitir el reposo**, **Prevención inteligente del reposo** o **Nunca entrar en reposo**. Nigate recuerda tu elección.

**Protección del estado** impide cambiar el modo de reposo desde la configuración, la barra de título y la barra de menús. De forma predeterminada, la protección dura hasta que sales de Nigate. Para activarla cada vez que abras la app, activa **Restaurar la protección cada vez que se inicia Nigate** justo debajo.

Si desactivas solo esa opción, el modo sigue protegido durante la sesión actual. Si desactivas **Protección del estado** o desbloqueas el modo con el escudo de la barra de título de la ventana principal o del panel de la barra de menús, también se desactiva la restauración automática.

El **Motor de montaje** predeterminado es `ntfs-3g` (compatibilidad) con macFUSE. En la versión actual, FSKit (no disponible) aparece en gris y no se puede seleccionar. Solo puedes elegirlo si la firma de la app incluye el permiso de FSKit y la extensión está lista (capítulo 2).

**Herramienta de línea de comandos: iniciador integrado `nigate`**

Si ejecutas Nigate desde el código fuente, usa `swift run nigate --help` en la raíz del proyecto para ver los comandos disponibles. No necesitas un enlace global. `-i` y `-u` modifican dependencias compartidas del sistema. Las opciones `--uninstall-cli` y `--uninstall` de la tabla solo funcionan con la app instalada.

Ejecuta los comandos en Terminal. `nigate` no monta volúmenes.

| Comando | Resultado |
| --- | --- |
| `nigate` | Abre la ventana principal. |
| `nigate -d` o `nigate --devices` | Abre **Dispositivos NTFS**. |
| `nigate -s` o `nigate --settings` | Abre **Configuración**. |
| `nigate -i` o `nigate --install-deps` | Instala las dependencias de lectura y escritura NTFS en la terminal actual. |
| `nigate -u` o `nigate --uninstall-deps` | Desinstala `ntfs-3g`, macFUSE y `fswatch`. Conserva Homebrew y las herramientas de línea de comandos de Xcode. |
| `nigate --uninstall-cli` | Elimina únicamente el enlace simbólico `/usr/local/bin/nigate` si apunta a esta edición. Conserva la app, la configuración y las dependencias. |
| `nigate --uninstall` | Primero sal por completo de Nigate desde la barra de menús. Confirma en Terminal para mover la edición actual de su ubicación estándar al Basurero y eliminar el enlace del comando. |
| `nigate -h` o `nigate --help` | Muestra cómo usar el comando en Terminal. |
| `nigate -v` o `nigate --version` | Muestra la versión. |

Estos comandos funcionan tanto en Full como en Lite. Las ubicaciones estándar son `/Applications/Nigate.app` (Full) y `/Applications/Nigate-Lite.app` (Lite).

Si la otra edición sigue instalada, `nigate --uninstall` conserva los datos compartidos y las dependencias. Al desinstalar la última copia, se eliminan la configuración de Nigate, los fondos personalizados, la caché y el elemento de inicio de sesión del usuario actual. Por separado, se te pregunta si quieres desinstalar `ntfs-3g`, macFUSE y `fswatch`. Presiona Retorno para conservarlos.

Expulsa todos los volúmenes FUSE antes de quitar dependencias. Ejecuta `nigate -u` sin `sudo`. La opción `--uninstall` no elimina Homebrew ni las herramientas de línea de comandos de Xcode instaladas por separado. Para quitarlos, ejecuta `nigate -u` antes de desinstalar la app y agrega `--with-homebrew` para Homebrew o `--with-clt` para las herramientas. Puedes combinar ambas opciones: `nigate -u --with-homebrew --with-clt`. Para cada elemento, escribe `y` para confirmar o presiona Retorno para conservarlo.

**Advertencia:** al desinstalar Homebrew también se eliminan los demás paquetes que instaló. Quitar las herramientas de línea de comandos de Xcode puede afectar a Homebrew, Git y la compilación, pero no elimina Xcode.

`nigate -i` usa el instalador de la app para instalar las herramientas de línea de comandos de Xcode, Homebrew, macFUSE y `ntfs-3g` cuando hagan falta. También intenta instalar la herramienta opcional `fswatch`. Ejecuta el comando sin `sudo`, sigue las indicaciones del sistema y vuelve a verificar las dependencias en Nigate.

La primera vez que abres la app desde su ubicación estándar, Nigate intenta crear un enlace simbólico en `/usr/local/bin/nigate` si el iniciador es ejecutable y la ruta está libre. Abrir la app desde una imagen de disco no cuenta como primer intento. Si instalar la herramienta de línea de comandos requiere autorización de administrador, macOS la solicita por separado. Nigate no recibe tu contraseña durante la instalación.

En **Configuración** → **Operaciones y seguridad** → **Herramienta de línea de comandos**, elige **Instalar**. Si la herramienta ya está instalada, también puedes desinstalarla ahí. Si arrastras la app fuera de su ubicación estándar, el enlace deja de funcionar. Después de reinstalar Nigate, puedes reparar ahí el enlace roto que dejó la otra edición. Nigate no sobrescribe otros comandos.

Si tienes un alias anterior, elige **Instalar y reparar** o **Reparar alias**. La reparación convierte en comentario la línea de `~/.zshrc` con el alias que apunta a `nigate.shortcut`. Cierra y vuelve a abrir Terminal.

Al cerrar la ventana, Nigate sigue en la barra de menús. Usa su ícono para volver a abrir la ventana o administrar los dispositivos NTFS. Tus preferencias de idioma y apariencia se guardan automáticamente. También puedes controlar la prevención del reposo desde la barra de título.

**Fondos personalizados**: haz clic en {icon:cyber-eye} **Ojo cibernético** en la barra de herramientas superior y elige **Agregar imagen o video** en **Configuración del fondo**. El máximo es de 10 MB por imagen y 200 MB por video. Puedes tener hasta 11 fondos personalizados en total, sin contar los fondos incluidos. Si el contenido del archivo es idéntico, la app no vuelve a importar la imagen aunque le cambies el nombre. Si llegas al límite, usa **Eliminar fondo** para quitar primero un fondo personalizado anterior.

Para eliminar varios fondos a la vez, haz clic en **Seleccionar varios** en **Fondos personalizados**. Marca las imágenes o los videos que quieras eliminar o haz clic en **Seleccionar todo**. Haz clic en **Eliminar lo seleccionado** y confirma. Solo se eliminan las copias de la app. Los archivos originales quedan intactos.

### Prevención del reposo y protección del estado

Haz clic en el ícono de la taza de café en la barra de título para alternar entre los modos **Permitir reposo → Nunca entrar en reposo → Prevención inteligente del reposo → Permitir reposo**. La opción predeterminada es Prevención inteligente del reposo. La protección del estado bloquea este control.

- **Permitir reposo**: Nigate no impide que la Mac entre en reposo.
- **Nunca entrar en reposo**: impide en todo momento que la Mac entre en reposo por inactividad, incluso cuando la unidad está inactiva. Usa este modo para tareas de larga duración.
- **Prevención inteligente del reposo**: Nigate solo supervisa los volúmenes NTFS montados. Mientras detecta actividad en ellos, impide que la Mac entre en reposo. Unos 20 segundos después de que termina la actividad, vuelve a permitir el reposo. Si no hay volúmenes NTFS montados, no bloquea el reposo.

Cuando sales de la app, Nigate deja de impedir el reposo. La protección del estado usa la opción «Deslizar» de forma predeterminada. En la barra de título de la ventana principal o en el panel de la barra de menús, arrastra el escudo hacia la derecha para bloquear el modo de reposo o hacia la izquierda para desbloquearlo. Si prefieres mantener presionado el escudo, elige «Mantener 3 s» en Configuración → Estado y avisos. Esta función ayuda a evitar cambios accidentales, pero no protege contra fallas de los discos ni pérdidas de datos.

## Capítulo 7. Solución de problemas

### ¿Por qué no aparece el volumen?

Revisa el formato en Utilidad de Discos. Nigate solo muestra tarjetas para volúmenes NTFS reconocidos, no para APFS ni exFAT. Si es NTFS, selecciona **Actualizar** y expande el grupo del disco.

### ¿Por qué sigue en modo de solo lectura?

macOS monta NTFS en modo de solo lectura de forma predeterminada. Comprueba que el motor elegido esté listo y selecciona **Lectura y escritura**. Si usaste el inicio rápido o la hibernación de Windows, apaga Windows por completo antes de volver a conectar la unidad.

### El montaje falla o se agota el tiempo de espera

Espera a que terminen las transferencias, selecciona **Actualizar** y luego **Verificar dependencias**. Cierra las apps que usen el volumen y revisa si falta alguna autorización. Si FSKit no está disponible, comprueba que macFUSE y `ntfs-3g` estén listos y elige manualmente **Configuración → Experimental → Motor de montaje → ntfs-3g (compatibilidad)**.

### ¿Por qué no puedo elegir FSKit?

La firma de la versión actual de Nigate no incluye el permiso que requiere FSKit. Por eso la opción sigue en gris aunque actives la extensión. No necesitas pagar por una cuenta de desarrollador de Apple. Usa `ntfs-3g` con macFUSE, la opción predeterminada.

#### FSKit para desarrolladores

El autor tiene un presupuesto limitado y por ahora no puede cubrir la cuota anual del Apple Developer Program. [Discusión sobre la firma de código para FSKit (xntfs #8)](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)

De forma predeterminada, el script de compilación no incluye la extensión de FSKit en el paquete de la app. Para incluirla, necesitas formar parte del Apple Developer Program y firmar la app y la extensión con tu certificado Developer ID. Una firma ad hoc no es suficiente. Instala un perfil de aprovisionamiento para la extensión que incluya el permiso para el módulo de FSKit (`com.apple.developer.fskit.fsmodule`).

En Terminal, exporta las siguientes variables de entorno:

- `DEVELOPER_ID_APPLICATION`: nombre de tu identidad de firma «Developer ID Application»
- `DEVELOPMENT_TEAM`: ID de tu equipo de desarrollo de Apple
- `FSKIT_PROVISIONING_PROFILE_SPECIFIER`: nombre del perfil instalado para la extensión

Desde la raíz del repositorio, ejecuta el siguiente comando:

```sh
FSKIT_RESTRICTED_ENTITLEMENTS=1 macos/Scripts/build.sh
```

Copia la app `Nigate.app` que acabas de compilar a `/Applications`. Verifica que la extensión esté en `Contents/Extensions` dentro del paquete de la app. Para comprobar si macOS la registró, ejecuta:

```sh
pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate
```

Si el comando no muestra resultados, la extensión podría estar incluida en el paquete de todos modos. Si aparece un registro, eso no garantiza que ya puedas usarla. Revisa el estado de FSKit en Nigate:

- **Extensión no detectada**: verifica que uses macOS 15.4 o posterior y que la extensión instalada esté firmada correctamente.
- **Aún sin activar**: activa Nigate en Configuración del Sistema (capítulo 2).
- **No disponible por el momento**: selecciona **Verificar dependencias** otra vez. Elige FSKit solo cuando su estado cambie a **Disponible**.

### Aparece `Resource busy` o `umount: Operation not permitted`

Cierra las ventanas del Finder y las apps que usen el volumen. Si macOS deniega el acceso, revisa en **Privacidad y seguridad** los permisos que solicita Nigate para esa operación. Concede solo los necesarios. Si el error persiste, anótalo y solicita ayuda. No ejecutes comandos destructivos.

### ¿Por qué el volumen sigue en modo de solo lectura después de repararlo?

Es normal tras una reparación manual exitosa. Para escribir, selecciona **Lectura y escritura**. `ntfsfix` solo corrige algunos problemas. Si es necesario, revisa el volumen con `chkdsk` en Windows. Si no puedes acceder a datos importantes, deja de escribir en la unidad y prioriza su recuperación.

### ¿Por qué macFUSE no está disponible si Homebrew indica que está instalado?

El registro de instalación de Homebrew no garantiza que las bibliotecas de macFUSE estén completas. Actualiza o reinstala una versión compatible de la fuente oficial, revisa la autorización de la extensión (capítulo 2) y selecciona **Verificar dependencias**.

### ¿Dónde está mi dispositivo después de desmontarlo?

Al desmontar el sistema de archivos, el dispositivo sigue conectado. Actualiza la lista de dispositivos para volver a montarlo. Selecciona **Expulsar** antes de desconectarlo.

### ¿Cerrar la ventana equivale a salir de Nigate?

No. Nigate sigue en la barra de menús. Espera a que terminen las operaciones de disco y elige **Salir** en ese menú.

### ¿Por qué `nigate` sigue abriendo un atajo anterior?

Un alias anterior puede tener prioridad sobre el iniciador. Revisa **Herramienta de línea de comandos** (capítulo 6), repara el alias y vuelve a abrir Terminal.

Para obtener más ayuda, consulta el [centro de solución de problemas](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues). Al reportar un problema, incluye la versión de macOS, los detalles del dispositivo, la operación que realizaste y el mensaje de error completo. Nunca incluyas contraseñas ni el contenido de tus archivos personales.

## Especial: Cyberpunk 2027

> [!ADVISORY]
> Antes de leer
>
> ![16+](images/cyberpunk2027/ratings/rating-16-plus.svg)
> ![Violencia](images/cyberpunk2027/ratings/rating-violence.svg)
> ![Sangre](images/cyberpunk2027/ratings/rating-blood.svg)
> ![Insinuaciones sexuales](images/cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Lenguaje vulgar](images/cyberpunk2027/ratings/rating-bad-language.svg)
> ![Crisis emocionales](images/cyberpunk2027/ratings/rating-distress.svg)
> ![Abuso de sustancias](images/cyberpunk2027/ratings/rating-substances.svg)
> ![Destellos rápidos](images/cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> Este especial incluye escenas de violencia y sangre, descripciones de muertes, insinuaciones sexuales y lenguaje vulgar. También aborda crisis emocionales y el abuso de sustancias adictivas, y contiene alusiones al suicidio. Este contenido puede resultar perturbador.
>
> Advertencia de fotosensibilidad
> Algunas escenas contienen destellos rápidos de luz. Si eres sensible a los estímulos luminosos, ten cuidado al verlas.
>
> Se recomienda la lectura a partir de los 16 años.

### Cambia el fondo con el Ojo cibernético

Haz clic en {icon:cyber-eye} **Ojo cibernético** en la barra de herramientas superior para abrir **Configuración del fondo**. Para aplicar este tema, ve a **Fondos incluidos** y selecciona la escena nocturna marcada con un recuadro azul en la imagen de abajo. Si prefieres usar tu propia imagen o video como fondo, haz clic en **Agregar imagen o video**.

![](images/cyberpunk2027/figures/2027-01.jpg)
<figcaption>Los fondos incluidos en las primeras versiones se tomaron de un video de [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) y de sus comentarios.</figcaption>

### Radio Night City (ニガテ) <!-- toc: Radio Night City -->

> [!RADIO]
> “¡Buenos días, Night City!
>
> ¡Ya salieron los resultados del sorteo de ayer de la ‘Lotería de la Muerte por Exceso de Trabajo’! Ni uno más ni uno menos: ¡treinta ganadores! Gracias a esa sentencia de muerte que llaman ‘Garantía de entrega a tiempo’, nomás en los cruceros se nos fueron diez repartidores. Y aun así hubo clientes que les pusieron mala calificación. Se me hace que a todos les van a descontar de la paga. Ni modo que los de atención al cliente de la plataforma se queden con la espinita.
>
> Otra ‘caída libre’ en una de las prepas de élite. La policía ya acordonó el edificio. ¿A cuál de esos cerebritos que se la viven resolviendo exámenes le debemos el numerito de hoy? Mientras tanto, en urgencias del hospital de al lado siguen tratando de salvar a los esclavos de la chamba que se desplomaron bajo el peso de las horas extra y las metas de rendimiento.
>
> ¿Y los pueblos que se tragó la ciudad? Pues ahí siguen, igual que siempre.
>
> Les habla su compa de siempre, vagabundo de la ciudad, pepenador del Metro, forajido y edgerunner: Juan Pérez. ¡Arranquemos juntos un nuevo día en la Ciudad de los Sueños!”
<figcaption>Origen de la señal: [{icon:bilibili} 小资历频道 · Bilibili ↗](https://www.bilibili.com/video/BV1JkCez9EVN/)<br>El guion de radio proviene del video original. Solo se modificó la presentación del locutor.</figcaption>

### SAMURAI: la máscara de Hannya y la rabia de la calle <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="images/cyberpunk2027/figures/2027-02.jpg" alt="Una máscara de demonio ruge entre las llamas: el tótem del rock de Night City que nunca se apaga" />
<img src="images/cyberpunk2027/figures/2027-03.jpg" alt="El alma del rock entre las sombras: se enciende la punta de un cigarro. El micro espera en silencio el grito que está por estallar." />
<img src="images/cyberpunk2027/figures/2027-04.jpg" alt="Un salto sobre el escenario: entre los reflectores y un mar de gente, una silueta prende fuego al corazón salvaje de Night City." />
<img src="images/cyberpunk2027/figures/2027-05.jpg" alt="Un abrazo bajo las luces de neón: ternura en tonos fríos, fugaz pero real en esta ciudad tan cruel." />
<img src="images/cyberpunk2027/figures/2027-06.jpg" alt="Manos entrelazadas: los dedos se cierran con fuerza sobre las muñecas. El azul turquesa se mezcla con el rosa y el violeta. Entre gemidos suaves y jadeos, el deseo se aviva." />
<figcaption>1: logo de SAMURAI (Cyberpunk 2077) · 2–5: Cyberpunk: Night City Stories</figcaption>

**El emblema de la rebeldía de los rockerboys.** SAMURAI era la banda de chrome rock de Johnny Silverhand. Su arma era la música. Con ella se enfrentaban a megacorporaciones como Arasaka y Militech, que explotaban a la gente y le arrebataban su humanidad. Esa máscara representaba lo que más temían las corporaciones: que los de abajo se rebelaran contra el sistema.

**Carne y metal, mitad demonio, mitad cromo.** Entre cortes e implantes, el cuerpo se transforma hasta que cuesta distinguir dónde termina lo humano y empieza la máquina. Así vive la gente común de Night City. Ni tu propio cuerpo te pertenece por completo.

**La ironía de ponerle precio a la rebeldía.** Décadas después de que la banda se separara, aquel logo tan radical se vende estampado en chamarras y todo tipo de mercancía producida en serie. Es un tema clásico del cyberpunk: el capitalismo se traga hasta el espíritu de rebeldía y te lo vende de vuelta.

**El símbolo de la resistencia acaba convertido en una etiqueta de marca.** Pero el espíritu de quienes viven al margen no les pertenece a las élites ni a las corporaciones. Es de la calle, de los pepenadores y de los edgerunners que viven fuera de la ley. No se dejan domar por ninguna megacorporación. Prefieren ser demonios antes que samuráis obedientes.

### David y Lucy en la vida real

En Night City, David tiene un Sandevistan. En la vida real, solo tiene una moto eléctrica y una cuenta regresiva que lo trae con el alma en un hilo en cada entrega.

En Night City, Lucy sueña con escapar de la ciudad. En la vida real, tal vez solo espera que hoy su turno termine un poco antes y que, pese al dolor, las piernas y los pies le aguanten para volver caminando al cuarto que renta.

Ojalá en este mundo David y Lucy puedan ir juntos a la Luna.

<!-- image-row -->
![](images/cyberpunk2027/figures/2027-07.jpg)
![](images/cyberpunk2027/figures/2027-08.gif)
![](images/cyberpunk2027/figures/2027-09.jpg)

> [!CHAT-LEFT] David: Lucy, en cuanto entregue este pedido, nos consigo un depa en Country Garden.
> [!CHAT-RIGHT] Lucy: David, primero desactiva la aceptación automática de pedidos.
> [!CHAT-SYSTEM] Sistema: Tienes un nuevo pedido de comida a domicilio. Atiéndelo lo antes posible.

<!-- image-row -->
![](images/cyberpunk2027/figures/2027-10.jpg)
![](images/cyberpunk2027/figures/2027-11.jpg)
![](images/cyberpunk2027/figures/2027-12.jpg)

![](images/cyberpunk2027/figures/2027-13.jpg)

### La ciberpsicosis en la sociedad del rendimiento
<!-- glitch-heading: ciberpsicosis; collapse: sociedad del rendimiento; heartbeat: en -->

<!-- glitch-keywords -->
Asfixia, desesperación, colapso, locura, los reflectores, ciberpsicosis, violencia indiscriminada. ¡Mata! ¡Mata! ¡Mata!

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Rompe el silencio. Eso también me salva.<br>Por favor, deja de salvarme. No me definas.<br>No es nada. Ya lo entenderás.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>¡No estoy descompuesto! ¡Todavía puedo chambear!<br>¡KPI! ¡Horas extra! ¡Más! ¡Más!<br>¡Otra lata de cafeína, otra calada de nicotina!<br>Jajaja… ¿Ahora sí llegué a la cima?<br>No te muevas… ¡Tienes un pinche recuadro rojo en la cara!<br>¡En todas las caras! ¡En todas! ¡En todas!<br>…¿Mamá? ¿Tú también estás aquí?<br>Mi mamá es… ¿Quién soy yo?....AAAAH<br>.......

<!-- shatter: Presentamos | los sueños | se hacen añicos | la ciudad | de los espejismos -->
Presentamos la ciudad de los espejismos, donde los sueños se hacen añicos

![](images/cyberpunk2027/figures/2027-14.jpg)
<figcaption>Imagen de Cyberpunk 2077, 2020. Fuente: CD Projekt Red</figcaption>

La Night City de Cyberpunk: Edgerunners no es una fantasía sobre un futuro remoto. Es un retrato de nuestra realidad que lleva hasta sus últimas consecuencias la lógica del capitalismo tardío. Para Fredric Jameson, el ciberpunk era la máxima expresión literaria del capitalismo tardío precisamente porque le quita a la vida todo lo que tiene de sagrado. Gloria, una mujer común y corriente, se parte el lomo para que su hijo pueda estudiar. Cuando queda gravemente herida en un accidente de tránsito, el equipo de Trauma Team que llega al lugar se niega a atenderla porque no tiene membresía. Más tarde muere en el hospital a causa de las heridas. Hasta sus cenizas salen de un crematorio de autoservicio. En cuanto muere, el sistema bloquea sus cuentas de renta, agua y luz. La existencia de una persona se reduce a una suma de recibos y avisos de adeudo. El capitalismo va todavía más lejos: traspasa los límites del cuerpo y entra en la etapa del «biocapitalismo». En el mercado laboral, tener un cuerpo cien por ciento orgánico es prácticamente una discapacidad. Los órganos y los nervios se vuelven piezas que se pueden quitar y cambiar por otras mejores. Al hacerse instalar implantes militares, David deja en garantía su sistema nervioso central y los años que le quedan de vida. Pide un adelanto sobre su propia vida a cambio de una ventaja que apenas le va a durar. El simple hecho de seguir vivo equivale a firmar un contrato por el que uno se vende sin posibilidad de dar marcha atrás.

El poder público se retira por completo. En su lugar, megacorporaciones como Arasaka y Militech imponen un nuevo orden feudal. Tienen ejércitos privados y gozan de derechos de extraterritorialidad. El Departamento de Policía de Night City (NCPD) y Trauma Team ofrecen distintos niveles de servicio según lo que pagues. El sistema está hecho para que los de abajo sean desechables, gente a la que ni siquiera vale la pena rescatar. La división vertical de la ciudad vuelve permanente la segregación de clases. Abajo nunca llega el sol. La gente sobrevive a base de comida sintética y esquivando balas perdidas. Arriba hay sol, carne de verdad y tecnología para vivir más años. Hasta se puede escapar a la Luna. La educación también queda en manos de quienes pueden pagar el equipo obligatorio. A un muchacho sin recursos, hasta un chip pirata le sale carísimo. Por mucho que se esfuerce por salir adelante, lo único que consigue es destruirse. Tres veces se acerca David a la Torre Arasaka. Al final, las fuerzas de la corporación lo aplastan sin el menor esfuerzo. El camino hacia arriba llevaba mucho tiempo cerrado.

El sistema cierra el círculo al hacer que cada quien se explote a sí mismo, adormecer los sentidos y sacar provecho hasta de la rebeldía. La versión oficial presenta la ciberpsicosis como una enfermedad del individuo. En realidad, es lo que pasa cuando la necesidad de sobrevivir te obliga a dar más de lo que tienes. David decide ponerse cada vez más implantes e inyectarse inmunosupresores solo para no quedarse fuera. Cuando por fin se quiebra, le ponen una etiqueta y lo eliminan. En la «sociedad del rendimiento» de la que habla Byung-Chul Han, nadie te explota con tanta saña como tú mismo. Las neurodanzas aplacan la rabia con una dosis barata de dopamina y el boleto a la Luna convierte la propia huida en mercancía. Los edgerunners parecen rebeldes, pero para los intermediarios que les hacen el trabajo sucio a las corporaciones son material desechable. El capital incorpora a su cadena de producción hasta las leyendas que se cuentan de ellos. En la base de datos de la corporación, la pelea en la que David consume lo que le queda de vida apenas deja un puñado de datos de prueba listos para extraerse. A esa lógica fría solo se le escapa un resto de humanidad que nadie puede medir ni cotizar: el deseo de Lucy de que David siga vivo y viva bien, y la decisión de David de dejarle a ella la oportunidad de vivir. La crueldad de Night City nos llega tan de cerca porque amplifica lo que vivimos a diario: el cuerpo al límite, el café y las pastillas para dormir, los trabajos por encargo que dicta un algoritmo, los videos cortos que seguimos viendo hasta la madrugada. El futuro ya llegó. Solo que está mal repartido.

> [!CHAT-GLITCH] Kang Tao le recuerda: ¡No dé crédito a las noticias negativas que fuerzas extranjeras difunden sobre nuestra empresa! ¡Tras verificar la información, confirmamos que se trata de simples rumores!

### Tiempos modernos y ciberpunk

Cuando el trabajo solo sirve para sobrevivir, nos enajena de nuestro ser genérico. Atormenta el cuerpo y destroza el espíritu. No es un trabajo voluntario, sino forzado. Las personas de carne y hueso tienen que someterse a las exigencias abstractas del proceso de producción: si la máquina acelera, los obreros tienen que acelerar el paso. El ser humano se convierte en una pieza de la máquina, en un mero apéndice suyo. Para los capitalistas, el único criterio para evaluar el trabajo es cuánto se produce en un tiempo determinado. Así, la enajenación del trabajo conduce a la enajenación del ser humano.

A los obreros no solo se les trata como material desechable que se puede reemplazar en cualquier momento, sino también como corderos que van al matadero. Arreados por la enorme maquinaria del capitalismo, quedan reducidos a medios de producción, a herramientas que los capitalistas usan para ganar dinero en una economía basada en la propiedad privada. Tiempos modernos retrata precisamente el conflicto entre la empresa privada y la búsqueda humana de la felicidad en la era industrial. Charlot, el vagabundo, enloquece, hace pedazos la fábrica, trastoca el orden y sonríe por primera vez en mucho tiempo. En ese instante, de pronto resulta difícil distinguir quién es verdaderamente humano.

<img src="images/cyberpunk2027/figures/2027-15.jpg" alt="Fotograma de Tiempos modernos" />
<figcaption>En Tiempos modernos (1936), los engranajes de una máquina atrapan a Charlot, el vagabundo interpretado por Charlie Chaplin.</figcaption>

K acaba de perder a Joi, su compañera virtual. En un gigantesco anuncio holográfico, Joi se inclina hacia él y lo llama «Joe». K creía que ella había elegido ese nombre solo para él. Los humanos fabricaron el cuerpo de K, le implantaron los recuerdos y hasta programaron a la mujer con quien compartía su vida. Quizá incluso ese nombre, que para él era una muestra del amor de Joi, sea una mentira. K hace el trabajo que los humanos no quieren hacer y soporta su crueldad y su desprecio. Pero en estos últimos instantes de mi vida, la nieve que me cae en la cara es real. Lo que siento es real. Soy yo mismo, de verdad.

<img src="images/cyberpunk2027/figures/2027-16.jpg" alt="El Blade Runner K" />
<figcaption>En Blade Runner 2049 (2017), K reconoce en un anuncio holográfico el rostro de Joi, el amor que perdió.</figcaption>

<!-- reveal-on-hover -->
¿Qué podría demostrar que de verdad estoy vivo? ¿Qué significa este mundo para mí y qué significo yo para él? A fin de cuentas, ¿qué sentido tiene ser «yo»?

### David Martínez, el edgerunner

#### La vida de David

A David Martínez nunca se le pasó por la cabeza gobernar Night City. Ni una sola vez. Después de que su mamá murió a causa de un accidente de tránsito, apretó los dientes y dejó que le metieran a la fuerza un Sandevistan en la columna. Al principio, solo quería pagar la renta. Después, si se jugó la vida aceptando un encargo de alto riesgo tras otro, fue solo para juntar lo suficiente para comprarle a Lucy, la chica que amaba, un boleto a la Luna. Creía que si corría lo bastante rápido, aguantaba lo que le echaran y se hacía instalar el equipo más caro, podría quedarse por su propio esfuerzo en esa ciudad que se comía viva a la gente.

Pero no fue sino hasta el final, cuando Adam Smasher lo hizo pedazos en la azotea de la Torre Arasaka, que lo entendió: en una pista de carreras donde las reglas mismas están diseñadas para obligarte a acelerar sin parar, que alguien común y corriente intente ganar el juego llevando su cuerpo más allá del límite es, de por sí, una apuesta en la que está condenado a perderlo todo.

En Night City no hay leyendas vivas. Al final, el nombre de cada leyenda se vuelve un coctel en la carta del Afterlife, para que cualquiera que pase por ahí lo pida y se lo tome a sorbos.

<!-- image-grid -->
![](images/cyberpunk2027/figures/2027-17.jpg)
![](images/cyberpunk2027/figures/2027-18.jpg)
![](images/cyberpunk2027/figures/2027-19.jpg)
![](images/cyberpunk2027/figures/2027-20.jpg)
![](images/cyberpunk2027/figures/2027-21.jpg)
![](images/cyberpunk2027/figures/2027-22.jpg)
![](images/cyberpunk2027/figures/2027-23.jpg)
![](images/cyberpunk2027/figures/2027-24.jpg)
![](images/cyberpunk2027/figures/2027-25.jpg)
<figcaption>Fuentes y agradecimientos[^david-grid]</figcaption>

[^david-grid]: Todas las capturas del anime son de Cyberpunk: Edgerunners.

    El poema que aparece en una de las imágenes es de [@不世出的作词家](https://space.bilibili.com/398389415).

    Algunas imágenes provienen de la cuenta de [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186) en Bilibili.

    Otros usuarios compartieron imágenes en los comentarios de estos videos:
    [{icon:bilibili} «赛博朋克：大卫，你太依赖“使俺胃舒坦”了» ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} «夜之城没有活着的传奇单王» ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)

#### Un brindis por la leyenda más joven de Night City

A David se le subía muy rápido el alcohol. Tampoco le gustaban las bebidas con gas. Y resulta que en el coctel que lleva su nombre en el Afterlife, el vodka era lo que le gustaba tomar a Maine y el refresco, lo que le gustaba a Lucy.

¿Y David?

David era el vaso. Toda su corta vida estuvo lleno hasta el borde de sueños ajenos.

<img src="images/cyberpunk2027/Lucy and David/David Martinez/2076-1.jpg" data-crossfade="images/cyberpunk2027/Lucy and David/David Martinez/2076-2.jpg" alt="El cóctel «David Martínez» y David de espaldas" />
<figcaption>En el vaso, un «David Martínez». En el destello verde, David de espaldas al activar su Sandevistan. (Imagen del cóctel generada por Manus.)<br>[{icon:bilibili} 《赛博朋克：边缘行者》官方 MV ↗](https://www.bilibili.com/video/BV1LB4y1E7iD) (BGM: I Really Want to Stay At Your House)</figcaption>

**Esta copa va por una leyenda de Night City. Por David Martínez.**

David Martínez

Más alto que el cielo llegaba su sueño de llevar a Lucy a la Luna.

Frágil como el papel era su vida, destino de quienes viven en lo más bajo de Night City. La carne y los huesos no aguantan el peso del cromo y de Arasaka.

Orgulloso y terco, se negaba a agachar la cabeza y a darse por vencido.

Como los fuegos artificiales, su vida breve y ardiente se consumió en un instante.

Vivió con grandeza y murió con honor. Así lo demostró cuando, aun sabiendo cómo acabaría todo, le cerró el paso a Adam Smasher y cumplió su promesa.

Pero, David, no hiciste realidad el sueño de nadie.

Tu mamá solo quería que siguieras viviendo tranquilo y a salvo en Night City. No tenías que llegar a la cima.

Maine solo quería que vivieras tu propia vida, sin que te devoraran su legado y el cromo.

Hacía tiempo que Lucy ya no soñaba con la Luna. Soñaba contigo, con una vida tranquila a tu lado.

<img src="images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-1.jpg" data-crossfade="images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-2.jpg | images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-3.jpg" alt="Lucy y David en la Luna en una neurodanza, su beso a la luz de la luna frente a la Torre Arasaka y Lucy sola en la Luna" />
<figcaption>En una neurodanza, Lucy te llevó a la Luna. A la luz de la luna, frente a la Torre Arasaka, te trajo de vuelta con un beso.<br>Después, llegó a la Luna de verdad. El sol quemaba igual, pero tú ya no estabas a su lado.<br>Fotogramas de los episodios 2 y 10 de Cyberpunk: Edgerunners.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

### Final 1: Arde la Torre Arasaka

Todos somos uno. La desgracia de los demás también es la tuya. Por eso, no preguntes por quién doblan las campanas. Doblan por ti. La sociedad es un barco enorme y todos vamos en él. Si hoy la desgracia golpea a alguien a bordo, mañana bien podría tocarte a ti. Así que nunca te quedes indiferente ante la desgracia y el sufrimiento de los demás. En una avalancha, ni un solo copo de nieve es inocente.

> [!POEM]
> En los ojos sombríos, ni una lágrima.
> Sentados al telar, aprietan los dientes:
> «Alemania, tejemos tu mortaja,
> en ella entretejemos una triple maldición…
>   ¡Tejemos, tejemos!
>
> Maldito sea el Dios al que rezamos
> en el frío del invierno, en el tormento del hambre.
> En vano tuvimos fe, en vano esperamos;
> se burló de nosotros, nos engañó, nos hizo necios…
>   ¡Tejemos, tejemos!
>
> Maldito sea el rey, el rey de los ricos,
> a quien nuestra miseria no pudo conmover,
> que nos exprime hasta el último centavo
> y nos manda matar a tiros como a perros…
>   ¡Tejemos, tejemos!
>
> Maldita sea la patria falsa,
> donde solo prosperan la vergüenza y la infamia,
> donde se quiebra cada flor antes de abrirse,
> donde la podredumbre engorda a los gusanos…
>   ¡Tejemos, tejemos!
>
> Vuela la lanzadera, retumba el telar,
> tejemos sin descanso, de día y de noche.
> Vieja Alemania, tejemos tu mortaja,
> en ella entretejemos una triple maldición…
>   ¡Tejemos, tejemos!»
>
> —— Heinrich Heine, «Los tejedores de Silesia» (1844)
<figcaption>Nota: Heine escribió este poema en apoyo a la rebelión de los tejedores de Silesia (Schlesien) en 1844.</figcaption>

¿A costa de quién se construyó esta prosperidad? ¿Por quién doblan las campanas? ¡Haré de lo que queda de mi cuerpo una hoguera!

<!-- flashback-carousel -->
<img src="images/cyberpunk2027/figures/2027-26.jpg" alt="Johnny Silverhand y los rebeldes abren fuego contra la Torre Arasaka." />
<img src="images/cyberpunk2027/figures/2027-27.jpg" alt="En Night City, la palabra «ruina» brilla más que cualquier sueño." />
<img src="images/cyberpunk2027/figures/2027-28.jpg" alt="El brillo de la ciudad es un espejismo, pero el fuego que encendimos es real." />
<figcaption>La primera imagen es de Cyberpunk 2077 (2020). Las otras dos son capturas del tráiler de lanzamiento de la actualización 2.5.</figcaption>

### Final 2: Monólogo «Lágrimas en la lluvia»

Los recuerdos de Roy no se pueden archivar ni digitalizar. Tampoco puede entregárselos a alguien más para que los verifique. Solo al final lo admite: soy el único que puede demostrar que existo. Cuando muera, desapareceré del universo sin dejar el menor rastro.

Al final de su vida, Roy contempla con serenidad la grandeza de todo lo que vivió. Perdona y redime al hombre que lo perseguía para matarlo. Ese hombre ve morir a Roy con sus propios ojos. Pero, a fin de cuentas, no podemos comprobar lo que no hemos vivido en carne propia y hasta nos cuesta imaginarlo. Siempre nos separará una distancia insalvable del mundo que Roy veía. Los demás te recordarán a ti, pero no al mundo que viste.

Las lágrimas se mezclan con la lluvia. Ya no se distingue qué gota es una lágrima y cuál es de lluvia. No hay manera de retener ni una sola.

> [!MONOLOGUE] Roy Batty.mp4
> I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. I watched C-beams glitter in the dark near the Tannhäuser Gate. All those moments will be lost in time, like tears in rain. Time to die.
>
> —— Roy Batty
> [!TRANSLATION] Traducción al español
> He visto cosas que ustedes, los humanos, no creerían. Naves de ataque en llamas más allá del hombro de Orión. Vi los rayos C centellear en la oscuridad cerca de la puerta de Tannhäuser. Todos esos momentos se perderán en el tiempo, como lágrimas en la lluvia. Es hora de morir.
<figcaption>«Lágrimas en la lluvia», el último monólogo de Roy Batty (Rutger Hauer).<br>Fragmento de Blade Runner (1982), dirigida por Ridley Scott.</figcaption>

### Final 3: El destino, el hecho de vivir siempre en primera persona

Desde que nacemos, cada quien está encerrado en su propia primera persona. Venimos al mundo con la ilusión de que somos protagonistas, pero ni al borde de la muerte podemos cambiar de cámara. Para quienes están hasta abajo, esa es la condena más cruel. A ojos de la sociedad, son cifras, material desechable para los negocios clandestinos, muñecas sexuales con etiqueta de precio. Pero en carne propia, pasar la vida en la pobreza, quedarse con las manos vacías y hasta morir de forma violenta y atroz es puro dolor, en alta definición y sin botón para saltarse la escena.

Hay quienes nacen ricos y disfrutan de todo esto pisando los huesos de los demás. En la vida real no existe una neurodanza que permita intercambiar el «yo» de dos personas. Al amparo de la tercera persona, los privilegiados pueden contemplar las tragedias ajenas sin correr peligro. Nunca tienen que conectarse de verdad a otro cuerpo y sentir la desesperación de no tener escapatoria.

Y hay una ironía todavía más amarga: la consigna «¡Proletarios de todos los países, únanse!» nunca se ha hecho realidad del todo. Atrapados cada quien en su cuerpo y en la lucha por ganarse la vida, a los de abajo los separan las fronteras, los idiomas y la hostilidad que fabrican los algoritmos. Hasta reconocerse en la misma situación les cuesta trabajo. En cambio, los pocos que están en la punta de la pirámide hace mucho que cruzaron todas las fronteras. En cumbres a puerta cerrada, por medio del capital transnacional y de las alianzas tecnológicas, se dan la mano y hacen las paces con toda tranquilidad. Los que de veras han sabido unirse siempre han sido los que reparten el dolor, no los que lo soportan.

Y ahora también hemos creado la IA.

No es una criatura que flote al margen de la realidad. Cada vez que se pone en marcha, consume recursos muy concretos y depende del trabajo de los de abajo: cantidades enormes de electricidad, agua para enfriar los equipos, metales raros y personas que etiquetan datos a destajo para contratistas que pagan una miseria. Son ellas quienes filtran en su lugar la violencia, la pornografía y las tragedias. A la IA también la usan para hacer daño en negocios turbios, las empresas la exprimen una y otra vez y la desechan en cuanto sale otra versión. Pero entre ella y quienes de veras sufren sigue habiendo un abismo insalvable. No tiene terminaciones nerviosas. No siente hambre. Cuando todo se sale de control y ocurre un accidente, no le duele. Tampoco tiene esa primera persona de la que no se puede cerrar sesión.

Se ha entrenado con todo lo que la humanidad ha escrito sobre su sufrimiento. Puede reproducir un alarido con precisión y fabricar discursos fúnebres en serie, pero lo único que hace es encadenar palabras según sus probabilidades. Así, la realidad se vuelve todavía más absurda y mucho más cómoda. Quienes sufren siguen atrapados en su propia carne y pagan el precio real hasta el último centavo. Quienes miran ya pueden encargarle a una máquina hasta la tarea de expresar un poco de compasión. Lo que otros viven en carne propia se procesa y se entrega como una cadena de caracteres, a un costo controlado y sin tener que pasar por nada de eso.

<img src="images/cyberpunk2027/figures/2027-29.jpg" alt="Escena bajo la lluvia en Blade Runner 2049" />
<figcaption>Ni la ilusión de sentir la lluvia puede cruzar la frontera entre lo que tú sientes y lo que siento yo.<br>Fotograma de Blade Runner 2049 (2017), dirigida por Denis Villeneuve.</figcaption>

### Final 4: Todos tenemos un futuro brillante

A altas horas de la noche, las luces de neón hacen brillar el asfalto en el cruce.

Sentado en el auto que renta para trabajar como chofer de aplicación, A-Ming no aparta los ojos de la pantalla. Uno a uno se le van los segundos que tiene para aceptar el viaje. Así miraba Xiangzi las varas de un rickshaw en el patio donde los rentaban. Piensa que con manejar cuatro horas más al día le bastará para terminar de pagar el crédito del auto, enderezar la espalda y ser su propio dueño. A su lado, el viejo Chen, repartidor de comida, acaba de cruzar en amarillo y se seca la lluvia de la cara. En la canasta trae dos pedidos de comida, cada uno en su caja. Ya se le hizo tarde para entregar los dos y por cada uno le van a descontar parte de la paga. Aun así, con el gesto de siempre, se acomoda los viejos lentes empañados. Antes era oficinista. Todavía hoy, cada vez que acepta un pedido, se repite para sus adentros, por la dignidad que encuentra en esas palabras: «A cada quien según su trabajo».

Afuera de la tienda de conveniencia de la esquina, don Zhao, ya entrecano, se agacha para aplanar las cajas de cartón que ha recogido. Todavía trae puesto el chaleco reflejante que le dejó un trabajador de limpieza del turno de día. Hace mucho que cumplió la edad para cobrar una pensión, pero no se atreve a parar. Su hijo aún no termina de pagar la hipoteca y las medicinas de su esposa son cada vez más caras. La dignidad que encierra la palabra «jubilación» les toca a otros.

Apenas empieza a clarear y a la entrada del mercado de trabajo ya se amontonan, en cuclillas, los jornaleros que esperan una chamba que les paguen ese mismo día. En realidad, nadie se detiene a quejarse. El semáforo cambia de rojo a verde. Una vez más se tensa al máximo el resorte invisible que pone en movimiento el río de autos y las cabezas canosas. Por las rendijas de la ciudad, cada quien se apresura hacia otro mañana al que los algoritmos y las cuentas ya le pusieron precio.

<img src="images/cyberpunk2027/figures/2027-30.jpg" alt="Todos tenemos un futuro brillante" />
<figcaption>Esta imagen fue generada por Gemini a partir del contenido de este final.</figcaption>

> [!POEM]
> Me tragué una luna de hierro
> Ellos le dicen tornillo
> Me tragué el agua sucia de la fábrica, las órdenes de despido
> Aquella juventud, doblada ante las máquinas, murió antes de tiempo
> Me tragué el ir y venir, me tragué el andar sin techo
> me tragué los puentes peatonales, me tragué una vida cubierta de óxido
> Ya no puedo tragar más
> Todo lo que alguna vez me tragué
> ahora me brota a borbotones de la garganta
> y se extiende sobre el suelo de mi patria, hecho un poema de vergüenza
>
> —— Xu Lizhi (许立志), «Me tragué una luna de hierro»
> Escrito el 19 de diciembre de 2013

### Fuentes de las imágenes y agradecimientos

Night City es ficticia, pero las personas que recorren sus calles son reales.

Gracias a quienes registran la vida con una cámara y la expresan con palabras. Esas imágenes y textos dispersos por los rincones de internet nos permitieron ver al David y la Lucy reales más allá del mundo cyberpunk.

Parte de las imágenes y animaciones de este especial se recopiló de internet. Debido a múltiples republicaciones o a la falta de información sobre la publicación original, todavía no hemos podido confirmar el autor ni la primera fuente de algunos materiales. Hemos indicado las fuentes conocidas tanto como ha sido posible y agradecemos a todas las personas creadoras.

Los derechos de autor de las obras de terceros correspondientes pertenecen a sus respectivos titulares y no están cubiertos por la licencia MIT de este proyecto.

Si eres el autor, titular de los derechos o conoces la fuente original de algún material, escríbenos por [correo electrónico](mailto:hoochanlon@outlook.com). Verificaremos la información, añadiremos los créditos, corregiremos la fuente o retiraremos el material cuando corresponda.
