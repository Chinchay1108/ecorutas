# Directrices y Acuerdos de Desarrollo — App Móvil EcoRutas (`ecorutas`)

Este documento registra los acuerdos de diseño, estándares técnicos y reglas de negocio del desarrollo de la aplicación móvil de **EcoRutas** (Flutter).

---

## 1. Identidad Visual y Sistema de Diseño

### 1.1 Paleta de Colores Oficial ("Verde y Ámbar" — `App.tsx` Figma)
Alineada estrictamente con la variante `amber` del código fuente de Figma:
* **Fondo Canvas (`bg`):** `#FAF7EE` (Fondo cálido natural)
* **Superficies / Tarjetas (`surface`):** `#FFFFFF`
* **Verde Principal (`primary`):** `#6B8F47` (Verde oliva institucional para botones y acentos)
* **Verde Oscuro (`primaryDark`):** `#3F5629` (Cabeceras institucionales y botones secundarios)
* **Verde Bosque Muy Oscuro (`primaryDarkest` / `title`):** `#2E3B23` (Títulos y máximo contraste)
* **Acento Ámbar / Mostaza (`accent`):** `#F6D998` (Insignias de turno, camión y detalles de alerta)
* **Texto de Acento (`accentText`):** `#3D2C00` (Texto de alto contraste sobre ámbar)
* **Fondo Secundario Suave (`secondaryLight`):** `#FBEFD2` (Contenedores de iconos y fondo de selector)
* **Borde Secundario Cálido (`secondaryBorder`):** `#F0DFB0` (Bordes de tarjetas e inputs)
* **Subtítulos / Texto Secundario (`subtitle`):** `#7A7A5C`
* **Texto Terciario / Muted (`tertiary`):** `#ADAA92`
* **Error / Destructivo:** `#DC2626`

### 1.2 Tipografía Oficial
* **Familia Tipográfica:** **Poppins** para todos los textos de la interfaz (Títulos, botones, formularios, etiquetas y descripciones).

### 1.3 Componentes Visuales y Clases Maestras de Estilo
* **Clase Maestra Central (`AppStyles` / `AppTheme` / `AppColors` / `AppTypography`):**
  - Centraliza la paleta, temas y tipografías para garantizar consistencia en todo el proyecto.
* **Componentes Reutilizables Compartidos:**
  - `EcoHeaderWave`: Cabecera curva con degradado verde, logo y títulos.
  - `EcoPillSelector`: Selector tipo píldora para alternar vistas.
  - `EcoRoleCard`: Tarjeta de selección de rol ("Ciudadano" / "Trabajador").
  - `EcoButton`: Botón estandarizado con estado de carga.
  - `EcoIncidentDialog`: Diálogo modal de reporte con captura automática de GPS.

---

## 2. Pantallas Completas del Módulo Trabajador

1. **Pantalla Principal (`WorkerShellScreen`):**
   - Cabecera en `AppColors.primaryDark` (`#3F5629`) con logo Ámbar `#F6D998`.
   - Sub-banner de fecha y turno en `AppColors.primaryDarkest` (`#2E3B23`).
   - Barra de navegación superior por 3 píldoras (`Mi Turno` / `Ruta` / `Notas`).
   - Acceso a pantalla completa de **Notificaciones** al tocar la campana.
   - Acceso a pantalla completa de **Perfil y Ajustes** al tocar el avatar.

2. **Mi Turno (`WorkerShiftTab`):**
   - **Tarjeta de Asistencia Dinámica:** Permite marcar Entrada o Salida según el estado de la API, y enlace directo a la pantalla completa de asistencia.
   - **Tarjeta Principal de Turno:** En degradado `#3F5629` a `#6B8F47`, badge en Ámbar `#F6D998`, métricas de 3 columnas (Inicio, Fin, Calles) y botón de iniciar/finalizar turno.
   - **Recursos Asignados:** Camión asignado y compañeros de cuadrilla.
   - **Progreso Semanal:** Barra de avance semanal.
   - **Programación de Turnos:** Lista completa de turnos programados y acceso a *Todas mis Programaciones*.

3. **Control e Historial de Asistencia (`WorkerAttendanceScreen`):**
   - Pantalla completa con reloj digital en vivo, validación de contrato vigente, botón explícito de marcación (Entrada o Salida) y tabla de todas las marcaciones del día y días previos.

4. **Todas mis Programaciones (`WorkerSchedulesScreen`):**
   - Pantalla completa con el listado cronológico de turnos asignados (fecha, horario, zona, calles y estado con check/reloj).

5. **Notificaciones (`WorkerNotificationsScreen`):**
   - Pantalla completa con los avisos del supervisor, recordatorios de turno y estado de reportes.

6. **Perfil y Ajustes (`WorkerProfileScreen`):**
   - Pantalla completa con datos personales, accesos a asistencia y programaciones, cambio de contraseña, selector de idioma, cambio a modo ciudadano y cierre de sesión.

7. **Ruta con Botón Elevado (`WorkerRouteMapTab`):**
   - Mapa con botón flotante *Reportar Novedad en Ruta* elevado dinámicamente (`bottom: padding.bottom + 28`) para evitar solaparse con los 3 botones de navegación del sistema Android.

---

## 3. Reglas de Git y Despliegue
* Solo cambios locales en la rama `dayana`.
* **Prohibido realizar `git push`** sin autorización expresa del usuario.
