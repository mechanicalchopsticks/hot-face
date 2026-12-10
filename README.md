# HotFace
Gym companion app

Antes de compilar HotFace, [prepara el compilador de perfiles](GymProfiles/README.md) una vez por copia del repositorio.

[Plan de refactorización y continuidad entre sesiones](openspec/refactoring-plan.md) · [Arquitectura y dependencias permitidas](TrainingKit/Architecture.md)

## Almacenamiento durante el desarrollo personal

La nueva versión V1 consolida los esquemas anteriores V1–V5. Para probarla, usa una instalación limpia con datos de prueba. No se garantiza la migración de instalaciones anteriores. Si necesitas conservar datos, guarda una copia con la versión que los creó antes de actualizar. Si el almacén no abre, conserva el original y usa esa versión para recuperarlo. La aplicación no debe borrar ni reemplazar datos al fallar.

Consulta el [inventario de datos de prueba](TrainingKit/Tests/TrainingRepositoryTests/Fixtures/README.md).

## Perfiles de gimnasio

En **Ajustes → Añadir gimnasio**, elige **Gimnasio personalizado** o **Power House Zaragoza**. El primer perfil incluye las estaciones 14, 15 y 16 con cargas de 5 a 130 kg en incrementos de 5 kg. Los inventarios compartidos parten de los valores genéricos y se pueden editar.

Si ya tienes un gimnasio, abre su ficha y pulsa **Vincular con Power House Zaragoza**. Revisa las coincidencias de estación y selecciona qué pesos quieres reemplazar. Puedes cancelar antes de aplicar los cambios. **Desvincular perfil** conserva el equipo local y detiene las actualizaciones. La importación de fotos se implementará por separado.

## Crear la primera rutina con el inventario del gimnasio

Puedes ingresar la rutina directamente en la app, sin preparar ni importar un archivo Markdown.

1. En **Ajustes → Añadir gimnasio**, escribe un nombre y guarda. El primer gimnasio queda activo. Abre su ficha.
2. En **Pesos compartidos** encontrarás tres inventarios iniciales editables: **Tamaños de disco**, **Mancuernas individuales** y **Barras fijas (peso total)**. En **Tamaños de disco → Añadir carga**, agrega un disco de **1,25 lb** y guarda. Conserva los discos iniciales para este ejemplo.
3. En la misma ficha, toca **Añadir equipo**. Crea una **Barra con discos** y una **Máquina de discos**, asigna un nombre a cada una y elige **lb** en ambas. Los dos equipos usan los discos que acabas de editar.
4. En **Rutinas → Añadir rutina**, escribe un nombre. Toca **Añadir día**, nombra el día y usa **Añadir ejercicio** para crear un curl. En **Equipo y carga**, elige la barra. Abre **Carga habitual** y selecciona **6,25 lb** en **Añadido por lado** (un disco de 5 y uno de 1,25 por lado).
5. Vuelve al día y añade un press. Elige la máquina y selecciona **11,25 lb** por lado (10 + 1,25). Vuelve a la rutina y toca **Guardar y activar**.
6. Reabre la rutina desde **Rutinas**. Comprueba que el curl conserva **6,25 lb** por lado y el press **11,25 lb** por lado. Cada ejercicio guarda su propia carga habitual.

## Temporizadores y pantalla bloqueada

Consulta la [guía de permisos, sonidos y capacidades verificadas](HotFace/WorkoutLockScreen.md).

## Exportar el historial

En **Historial → Exportar CSV**, elige dónde guardar los cinco archivos. Consulta la [guía de columnas, unidades y relaciones](HotFace/HistoryCSV.md).

## Pruebas

Desde la raíz del repositorio, ejecuta las pruebas de TrainingKit en macOS y el mismo lint que usa CI.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test --package-path TrainingKit
git ls-files -z -- '*.swift' | xargs -0 xcrun swift-format lint --strict
```

Para ejecutar las pruebas de borrado, abre `HotFace/HotFace.xcodeproj`, selecciona el esquema **HotFaceUITests** y un simulador de iPhone, y ejecuta **Product → Test**. Cada idioma usa un almacén temporal propio para comprobar qué se conserva al cancelar y qué cambia al confirmar.

### Navegación y Dynamic Type

1. Abre `HotFace/HotFace.xcodeproj` en Xcode, selecciona el esquema **HotFace** y elige un simulador de iPhone.
2. Con el tamaño de texto estándar del simulador, selecciona **Spanish** como **App Language** en **Product > Scheme > Edit Scheme > Run > Options**. Ejecuta la app y verifica que abre en **Entrenar**.
3. Toca **Rutinas**, **Historial**, **Ajustes** y vuelve a **Entrenar**. Comprueba que cada pestaña muestra el título correspondiente. En **Ajustes**, comprueba que puedes añadir un gimnasio desde el estado vacío o desde la lista.
4. En Ajustes del simulador, abre **Accesibilidad > Pantalla y tamaño del texto > Texto más grande**, activa los tamaños de accesibilidad y mueve el control al máximo. Repite el recorrido y comprueba que el texto completo se puede leer, desplazándote si hace falta.
5. En Xcode, selecciona **English** y vuelve a ejecutar. Repite el recorrido por **Train**, **Routines**, **History** y **Settings** con el máximo de accesibilidad. Devuelve el texto al tamaño estándar y repite el recorrido.

Para abrir el prototipo de temporizadores, añade `-workout-probe` en **Run > Arguments > Arguments Passed On Launch**. Desactiva ese argumento para volver a probar la navegación.
