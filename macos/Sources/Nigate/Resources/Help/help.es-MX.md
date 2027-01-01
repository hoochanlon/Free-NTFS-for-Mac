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

### Buscar actualizaciones

Puedes comprobar si hay una nueva versión de Nigate de tres formas:

- **Barra de menús:** en la parte superior de la pantalla, selecciona Nigate → Buscar actualizaciones.
- **Acerca de:** haz clic en {sf:info.circle} en la esquina superior derecha de la ventana principal y luego en “Buscar actualizaciones”.
- **Barra de título:** mantén presionado el **ícono de Nigate** en la esquina superior izquierda de la ventana principal durante unos 3.5 segundos. Cuando empiece a cambiar de color, sigue presionando hasta que comience la búsqueda. Presionar el nombre de la app no inicia la búsqueda.

Nigate te avisa si ya tienes la última versión. Si hay una actualización, consulta las notas de la versión en el panel de actualización y sigue estos pasos:

1. Elige GitHub para descargar directamente o GH-Proxy para usar un proxy de terceros y haz clic en “Descargar actualización”. Si cambias de fuente, la descarga vuelve a empezar. Puedes cerrar el panel sin interrumpir la descarga. Haz clic en el indicador de progreso de la barra de título para volver a abrirlo.
2. Nigate verifica el archivo DMG de tu edición y lo guarda en la carpeta Descargas. “Abrir DMG” solo abre la imagen de disco, sin cerrar ni reemplazar Nigate.
3. Espera a que terminen las transferencias de archivos y las operaciones de disco. Presiona `⌘Q` para salir de Nigate, respalda la versión anterior y arrastra la nueva desde la imagen de disco hasta la carpeta Aplicaciones.

Comparar la suma de verificación SHA-256 con la que publica GitHub no basta para confirmar la identidad del editor. Verificar la firma de la versión no equivale a la certificación de Apple. Consulta la [guía de Apple para abrir apps de forma segura](https://support.apple.com/es-mx/102445).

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

### Ojo cibernético

Haz clic en {icon:cyber-eye} **Ojo cibernético** en la barra de herramientas superior para abrir **Configuración del fondo**. Para aplicar este tema, ve a **Fondos incluidos** y selecciona la escena nocturna marcada con un recuadro azul en la imagen de abajo. Si prefieres usar tu propia imagen o video como fondo, haz clic en **Agregar imagen o video**.

![](images/cyber-eye.jpg)
<figcaption>Los fondos incluidos en las primeras versiones se tomaron de un video de [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) y de sus comentarios.</figcaption>

### Guía de íconos

**Navegación**

<!-- icon-grid -->
- {sf:puzzlepiece.extension} Dependencias
- {sf:externaldrive} Dispositivos NTFS
- {sf:questionmark.circle} Ayuda
- {sf:gearshape} Configuración

**Barra de título**

<!-- icon-grid -->
- {sf:cup.and.saucer.fill} Mac sin reposo
- {sf:lock.shield} Protección del estado
- {sf:power} Salir
- {sf:heart.fill} Apoyo
- {icon:cyber-eye} Ojo cibernético
- {sf:info.circle} Acerca de
- {sf:sun.max.fill} Apariencia clara
- {sf:moon.fill} Apariencia oscura

Haz clic en la taza para recorrer los modos que evitan que la Mac entre en reposo. Para activar o desactivar la protección del estado, mantén presionado el escudo o deslízalo.

**Indicador de estado**: el punto pequeño junto al título.

<!-- status-legend -->
- {sf:circle.fill:green} Verde: todos los volúmenes montados en lectura y escritura
- {sf:circle.fill:orange} Naranja: todos los volúmenes montados en solo lectura
- {sf:circle.fill:gray} Gris: nada montado (no se reconoció ningún volumen NTFS o todos están desmontados)
- {sf:circle.fill:red} Rojo: falta una dependencia esencial (solo barra de título; el ícono de la barra de menús no se pone rojo por esto)

Varios estados aparecen en segmentos de igual ancho de izquierda a derecha: verde, naranja y luego gris, sin importar la cantidad de volúmenes. El color del ícono de la barra de menús se describe en la siguiente sección.

**Acciones del dispositivo**

<!-- icon-grid -->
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

- **Avisos en la Dynamic Island**: en la parte superior de la ventana principal verás cuántos elementos se han procesado del total de un lote y un resumen de las tareas simultáneas. Los errores tienen prioridad e indican los nombres de los volúmenes afectados. Los avisos de éxito consecutivos se agrupan.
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

**Vista previa de alertas** (solo en compilaciones de depuración de SwiftPM): ejecuta `swift run nigate --preview-alerts` sin otras opciones para simular los avisos de la ventana principal, la barra de menús y la Dynamic Island.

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
