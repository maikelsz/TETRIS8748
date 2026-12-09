# Tetris 8748

Tetris para un **Intel 8748** de 1 KB de EPROM y 64 B de RAM, con tablero de **10×18 LEDs**, marcador de **2 dígitos hexadecimales** y cuatro botones.

El proyecto incluye el diseño de hardware de bajo consumo, el emulador/ensamblador y el firmware completo del juego. Todo el entorno de desarrollo vive en **un único archivo HTML offline**, sin CDN ni dependencias externas.

![Estado](https://img.shields.io/badge/estado-v1.0%20completada-brightgreen)
![CPU](https://img.shields.io/badge/CPU-Intel%208748-blue)
![EPROM](https://img.shields.io/badge/EPROM-1%20KB-blue)
![RAM](https://img.shields.io/badge/RAM-64%20B-blue)

<p align="center"><img width="1280" src="https://github.com/maikelsz/TETRIS8748/blob/main/TETRIS8748.png" /></p>

## Estado del proyecto

- [x] Diseño de hardware 10×18 con **3 integrados y 0 transistores**.
- [x] Emulador MCS-48/8748 completo: CPU, RAM, puertos, timer e interrupciones.
- [x] Ensamblador de dos pasadas, desensamblador y exportación BIN/Intel HEX/LST/ASM.
- [x] Modelo de placa: 20 slots de barrido, 62,5 Hz, dígitos 7 segmentos y botones.
- [x] Firmware completo del juego: **999 B**, 25 B libres, máximo `0x3FC`, checksum `0x43`.
- [x] Juego verificado: 4 piezas y sus rotaciones, borrado de 1–4 líneas, colisiones, gravedad, fin de juego y reinicio por reset.
- [x] Generador de piezas sin repeticiones consecutivas y **arranque aleatorio**: la SRAM real no parte de cero y el emulador modela esa incertidumbre en cada power-up.
- [x] Marcador hexadecimal de 8 bits con saturación en `FF`.
- [ ] Validación en hardware real.
- [ ] Programador de 8748 seleccionado.
- [ ] Mejoras post-v1 (panel de circuito, caja física y análisis de charlieplexing).

## Métricas del firmware

| Métrica | Valor |
|---|---|
| EPROM usada | **999 B** de 1024 B (25 B libres) |
| Máximo | `0x3FC` |
| Checksum | `0x43` |
| Uso por página | 242 / 249 / 255 / 253 B |
| ISR de barrido | **161 B** (`0x009–0x0A9`) |
| ISR media / máxima | **105,4 / 132 ciclos** |
| Refresco | **62,39 Hz** (20 slots × 0,8 ms) |
| Pila máxima | 4 niveles |
| Ghosting / instrucciones ilegales | 0 / 0 |

El firmware completo está en `full.asm` y es la fuente que carga el emulador por defecto. La **ROM prueba** sigue disponible desde el botón correspondiente para validar el barrido, los dígitos y los botones.

## Hardware objetivo

| Elemento | Especificación |
|---|---|
| CPU | Intel 8748, 6 MHz, 1 KB EPROM, 64 B RAM |
| Matriz | 10 columnas × 18 filas = 180 LEDs |
| Piezas | L, I, + y cuadrado, en cajas de 3×3 |
| Marcador | 2 displays 7 segmentos, hexadecimal `00`–`FF` |
| Controles | Rotar, izquierda, derecha, bajar |
| Reinicio | Pin RESET del 8748 |
| Multiplexado | 18 filas + 2 dígitos = 20 slots × 0,8 ms = **62,5 Hz** |
| Drivers | 74ACT154 + 2×74ACT541 (VIH compatible con los 2,4 V del 8748) |
| Corriente | 1,2 kΩ por columna; ~1,8 mA de pico por LED, ~0,09 mA medio |
| Pines | 24 pines de puerto usados; solo quedan T0, T1 e INT |

El análisis completo, los cálculos de corriente, el mapa de pines y el presupuesto de EPROM están en [REPORTE_TETRIS_8748.md](REPORTE_TETRIS_8748.md).

## Uso del emulador

1. Abre `tetris8748.html` en un navegador moderno. No necesita servidor ni conexión.
O ir a este vínculo: <https://maikelsz.github.io/Tetris8748/Tetris8748.html>

2. Pulsa **Ensamblar** (`Ctrl+Enter`) para cargar el fuente MCS-48 en la EPROM simulada. Al abrir la página se carga el firmware completo y se ejecuta.
3. Usa **Run/Pausa** (`P`) o **Step** (`S`) para controlar la ejecución.
4. Los botones de la placa o el teclado controlan el juego:
   - `←` / `→`: mover.
   - `↑` o `Z`: rotar.
   - `↓`: bajar.
   - `F2`: reset del 8748.
5. Exporta el resultado con **BIN**, **HEX** o **LST**, o guarda el fuente con **Guardar .asm**.
6. Los botones **Juego** y **ROM prueba** permiten cargar el firmware completo o la ROM de validación del hardware.

**Reset y Power cycle no son lo mismo:** **Reset** reinicia el CPU y conserva la RAM, como el pin real; **Power cycle** simula un encendido y llena la RAM con valores aleatorios. Por eso cada power-up (y cada recarga de la página) empieza con una secuencia de piezas distinta. Para pruebas reproducibles, la API permite `__TETRIS8748__.powerCycle(false)`, que deja la RAM a cero.

### Inspector

- **CPU**: registros, flags, timer, puertos, pila e instrucción actual.
- **RAM**: 64 B, tablero 10×18 y superposición de pieza.
- **ROM**: mapa de uso por página y volcado hexadecimal.
- **Disasm**: desensamblado con seguimiento del PC y breakpoints.
- **Log**: eventos del ensamblador y del emulador.

Durante la ejecución, los campos de CPU y RAM quedan congelados por defecto para poder leerlos con comodidad. La sección **ISR / rendimiento** siempre se actualiza. El checkbox **Actualizar CPU y RAM en vivo** vuelve a activar la actualización continua; en pausa y en paso a paso los valores siempre se refrescan.

El **scan strip** (los 20 puntos bajo la matriz) es una ayuda de diagnóstico del multiplexado: muestra el slot que se está refrescando. Solo aparece y se actualiza al ejecutar por debajo de 1×, en pausa o en paso a paso.

## Estructura del repositorio

```
TETRIS8748/
├─ tetris8748.html          Emulador + ensamblador + placa + UI (offline)
├─ full.asm                 Firmware completo (999 B, checksum 0x43)
├─ REPORTE_TETRIS_8748.md   Reporte de viabilidad, hardware y firmware
├─ README.md
└─ docs/
   └─ DESARROLLO.md         Documentación técnica y de trabajo
```

## Documentación

- [Reporte de viabilidad](REPORTE_TETRIS_8748.md): hardware, corriente, pines, RAM, EPROM, firmware final, pruebas, tareas post-v1 y **esquemas estructurales y funcionales tentativos del diseño actual**.
- [Documentación de desarrollo](docs/DESARROLLO.md): mapa de memoria, ISR, convenciones, pruebas y estado del proyecto.

## Requisitos

- Un navegador moderno con JavaScript habilitado.
- Para desarrollar: Node.js (pruebas del núcleo/ensamblador) y, opcionalmente, un navegador basado en Chromium con CDP para pruebas headless.

## Limitaciones conocidas

- La disponibilidad de 74ACT154/74ACT541 en encapsulado DIP está pendiente de confirmar.
- La visibilidad de los LEDs a 1,2 kΩ y el brillo de los displays a ~0,09 mA medio deben validarse en protoboard.
- No se ha seleccionado un programador capaz de grabar el 8748.
- El diseño físico de la caja y la vista interactiva de diagrama dentro del emulador siguen pendientes; los esquemas tentativos del diseño actual ya están documentados en el reporte.

## Tareas post-v1

1. **Panel central conmutable:** poder mostrar el panel de juego o un diagrama tentativo del circuito, sin perder el estado del emulador. Los esquemas tentativos ya están en el reporte; falta la vista dentro del emulador.
2. **Caja física:** definir el montaje con la matriz de LEDs en el frontal, los dos dígitos encima y los cuatro botones debajo; la electrónica va dentro.
3. **Análisis de charlieplexing:** cuantificar el ahorro de componentes frente al multiplexado actual y el coste de código y tiempo de refresco en el 8748.

El detalle de estas tareas está en el reporte y en la documentación de desarrollo.

## Licencia

Licencia pendiente de definir.
