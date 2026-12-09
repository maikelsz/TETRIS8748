# Tetris en Intel 8748 con tablero de 10×18

## Reporte de viabilidad, hardware, firmware y emulador web autocontenido

**Versión:** 2.2  
**Fecha:** 2026-12-06  
**Alcance:** primera versión completada. El emulador, el firmware y las pruebas están cerrados; la validación en hardware real queda pendiente.  
**Objetivo:** Intel **8748 exclusivamente** (1 KB EPROM, 64 B RAM). El 8749 queda fuera de alcance.  
**Cambios:** la v1.1 pasó el tablero a **10×20 LEDs**; la v1.2 corrigió el presupuesto de EPROM, ajustó la ISR y fijó el 8748 como único objetivo; la v1.3 añadió el **diseño de bajo consumo y mínimo componente**; la v1.4 redujo el tablero a **10×18** para eliminar el 74ACT138 y quedarse en **3 integrados, 0 transistores**; la v1.5 midió la ROM de prueba; la v2.0 cierra el firmware completo: **4 piezas 3×3, 999 B, checksum `0x43`**, generador `5s+1` sin repeticiones consecutivas, marcador saturado en `FF` y pruebas de juego completo. La I vertical se alinea a la columna izquierda de su caja para alcanzar las columnas 0 y 9. La v2.1 modela la **SRAM aleatoria del power-up** para que la secuencia inicial varíe en cada encendido y añade la prueba de arranque; el firmware sigue en **999 B** y checksum `0x43`. La v2.2 agrega los **esquemas estructurales y funcionales tentativos del diseño actual** en 4.3.1–4.3.2; no cambia el firmware ni el hardware.

---

## 1. Resumen ejecutivo

**Sí, un tablero de 10×18 es posible con un Intel 8748 y un margen ajustado.** La RAM cabe exactamente; el riesgo real sigue estando en la EPROM de 1 KB, que en la estimación realista queda alrededor del 95 % ocupada.

Conclusiones principales:

1. **Tablero 10×18 = 180 bits = 23 bytes.** No hace falta guardar 36 bytes (2 por fila). Se propone un **plano de bits dividido**: 18 bytes para las columnas 0–7 y 5 bytes para las columnas 8–9 de las 18 filas. Total: **23 bytes**, con acceso rápido por fila. Es mucho mejor que un flujo de bits continuo, que obliga a desplazamientos de 16 bits entre bytes.
2. **RAM del 8748:** el mapa final ocupa los 64 bytes exactos:
   - 8 bytes de registros del banco 0 para el estado del juego,
   - 8 bytes de pila (4 niveles),
   - 6 bytes para la superposición de la pieza (`pieceRows[3]`, 2 bytes por fila),
   - 2 bytes `TMP4`/`TMP5`,
   - 8 bytes de registros del banco 1 para la ISR,
   - 23 bytes de tablero,
   - 9 bytes de variables.

   La clave es usar el **área de pila libre** (`0x10–0x17`) para la superposición y los temporales, limitando la profundidad de pila a 4 niveles. Es agresivo, pero es una técnica clásica del MCS-48 y permite que el 10×18 quepa en 64 bytes.
3. **EPROM del 8748:** el firmware completo ocupa **999 B de 1024 B**, con **25 B libres**, máximo `0x3FC` y checksum `0x43`. Las tablas de la página 3 suman **58 B** (32 B de piezas, 16 B de fuente, 2 B de `ROWP2`, 4 B de máscaras y 4 B de posiciones iniciales); el resto es código. El uso por página es **242 / 249 / 255 / 253 B**: la página 2 solo deja 1 B y la página 3 solo 3 B, así que el margen real está fragmentado. La ROM de prueba (barrido, tablero y botones, sin lógica de juego) sigue disponible y ocupa **445 B**, máximo `0x358`, checksum `0x12`.
4. **Objetivo fijado: 8748 exclusivamente.** No se diseña una variante para 8749 ni se usa como referencia de diseño. Esto obliga a respetar el mapa exacto de 64 B y el presupuesto de 1 KB.
5. **Display:** se usan los **24 pines de puerto**: `P1` (8), `BUS` (8) y `P2` (8). No queda ningún pin de propósito general libre; solo quedan `T0`, `T1` e `INT`. La versión recomendada usa **un 74ACT154 + dos 74ACT541** para las 18 filas, las columnas y los dígitos: **3 integrados, 0 transistores**, ~1,8 mA por LED y ~0,09 mA promedio (sección 4.5).
6. **Refresco:** 18 filas + 2 dígitos = **20 slots**. Con 0,8 ms por slot se obtiene **16,0 ms → 62,5 Hz** nominales; medido **62,39 Hz**. La ISR final ocupa **161 B** y cuesta **105,4 ciclos de media y 132 en el peor caso** (263–330 µs), es decir, **32,9–41,3 % del CPU**. El resto queda para la lógica del juego.
7. **Piezas:** cuatro tipos en una caja de **3×3** (L, I, + y cuadrado). Cada rotación se guarda como una máscara de 9 bits en **2 bytes**; 4 tipos × 4 rotaciones = **32 B** de tabla. En RAM no se guarda la pieza completa: se calcula una **superposición de 3 filas × 2 bytes = 6 bytes** al mover o rotar, y la ISR la OR con el tablero. La I vertical usa la columna izquierda de la caja para poder alcanzar las columnas 0 y 9.
8. **Reset como reinicio y arranque aleatorio:** el reset no borra la RAM; el firmware limpia tablero, superposición, variables y registros, pero conserva la semilla anterior y calcula `SEED = T XOR semilla_anterior` para que cada partida tenga una secuencia distinta. En un 8748 real la SRAM tampoco arranca a cero: al encender su contenido es impredecible, así que la primera partida ya varía. El emulador modela esa SRAM aleatoria en `powerCycle()` y ofrece `powerCycle(false)` para las pruebas reproducibles. El botón de reset no gasta GPIO.
9. **Emulador:** un único HTML autocontenido, offline, con núcleo MCS-48, ensamblador, matriz 10×18, displays, botones, visor del plano de bits, analizador lógico del barrido, estado del CPU, RAM/EPROM, desensamblador y exportación a BIN/Intel HEX. Carga el firmware completo por defecto y permite cambiar a la ROM de prueba.

**Recomendación:** construir el emulador para **8748 + 10×18**, desarrollar el firmware directamente contra el mapa de 64 B y el límite de 1 KB, y medir el binario en el emulador antes de montar el hardware. El 8749 no es objetivo. Si el binario no entra, se optimiza o se recortan features; la EPROM externa + 8243 es el último recurso.

---

## 2. Supuestos de diseño

- Microcontrolador: Intel **8748 exclusivamente**, 5 V, cristal de 6 MHz.
- Reloj de máquina: 15 ciclos de oscilador por ciclo de máquina; a 6 MHz, **2,5 µs por ciclo** y unas **400.000 ciclos/s**.
- Pantalla de juego: matriz de **10 columnas × 18 filas = 180 LEDs**.
- Puntuación: **2 displays 7 segmentos en hexadecimal** (`00`–`FF`).
- Controles: 4 botones de juego:
  - rotar,
  - mover a la izquierda,
  - mover a la derecha,
  - bajar.
- Quinto botón: **RESET** del CPU, usado como reinicio duro del juego.
- Sin sonido, sin pausa, sin vista previa de la siguiente pieza y sin marcador alto en la versión inicial.
- El entorno de desarrollo será **un solo archivo HTML**, offline, con todo el CSS y JavaScript embebido.
- El resultado del ensamblado será un binario de **1 KB** y un archivo Intel HEX, listos para el programador de EPROM del 8748.
- El tablero y las piezas se representan empaquetados en bits; no se guarda una matriz de bytes por celda.

---

## 3. El Intel 8748 en números

### 3.1 Recursos del chip

| Recurso | 8748 | Implicación para Tetris 10×18 |
|---|---:|---|
| EPROM interna | 1 KB × 8 | Es el límite real del proyecto. |
| Espacio de programa | 4 KB, con banco de 2 KB seleccionable | La EPROM interna es solo 1 KB. |
| RAM interna | 64 B | Exige el mapa exacto de la sección 5.3. |
| Registros | 2 bancos de 8 | 16 B de la RAM; el banco 0 para el juego y el 1 para la ISR. |
| Pila | 8 niveles, 2 B por nivel, en RAM `0x08`–`0x17` | Se usan solo 4 niveles (`0x08–0x0F`); `0x10–0x15` son `pieceRows` y `0x16–0x17` son `TMP4`/`TMP5`. |
| RAM general | `0x20`–`0x3F` = **32 B** | 23 B de tablero + 9 B de variables; la superposición de 6 B va en el área de pila libre. |
| E/S | 27 líneas: P1 (8), P2 (8), BUS (8), T0/T1/INT (3) | 24 pines de puerto usados; 0 libres. Solo quedan T0/T1/INT. |
| Timer/contador | 8 bits con preescalador /32 | Tick cada 80 µs a 6 MHz; base del barrido. |
| Interrupciones | Externa en `0x003`, timer en `0x007` | La ISR del timer hace el display. |
| Reloj | 6 MHz típico; versiones de 8 MHz | 2,5 µs/ciclo a 6 MHz. |
| Reset | Activo bajo, pin 4, pull-up interno ~200 kΩ | Sirve como reinicio del juego. |
| EA | Pin 7; a GND para EPROM interna | Aislar durante la programación. |

### 3.2 Mapa de RAM del 8748

```text
0x00 - 0x07   R0..R7 banco 0
0x08 - 0x0F   pila usada: 4 niveles x 2 bytes
0x10 - 0x15   pieceRows: 3 filas x 2 bytes
0x16 - 0x17   TMP4 / TMP5
0x18 - 0x1F   R0..R7 banco 1
0x20 - 0x3F   RAM general: 32 bytes
```

El 8748 tiene 64 B, pero **solo 32 B son RAM general**. La sección 5.3 demuestra que los 10×18 caben usando registros y parte del área de pila. No hay margen para un mapa alternativo: o se usa exactamente este, o no cabe.

### 3.3 Mapa de EPROM y restricciones de salto

```text
0x000   reset
0x003   interrupción externa (no usada)
0x007   interrupción del timer: JMP TICK
0x009   ISR de display y resto de página 0
0x100   página 1 (código)
0x200   página 2 (código)
0x300   tablas: piezas, fuente 7 segmentos, ROWP2, máscaras, spawn
```

Restricciones importantes:

- Los saltos condicionales (`JZ`, `JNZ`, `JC`, `JNC`, `JB0..JB7`, `JTF`, etc.) solo pueden ir **dentro de la misma página de 256 bytes**. El ensamblador debe avisar si se cruza una página.
- `JMP` y `CALL` directos alcanzan **2 KB**; con 1 KB no hay problema, pero el código debe organizarse por páginas.
- `MOVP A,@A` lee dentro de la página actual de 256 bytes.
- `MOVP3 A,@A` lee siempre la página 3 (`0x300`–`0x3FF`), ideal para tablas globales.
- La pila está en RAM: cada `CALL` o interrupción consume 2 bytes. El hardware permite 8 niveles, pero este diseño usa solo 4 (`0x08–0x0F`) para liberar `0x10–0x15` como `pieceRows` y `0x16–0x17` como temporales. Si se supera el cuarto nivel, se corrompe la superposición de la pieza; el emulador lo detecta.
- La EPROM de 1 KB incluye **código y tablas**. Las tablas finales ocupan 58 B y dejan 941 B para código; el firmware real usa 999 B en total.

### 3.4 Reset: qué hace y qué no hace

Según el comportamiento documentado del MCS-48:

- PC = `0x000`.
- Interrupciones deshabilitadas.
- Timer/contador detenido.
- Puertos P1 y P2 en alto (modo entrada), BUS en alto.
- `PSW`: se conservan `CY` y `AC`; se limpian `F0`, `BS` y el puntero de pila.
- `F1` y `DBF` se limpian.
- **La RAM no se borra.**

Por eso, al usar `RESET` como reinicio del juego, el firmware debe hacer explícitamente:

1. Inicializar el puntero de pila (el reset ya lo deja en 0).
2. Limpiar el tablero, la superposición y todas las variables.
3. Inicializar los puertos y el timer.
4. Arrancar el juego.

El reset también apaga todos los LEDs de forma natural: P1 y BUS quedan en alto, las filas y los dígitos quedan deshabilitados. Es un reinicio limpio y barato.

---

## 4. Arquitectura de hardware

### 4.1 Tamaño del tablero y representación

| Opción | Bytes de tablero | Acceso por fila | 8748 (64 B) |
|---|---:|---|---|
| 18 filas × 2 bytes (36 B) | 36 | Directo, 2 bytes | No cabe con pieza y estado |
| Flujo continuo de 180 bits (23 B) | 23 | Ventana de 16 bits entre 3 bytes | Ajustado; más código |
| **Plano de bits dividido (23 B)** | **23** | **Byte bajo directo + 2 bits altos** | **Ajustado pero viable; elegido** |
| RLE / Huffman | <23 | Variable | No compensa código/CPU |

La opción de 36 B es la más simple y rápida, pero en el 8748 no deja sitio para la pieza, el estado y los temporales. La opción de 23 B en flujo continuo es compacta, pero cada fila cruza bytes y obliga a desplazamientos de 16 bits. La mejor relación compresión/rendimiento es el **plano de bits dividido**:

```text
rowLo[18]  = 18 bytes: bits 0..7 de cada fila (columnas 0..7)
rowHi[5]   =  5 bytes: bits 8..9 de cada fila, 4 filas por byte
Total      = 23 bytes
```

Distribución de `rowHi`:

```text
rowHi[0]: bits 0-1 = fila 0, bits 2-3 = fila 1, bits 4-5 = fila 2, bits 6-7 = fila 3
rowHi[1]: filas 4..7
rowHi[2]: filas 8..11
rowHi[3]: filas 12..15
rowHi[4]: filas 16..17 en los bits 0..3; los bits 4..7 quedan a 0
```

Para leer la fila `r`:

```text
lo = rowLo[r]
hi = (rowHi[r >> 2] >> ((r & 3) * 2)) & 3
patron10 = lo | (hi << 8)
```

Ventajas:

- La columna 0–7 se lee en un solo acceso; no hay que desplazar el tablero entero.
- Las columnas 8–9 solo requieren un desplazamiento de 0, 2, 4 o 6 bits sobre un byte.
- Al barrer las filas en orden, se puede mantener un byte `rowHi` rotando 2 bits por fila y cargar el siguiente cada 4 filas; la ISR evita desplazamientos variables.
- Borrar una línea es desplazar 18 bytes y 5 bytes (2 bits por fila), no 36 bytes.
- Para probar o fijar una celda:
  - si `x < 8`: `rowLo[y] & (1 << x)`;
  - si `x >= 8`: `rowHi[y >> 2] & (1 << (((y & 3) * 2) + (x - 8)))`.

**Compresión adicional:** no vale la pena. El tablero ya son 23 B; un RLE o Huffman añadiría decodificación, casos especiales y CPU, justo lo que el usuario pidió evitar. La compresión útil es la representación por bits y la pieza por celdas, no una compresión entrópica.

### 4.2 Mapa de pines para 10×18

Se usan P1, BUS y P2 completos. No hace falta el expansor 8243. Los números de pin son los del DIP-40 del 8748.

| Pin(es) | Puerto | Función | Notas |
|---|---|---|---|
| 27–34 | `P1.0`–`P1.7` | Columnas 0–7 y segmentos a–g/dp | Salida alta = columna encendida, a través del 74ACT541 #1. Para 7 seg, el mismo buffer hunde el cátodo. |
| 12–15 | `BUS.0`–`BUS.3` | Dirección de fila 0–15 | Entra a `A,B,C,D` del 74ACT154. |
| 16 | `BUS.4` | Habilitación del 74ACT154 | 0 = filas 0–15; 1 = filas 16–17 (154 deshabilitado). |
| 17 | `BUS.5` | Columna 8 | Entra al 74ACT541 #2, IN0. |
| 18 | `BUS.6` | Columna 9 | Entra al 74ACT541 #2, IN1. |
| 19 | `BUS.7` | `/ROW_EN` | Alto = todas las filas apagadas; bajo = 154 habilitado. |
| 21 | `P2.0` | Ánodo del dígito 0 | Activo alto a través del 74ACT541 #2, OUT2. |
| 22 | `P2.1` | Ánodo del dígito 1 | Activo alto a través del 74ACT541 #2, OUT3. |
| 23 | `P2.2` | Botón izquierda | Entrada con pull-up externo de 10 kΩ a +5 V; botón a GND. |
| 24 | `P2.3` | Botón derecha | Igual. |
| 35 | `P2.4` | Botón rotar | Igual. |
| 36 | `P2.5` | Botón bajar | Igual. |
| 37 | `P2.6` | Fila 16 | A través del 74ACT541 #2, OUT4; 0 = fila 16 activa. |
| 38 | `P2.7` | Fila 17 | A través del 74ACT541 #2, OUT5; 0 = fila 17 activa. |
| 4 | `RESET` | Botón de reset / reinicio | Activo bajo; red RC y botón; aislar para programar. |
| 7 | `EA` | Selección de EPROM interna/externa | **A GND para ejecutar desde EPROM interna**; aislar para programar. |
| 2–3 | `XTAL1`/`XTAL2` | Cristal de 6 MHz | 2 condensadores de 22 pF; prever programación externa. |
| 1, 39, 6 | `T0`, `T1`, `INT` | Libres | No se usan en la versión inicial. |

Con este mapa se usan **8 + 8 + 8 = 24 pines de puerto**; no queda ningún pin de propósito general libre. Solo quedan `T0`, `T1` e `INT`. No hay expansor.

Notas de pines:

- `P2.0–P2.3` son los pines 21–24 y `P2.4–P2.7` los pines 35–38; el puerto se programa como un byte, pero el encapsulado está partido.
- `P2.0–P2.3` también son A8–A11 durante un fetch externo. Como `EA` está a GND y se ejecuta desde la EPROM interna, quedan libres como E/S.
- `P2.4–P2.7` son el bus del 8243. Como no se usa el 8243, quedan libres como E/S directa.
- `BUS` es un puerto verdaderamente bidireccional; se usa como salida estática para filas y columnas. No se usa memoria externa.
- `BUS.4` no es una línea de dirección más: es el enable del 154. Las filas 16 y 17 se seleccionan con `P2.6/P2.7` a través del 541 #2, y el 154 queda deshabilitado porque `BUS.4=1`.

### 4.3 Esquema conceptual del display

```text
                         +5 V
                          |
                    +-----+-----+
                    |           |
              [10k] |           | [10k] x4 pull-ups de botones
                    |           |
 RESET (pin 4) -----+--[100Ω]---+-- botón RESET -- GND
                    |
                  [100nF]
                    |
                   GND

 8748
  P1.0..P1.7  ---> 74ACT541 #1 IN0..IN7
                  74ACT541 #1 OUT0..OUT7 ---> R 1,2k ---> columnas 0..7
                                                          y cátodos a..g,dp

  BUS.0..BUS.3 ---> 74ACT154 A,B,C,D
  BUS.4        ---> 74ACT154 E1 (activo bajo)
  BUS.7        ---> 74ACT154 E2 (activo bajo) = /ROW_EN
  74ACT154 Y0..Y15 ---> filas 0..15 (activas bajas)

  BUS.5,BUS.6 ---> 74ACT541 #2 IN0,IN1
  541 #2 OUT0,OUT1 ---> R 1,2k ---> columnas 8,9
  P2.0,P2.1   ---> 541 #2 IN2,IN3 ---> OUT2,OUT3 ---> ánodos dígitos 0,1
  P2.6,P2.7   ---> 541 #2 IN4,IN5 ---> OUT4,OUT5 ---> filas 16,17 (activas bajas)
  541 #2 IN6,IN7 = GND; OE de ambos 541 = GND

  P2.2..P2.5 <--- botones a GND, pull-ups 10k a +5 V
  XTAL1/XTAL2 ---> cristal 6 MHz + 2x22 pF
```

#### 4.3.1 Diagrama estructural tentativo del diseño actual

Este diagrama muestra los bloques y las conexiones del diseño de **3 ICs y 0 transistores**. Es tentativo: sirve para revisar la topología, no sustituye el esquema eléctrico final ni el PCB.

```text
                         +5 V
                          |
        +-----------------+------------------+
        |                 |                  |
   [10k pull-ups]    [8748 Vcc]        [100 nF x3]
        |                 |             (desacoplo)
        |                 |
+-------+---------+       |
| Intel 8748      |       |
| 6 MHz           |       |
| P1  BUS  P2     |       |
+--+----+----+----+       |
   |    |    |            |
   |    |    +--> P2.2..P2.5 --> botones a GND
   |    |    +--> P2.0/P2.1 --> [541 #2 IN2/3] --> OUT2/3 --> ánodos dígitos 0/1
   |    |    +--> P2.6/P2.7 --> [541 #2 IN4/5] --> OUT4/5 --> filas 16/17
   |    |
   |    +--> BUS.0..3 --> [74ACT154 A..D] --> Y0..Y15 --> filas 0..15
   |         BUS.4 --> E1
   |         BUS.7 --> E2
   |         BUS.5/6 --> [541 #2 IN0/1] --> OUT0/1 --> R 1.2k --> columnas 8/9
   |
   +--> P1.0..P1.7 --> [541 #1 IN0..7] --> OUT0..7 --> R 1.2k --> columnas 0..7
                                                                  \--> cátodos segmentos
```

Bloques del diseño actual:

| Bloque | Entradas | Salidas | Función |
|---|---|---|---|
| 8748 | Cristal, reset, botones | `P1`, `BUS`, `P2` | Genera el barrido y la lógica del juego. |
| 74ACT154 | `BUS.0–3`, `BUS.4`, `BUS.7` | `Y0–Y15` | Decodifica y hunde una fila de 0–15. |
| 74ACT541 #1 | `P1.0–7` | Columnas 0–7 y segmentos | Fuentea columnas; hunde segmentos. |
| 74ACT541 #2 | `BUS.5–6`, `P2.0–1`, `P2.6–7` | Columnas 8–9, dígitos 0–1, filas 16–17 | Completa columnas, dígitos y las dos filas extra. |
| Matriz 10×18 | Columnas y filas | 180 LEDs | Ánodos por columna, cátodos por fila. |
| Displays 7 seg | Segmentos y ánodos comunes | 2 dígitos hexadecimales | Reutilizan las resistencias de columna. |

Circuito de soporte mínimo del 8748 (tentativo):

```text
+5 V --- 10 kΩ ---+--- RESET (pin 4)
                   |
                 [100 nF]
                   |
                  GND

RESET (pin 4) --- 100 Ω --- botón --- GND

XTAL1 (pin 2) --- cristal 6 MHz --- XTAL2 (pin 3)
      |                                  |
    22 pF                              22 pF
      |                                  |
     GND                                GND

EA (pin 7) --- GND (EPROM interna)
Vcc --- +5 V; GND --- GND; 100 nF entre Vcc y GND
```

Para programar, prever un header o jumpers que aíslen `RESET`, `EA`, `XTAL`,
`BUS` y `P2` de los 74ACT. Los pulsos de programación de ~18 V destruyen las
entradas CMOS.

#### 4.3.2 Esquema funcional tentativo de una celda y de un dígito

La matriz y los displays comparten los nodos de columna. En cada slot solo se activa uno de los dos caminos, así que no hay corriente por la rama inactiva.

```text
(a) Celda de matriz, fila r (0..15), columna c (0..7)

541 #1 OUTc (1) --- R 1.2k ---+--- ánodo LED(c,r) --- cátodo --- 74ACT154 Yr (0)
   ~4.6 V                     |                                ~0.4 V
                              |
                              +--- cátodo del segmento c (display)


(b) Display de 7 segmentos, dígito 0/1

541 #2 OUT2/3 (1) --- ánodo común --- LED segmento --- R 1.2k --- 541 #1 OUTc (0)
   ~4.6 V                                                        ~0.4 V

El mismo nodo de columna c se reutiliza para el cátodo del segmento.
La resistencia R 1.2k es la misma en (a) y en (b); por eso el diseño usa
10 resistencias de columna y ninguna resistencia de segmento.
En (a) el 541 #1 fuentea la columna; en (b) el 541 #1 hunde el segmento.
```

Filas 16 y 17, que no pasan por el 154:

```text
541 #2 OUT4/5 (0) --- fila 16/17 (cátodo) --- LEDs de la fila --- R 1.2k --- columnas
```

Secuencia funcional del barrido:

```text
Slot:    0     1     2    ...   17    18    19
        fila  fila  fila  ...  fila   d0    d1
        |<----------- 20 slots x 0.8 ms = 16 ms ----------->|
                              62.5 Hz

Blanking entre slots:  BUS=80H  ->  P2=0FCH  ->  P1=00H
```

Los esquemas anteriores son **tentativos y de topología**. No sustituyen el esquema eléctrico completo: faltan valores finales, numeración de pines, desacoplo detallado, red de reset, cristal, header de programación y conector de alimentación.

Detalles del display:

- **Matriz:** ánodos por columna, cátodos por fila. El 74ACT541 #1 fuente las columnas 0–7 a través de 1,2 kΩ; el 74ACT154 hunde la fila activa. Las columnas 8–9 salen de los dos primeros canales del 541 #2. Se enciende una fila por vez.
- **Filas 0–15:** un solo **74ACT154**. Tiene 4 entradas de dirección y 2 enables activos bajos. `BUS.0–BUS.3` van a `A–D`; `BUS.4` va a `E1` y `BUS.7` a `E2`. Para las filas 0–15, `BUS.4=0` y `BUS.7=0`, así que el 154 está habilitado. La salida seleccionada va a ~0,4 V y hunde hasta 18 mA.
- **Filas 16–17:** no hay un segundo decoder. Los canales **OUT4 y OUT5 del 541 #2** hunden esas dos filas. Sus entradas son `P2.6` y `P2.7`; como el buffer no invierte, `P2.6=0` enciende la fila 16 y `P2.7=0` la 17. Para esas filas se pone `BUS.4=1`, que deshabilita el 154, y `BUS.0–BUS.3` pueden quedar en el valor de fila sin conflicto.
- **Columnas 0–7:** el **74ACT541 #1** es no inversor. `P1.0–P1.7` a 1 pone la salida a ~4,6 V y enciende la columna a través de la resistencia. Cada salida maneja como máximo 1,8 mA de un LED, muy por debajo de sus 24 mA.
- **Columnas 8–9:** los canales OUT0/OUT1 del **541 #2**, desde `BUS.5/BUS.6`, con sus resistencias de 1,2 kΩ.
- **Resistencias de columna:** **una por columna, 1,2 kΩ**. Con 5 V, LED de 2 V, VOH del 541 ≈ 4,6 V y VOL del 154 ≈ 0,4 V: `(4,6 − 2,0 − 0,4) / 1,2 kΩ ≈ 1,8 mA` de pico. A 1/20 de duty, el promedio es ~0,09 mA por LED.
- **7 segmentos:** displays de **ánodo común**. Los ánodos de los dígitos 0 y 1 se alimentan desde OUT2/OUT3 del 541 #2 (`P2.0/P2.1` a 1). Los cátodos de los segmentos a–g/dp se conectan a las columnas 0–7 **después** de las resistencias de 1,2 kΩ. Así se reutilizan las 10 resistencias de columna y no hacen falta 8 resistencias de segmento: es la opción de mínimo componente.
- **Polaridad de segmentos:** como el cátodo cuelga de la salida del 541 #1, el segmento se enciende cuando `P1` está a **0** y el ánodo del dígito está a 1. La fuente 7 segmentos se guarda activa alta y el firmware la **complementa** antes de `OUTL P1`.
- **Blanking:** primero apagar filas y dígitos (`BUS=80H`, `P2=0FCH`), después `P1=00H`. En ese orden no circula corriente aunque los cátodos de segmento queden bajos. Al reset, `P1=FFH`, `BUS=FFH` y `P2=FFH`: los ánodos están altos, pero los segmentos también, así que el display queda apagado; el firmware debe poner `P2=0FCH` al inicializar.
- **Botones:** P2 es cuasi-bidireccional; se escribe `1` en los pines usados como entrada. Añadir pull-ups externos de 10 kΩ. Leer P2 y enmascarar los bits 0–1 (dígitos) y 6–7 (filas 16–17); los botones son los bits 2–5.
- **Reset:** el pin 4 tiene pull-up interno de ~200 kΩ; añadir 10 kΩ a +5 V, 100 nF a GND y el botón a GND a través de 100 Ω. Esto da un reset de encendido de aproximadamente 1 ms y un reset manual limpio.
- **Desacoplo:** un condensador de 100 nF por integrado, lo más cerca posible de Vcc/GND. No se cuenta en el BOM pero es obligatorio.
- **Programación:** `RESET`, `EA`, `XTAL1`, `BUS` y `P2` se usan para grabar/verificar la EPROM. Las entradas de los 74ACT están conectadas a `BUS` y `P2`; los pulsos de ~18 V las destruirían. Programar el 8748 **fuera de la placa** o con jumpers que desconecten los 74ACT, el cristal y la red de reset.

### 4.4 Barrido, timer y corriente

- Timer de 8 bits con preescalador /32: a 6 MHz incrementa cada `32 × 2,5 µs = 80 µs`.
- Para un slot de 0,8 ms: `10 ticks × 80 µs = 800 µs`; recargar el timer con `256 − 10 = 246` (`0xF6`).
- 20 slots × 0,8 ms = **16,0 ms por frame → 62,5 Hz**. Es un refresco cómodo para una matriz de 18 filas.
- Si se prefiere menos carga de CPU, usar 12 ticks (0,96 ms) y recargar con 244: 20 × 0,96 = 19,2 ms → **52,1 Hz**. Se puede subir a 8 MHz para mejorar ambos.
- ISR estimada: **80–120 ciclos de máquina** (200–300 µs) por slot, es decir, **25–37 % del CPU** a 0,8 ms. El resto queda para la lógica del juego.
- La recarga del timer debe hacerse **al principio** de la ISR, no al final. Si se recarga al final, el periodo real del slot es `0,8 ms + duración de la ISR`, el refresco baja y la estimación de carga de CPU deja de ser válida.
- Corriente: solo hay una fila activa a la vez. Con 10 LEDs × 1,8 mA, la fila ve **18 mA de pico**, dentro de los 24 mA del 74ACT154 y del 541 #2. El promedio de los 180 LEDs con todos encendidos es ~16 mA. Una fuente de 5 V/300 mA sobra; 500 mA da margen.
- Los dígitos 7 segmentos tienen un duty de 1/20 cada uno; con 1,8 mA de pico por segmento, un dígito con los 7 segmentos encendidos promedia ~0,63 mA. Usar displays de alta eficiencia; si el brillo no alcanza, ver la nota de 4.5.1.
- **Ghosting:** primero `BUS=80H` (filas 0–15 off), después `P2=0FCH` (dígitos y filas 16–17 off), después `P1=00H` (columnas/segmentos off). Los 74ACT conmutan en nanosegundos; el límite es el software, no el driver.

### 4.5 Diseño de bajo consumo y mínimo componente

El diseño de 4.3–4.4 es la base recomendada. Esta sección justifica por qué se puede bajar a ~1,8 mA por LED, eliminar drivers discretos y usar solo 3 integrados, en lugar de la alternativa con 74HC154/ULN2803 y 18 transistores de fila. **El resultado es el diseño recomendado para el prototipo.**

#### 4.5.1 Corriente por LED y visibilidad

Con 5 V, un LED de 2 V de caída y una salida 74ACT (VOL ≈ 0,4 V, VOH ≈ 4,6 V), la corriente de pico es aproximadamente `(4,6 − 2,0 − 0,4) / R`. La matriz tiene 20 slots (18 filas + 2 dígitos), así que cada LED está encendido 1/20 del tiempo:

| Resistencia de columna | I pico por LED | I promedio por LED | I pico de fila (10 LEDs) | I promedio de 180 LEDs | Comentario |
|---:|---:|---:|---:|---:|---|
| 2,2 kΩ | ~1,0 mA | ~0,050 mA | ~10 mA | ~9 mA |LEDs de altísima eficiencia; luz tenue |
| 1,5 kΩ | ~1,5 mA | ~0,075 mA | ~15 mA | ~13,5 mA |Interior con poca luz |
| **1,2 kΩ** | **~1,8 mA** | **~0,090 mA** | **~18 mA** | **~16,2 mA** | **Recomendado: buen compromiso** |
| 1,0 kΩ | ~2,2 mA | ~0,110 mA | ~22 mA | ~19,8 mA | Límite práctico del 74ACT154/541 (24 mA) |
| 680 Ω | ~3,2 mA | ~0,160 mA | ~32 mA | ~28,8 mA | Excede el 74ACT; requiere driver de fila más fuerte |

Notas:

- La corriente real depende de la caída del LED (rojo ~1,8 V, verde ~2,1 V, azul/blanco ~3 V). Medir con el LED elegido.
- A 1/20 de duty, el promedio es ~1/20 del pico. No hace falta 20–30 mA de pico para tener 1 mA promedio; con 1,2 kΩ se obtienen ~0,09 mA promedio.
- La visibilidad no depende solo del promedio: un LED de alta eficiencia (≥100 mcd a 2 mA) se ve bien en interiores con poca luz a 0,09 mA. En luz diurna puede necesitar 1,0 kΩ o LEDs de mayor brillo.
- Los dígitos 7 segmentos tienen 1/20 de duty cada uno (un slot por dígito). A 1,2 kΩ, cada segmento promedia ~0,09 mA y un dígito con 7 segmentos ~0,63 mA; es aceptable con displays de alta eficiencia, pero es el punto más justo del diseño. Si se ve tenue, se puede dedicar 2 slots a cada dígito (22 slots, 56,8 Hz) o usar displays de mayor eficiencia; añadir resistencias de segmento separadas sube el número de componentes.
- El consumo de los LEDs es pequeño frente al del 8748. A 1,2 kΩ, los 180 LEDs promedian ~16 mA; el 8748 consume ~50–100 mA. La fuente de 5 V/300 mA sobra; 500 mA da margen.

#### 4.5.2 ¿Puede el 8748 controlar los LEDs directamente?

No para los 180 LEDs. El análisis:

- **Líneas:** una matriz 10×18 directa necesita 10 columnas + 18 filas = **28 líneas**. El 8748 tiene 24 pines de puerto (P1, P2, BUS) y 3 pines de test; no alcanza.
- **Corriente de bajada:** los puertos del 8748 hunden ~1,6 mA por pin. A 1–1,5 mA por LED, una columna sí podría hundirse directamente, pero la fila activa lleva hasta 10 LEDs (10–18 mA), muy por encima de 1,6 mA.
- **Corriente de subida:** la salida alta es cuasi-bidireccional y fuente muy poca corriente (~50 µA). No puede alimentar LEDs ni bases de transistor con garantías.
- **Charlieplexing:** 180 LEDs se podrían cubrir con 14–15 pines, pero requiere alta impedancia (tri-state). Los puertos del MCS-48 son cuasi-bidireccionales, no tri-state; no es viable.
- **Conclusión:** el 8748 puede hundir las columnas a 1–1,5 mA si se acepta poca luz, pero seguiría necesitando 18 drivers de fila. Eso da más componentes que la arquitectura de 4.5.3, no menos. El 8748 debe manejar entradas lógicas de alta impedancia, no la corriente de los LEDs.

#### 4.5.3 Arquitectura recomendada: 3 integrados y 0 transistores

La matriz se puede hacer con **tres integrados 74ACT** y ninguna etapa discreta de potencia:

| Integrado | Función | Corriente que maneja |
|---|---|---|
| 1× **74ACT154** | Decodifica filas 0–15; salidas activas bajas | Hasta 18 mA por fila (una salida activa) |
| 1× **74ACT541** | Buffer #1: columnas 0–7 desde `P1.0–P1.7`; también segmentos a–g/dp | ~1,8 mA por columna; ~12,6 mA por dígito |
| 1× **74ACT541** | Buffer #2: columnas 8–9, ánodos de dígitos y filas 16–17 | ~1,8 mA por columna; ~12,6 mA por dígito; ~18 mA por fila 16/17 |

Por qué 74ACT y no 74HC:

- El 8748 entrega un alto cuasi-bidireccional de ~2,4 V. Un 74HC exige ~3,5 V de VIH y no es fiable; el **74ACT** es compatible TTL (VIH = 2,0 V) y además tiene salidas de **±24 mA**, suficientes para 18 mA de fila y 12,6 mA de dígito.
- El 74ACT154 hunde las filas 0–15 directamente: no hacen falta MOSFET ni PNP de fila.
- El 74ACT541 fuente las columnas y hunde los segmentos: no hacen falta ULN2803 ni transistores de columna.
- Los dos canales sobrantes del 541 #2 hunden las filas 16 y 17: no hace falta el 74ACT138.
- Si no se encuentra 74ACT en DIP, la alternativa es 74HCT + 18 transistores de fila; vuelve a subir el número de componentes. Verificar disponibilidad antes de comprar.

Mapa de filas:

```text
BUS.0..BUS.3 ----> A,B,C,D del 74ACT154
BUS.4         ----> E1 del 154 (activo bajo; 0 = filas 0..15)
BUS.7         ----> E2 del 154 (activo bajo; /ROW_EN)
154: Y0..Y15  ----> filas 0..15 (activas bajas)

P2.6, P2.7    ----> IN4, IN5 del 541 #2
541 #2 OUT4,5 ----> filas 16, 17 (activas bajas)
```

Con este cableado, `BUS = row` sigue funcionando sin cambiar la ISR: las filas 0–15 tienen `BUS.4 = 0` (154 habilitado); las filas 16 y 17 tienen `BUS.4 = 1` (154 deshabilitado) y el 541 #2 selecciona la fila con `P2.6/P2.7`. El 154 y el 541 #2 nunca están activos a la vez, así que no hay conflicto.

Mapa de columnas y dígitos:

```text
P1.0..P1.7   ----> IN0..IN7 del 541 #1 ----> R 1,2k ----> columnas 0..7
                                                            y cátodos a..g/dp
BUS.5, BUS.6 ----> IN0, IN1 del 541 #2 ----> R 1,2k ----> columnas 8, 9
P2.0, P2.1   ----> IN2, IN3 del 541 #2 ----> ánodos comunes de los dígitos 0 y 1
P2.6, P2.7   ----> IN4, IN5 del 541 #2 ----> filas 16 y 17
541 #2: IN6, IN7 = GND; OE de ambos 541 = GND
```

Polaridad resultante:

| Señal | Activa | Consecuencia |
|---|---|---|
| Columnas de la matriz | Alta | `P1`/`BUS.5-6` a 1 enciende la columna; la fila baja la cierra |
| Filas 0–15 | Baja | La salida seleccionada del 154 va a ~0,4 V |
| Filas 16–17 | Baja | La salida OUT4/OUT5 del 541 #2 va a ~0,4 V |
| Segmentos 7 seg | Baja | El cátodo cuelga de la columna; hay que **complementar** la fuente |
| Ánodos de dígito | Alta | `P2.0`/`P2.1` a 1 enciende el dígito |
| Blanking | — | `BUS=80H` (filas off), `P2=0FCH` (dígitos y filas 16/17 off), `P1=00H` |

Corrientes con 1,2 kΩ:

- Fila activa: hasta 10 LEDs × 1,8 mA = **18 mA**, dentro de los 24 mA del 74ACT154 y del 541 #2.
- Columna: 1,8 mA, dentro de los 24 mA del 74ACT541.
- Dígito: 7 segmentos × 1,8 mA = **12,6 mA**, dentro de los 24 mA del 74ACT541.
- El 8748 solo excita entradas CMOS (µA) y lee botones; no maneja corriente de LEDs.

Al reset, los puertos del 8748 quedan altos: `P1=FFH` (columnas altas), `BUS=FFH` (`/ROW_EN=1`, filas off) y `P2=FFH` (dígitos on). Como los segmentos también están altos, no circula corriente; el display queda apagado. El firmware debe poner `P2=0FCH` al inicializar, antes de bajar `P1`.

#### 4.5.4 Comparación de número de componentes

| Concepto | Alternativa con drivers discretos (mayor corriente) | Diseño 4.5 (recomendado) |
|---|---:|---:|
| Integrados | 2×74HC154 + 74HC04 + 2×ULN2803 = **5** | 74ACT154 + 2×74ACT541 = **3** |
| Transistores | 18 de fila + 2 de dígito = **20** | **0** |
| Resistencias | 10 columnas + 8 segmentos + 18 base/compuerta = **36** | 10 columnas + 4 pull-ups + 2 reset = **16** |
| I pico por LED | 20–30 mA | ~1,8 mA |
| I pico por fila | 200–300 mA | ~18 mA |
| I promedio de 180 LEDs | ~200–300 mA | ~16 mA |
| Fuente recomendada | 5 V/1 A | 5 V/300–500 mA |
| Refresco | 56,8 Hz | 62,5 Hz |

La versión de 4.5 elimina 2 integrados, 20 transistores y 20 resistencias, y reduce la corriente de LEDs más de 10×. El único costo es que el margen de corriente de los 74ACT es menor: no bajar de 1,0 kΩ sin cambiar a un driver de fila más fuerte.

#### 4.5.5 Cambios en el firmware respecto a 5.5

La ISR de 5.5 se escribió para la versión de bajo consumo con 10×18. Los puntos que hay que respetar son:

- **Blanking:** primero `BUS=80H` (filas 0–15 off), después `P2=0FCH` (dígitos y filas 16–17 off) y por último `P1=00H` (columnas/segmentos off). En ese orden no hay ghosting ni corriente transitoria por los dígitos.
- **Selección de dígito:** dígito 0 = `0FDH` (`P2.0=1`), dígito 1 = `0FEH` (`P2.1=1`). El ánodo lo maneja un buffer no inversor.
- **Segmentos:** la fuente sigue siendo activa alta (1 = segmento encendido), pero el cátodo cuelga de la columna y el buffer invierte la corriente. Antes de `OUTL P1,A` en el camino de dígito, añadir `CPL A`.
- **Filas 0–15:** `P2=0FCH`; **fila 16:** `P2=0BCH` (`P2.6=0`); **fila 17:** `P2=07CH` (`P2.7=0`). La tabla de 2 bytes vive en la página 3: `0x330–0x331` = `{0BCH, 07CH}`.
- **Filas y columnas de la matriz:** `BUS = row | col8<<5 | col9<<6` sigue siendo válido; para las filas 16–17, `BUS.4=1` deshabilita el 154 y el 541 #2 selecciona la fila. Las columnas son activas altas y las filas activas bajas.
- **Botones:** se sigue leyendo `P2` y enmascarando los bits 0–1 y 6–7. Durante los slots de fila, `P2.0/P2.1` están a 0; durante los de dígito, uno está a 1. Los bits 2–5 siempre están a 1, así que la lectura de botones no se corrompe.
- **Tiempo:** 20 slots × 0,8 ms = 16,0 ms → 62,5 Hz. La ISR no cambia de duración apreciable; los 74ACT añaden nanosegundos, no ciclos del 8748.

#### 4.5.6 Precauciones y límites

- **Disponibilidad:** el 74ACT154 y el 74ACT541 en DIP no son tan comunes como los 74HC/HCT. Verificar existencias antes de fijar el diseño. Si no hay 74ACT, la alternativa es 74HCT154/541 + 18 transistores de fila; vuelve a subir el número de componentes.
- **Brillo de la matriz:** 1,2 kΩ es el punto de partida. Si en el prototipo se ve tenue, bajar a 1,0 kΩ (22 mA de fila, todavía dentro de 24 mA). No bajar a 680 Ω sin cambiar el driver de fila.
- **Brillo de los dígitos:** con 1,2 kΩ y 1/20 de duty, cada segmento promedia ~0,09 mA. Es el punto más justo. Usar displays de alta eficiencia; si no alcanza, dedicar 2 slots a cada dígito (22 slots, 56,8 Hz) o añadir resistencias de segmento separadas, aceptando más componentes.
- **Límite de corriente:** el 74ACT154 y el 74ACT541 soportan 24 mA por salida; la fila con 10 LEDs a 1,2 kΩ consume ~18 mA. Si se usan LEDs de 3 V (azul/blanco) o resistencias más bajas, recalcular y verificar el límite.
- **Nivel alto del 8748:** el 74ACT es TTL-compatible (VIH = 2,0 V), pero conviene verificar en el prototipo que el alto cuasi-bidireccional del 8748 conmuta las entradas con margen. Si hay dudas, añadir pull-ups de 10 kΩ en las líneas de control; no en las salidas de los decodificadores.
- **Programación:** las entradas de los 74ACT están conectadas a `BUS` y `P2`. Los pulsos de programación del 8748 (~18 V) las destruirían. Programar el 8748 **fuera de la placa** o poner jumpers/series que desconecten los 74ACT durante la grabación. Esto es obligatorio, no opcional.
- **Salidas tri-state:** los 74ACT541 tienen OE activo bajo; unir ambos OE a GND. No dejar entradas flotantes: las no usadas del segundo 541 van a GND.
- **Sin pull-ups en las salidas del decodificador:** la salida del 154 ya es activa baja y alta en reposo; un pull-up externo solo aumenta el consumo y carga la salida.

#### 4.5.7 Alternativas de altura: 10×20 y 10×16

La altura de **18 filas** es la que permite el mínimo de **3 integrados** usando los 24 pines de puerto. Si se quiere el tablero completo de 20 filas hace falta un cuarto integrado; si se prefiere margen de pines y de EPROM, se puede bajar a 16 filas.

| Altura | LEDs | Integrados | Transistores | Pines de puerto usados | Pines de puerto libres | RAM de tablero | Slots/frame | Refresco a 0,8 ms |
|---:|---:|---|---:|---:|---:|---:|---:|---:|
| 20 | 200 | 154 + 138 + 2×541 = **4** | 0 | 22 | 2 (P2.6, P2.7) | 25 B | 22 | 17,6 ms / 56,8 Hz |
| **18** | **180** | **154 + 2×541 = 3** | **0** | **24** | **0** (quedan T0/T1/INT) | **23 B** | **20** | **16,0 ms / 62,5 Hz** |
| 16 | 160 | 154 + 2×541 = **3** | 0 | 21 | 3 (BUS.4, P2.6, P2.7) | 20 B | 18 | 14,4 ms / 69,4 Hz |

**Por qué 10×18 es el primario:**

- El **74ACT154** cubre las filas 0–15 con `BUS.0–BUS.3`. `BUS.4` es su enable: 0 para filas 0–15 y 1 para filas 16–17.
- Los dos canales libres del **541 #2** (OUT4 y OUT5) manejan las filas 16 y 17. Sus entradas son `P2.6` y `P2.7`; como el buffer no invierte y las filas son activas bajas, `P2.6=0` enciende la fila 16 y `P2.7=0` enciende la fila 17.
- `BUS = row` sigue siendo válido: las filas 16 y 17 tienen `BUS.4=1`, el 154 queda deshabilitado y el 541 #2 selecciona la fila.
- Byte de `P2` en el camino de fila: filas 0–15 = `0FCH`; fila 16 = `0BCH`; fila 17 = `07CH`. En dígitos: `0FDH` y `0FEH`. El blanking sigue siendo `0FCH`.
- La tabla de 2 bytes para `P2` vive en la página 3: `0x330–0x331` = `{0BCH, 07CH}`.

**Qué se gana y qué se pierde:**

- **18 filas:** se elimina el 74ACT138 y se mantiene el 90 % de los LEDs (180 de 200). Se usan los 24 pines de puerto; no queda ningún pin de propósito general libre, solo T0/T1/INT. La RAM de tablero baja a 23 B y el refresco sube a 62,5 Hz. Es la máxima altura con 3 integrados.
- **16 filas:** también son 3 integrados, pero sobran `BUS.4`, `P2.6` y `P2.7`, la RAM de tablero baja a 20 B y el refresco sube a 69,4 Hz. Es la opción conservadora si se quieren pines libres y más margen de EPROM.
- **20 filas:** solo se justifica si se quiere el tablero completo; cuesta un integrado más (el 138), usa 22 pines y deja 2 libres. La RAM sube a 25 B y el refresco baja a 56,8 Hz.

**Recomendación:** **10×18 es el diseño primario**: 3 integrados, 0 transistores, 180 LEDs y un tablero aún reconocible como Tetris. **10×20** queda como variante de tablero completo para quien acepte el 74ACT138; **10×16** queda como variante conservadora si se quieren pines libres y más margen de EPROM.

#### 4.5.8 BOM mínimo del prototipo 10×18

| Cantidad | Componente | Notas |
|---:|---|---|
| 1 | Intel 8748 (DIP-40, 1 KB EPROM, 6 MHz) | Programar fuera de la placa. |
| 1 | 74ACT154 (DIP-24) | Filas 0–15. |
| 2 | 74ACT541 (DIP-20) | Columnas/segmentos y columnas 8–9/dígitos/filas 16–17. |
| 180 | LEDs | Matriz 10×18; alta eficiencia. |
| 2 | Display 7 segmentos, ánodo común | Segmentos a–g/dp a las columnas 0–7. |
| 10 | Resistencia 1,2 kΩ | Una por columna; también limita los segmentos. |
| 4 | Resistencia 10 kΩ | Pull-ups de botones. |
| 1 | Resistencia 10 kΩ | Pull-up de RESET. |
| 1 | Resistencia 100 Ω | Serie del botón de RESET. |
| 1 | Cristal 6 MHz | Con 2 condensadores de 22 pF. |
| 2 | Condensador 22 pF | Cristal. |
| 4 | Condensador 100 nF | Desacoplo de los 3 integrados y del 8748. |
| 1 | Condensador 100 nF | Retardo de RESET. |
| 5 | Pulsadores | 4 de juego + RESET. |
| 1 | Fuente 5 V / 500 mA | Margen suficiente. |

No se incluyen resistencias de segmento separadas: se reutilizan las 10 resistencias de columna. Tampoco se incluyen transistores, ULN2803 ni drivers discretos. El zócalo del 8748, la matriz física y la PCB no se cuentan como componentes electrónicos.

### 4.6 El botón de reset como reinicio del juego

Sí conviene usarlo:

- **Ventajas:** no gasta GPIO, no gasta código de detección, reinicia el CPU completo y apaga el display de inmediato.
- **Comportamiento:** al pulsarlo, el juego vuelve a empezar desde cero. Es un reinicio duro, no una pausa.
- **Requisito:** el firmware limpia `0x08–0x3F` (tablero, superposición, variables y pila) y deja los puertos apagados antes de habilitar el timer. La semilla anterior, en cambio, se lee **antes** de borrar y se combina con el timer: `SEED = T XOR semilla_anterior`. Así el reset no repite la misma secuencia de piezas aunque la RAM se limpie. En el arranque en frío la semilla procede del contenido impredecible de la SRAM real; el emulador lo simula con RAM aleatoria.
- **Game over:** el firmware deja el marcador final, apaga la pieza y se detiene en `GO_HALT` (`0x3D4`); el jugador pulsa `RESET` para volver a jugar. No hace falta un botón de "start".
- **Riesgo:** una pulsación accidental borra la partida. Usar un botón recessed o etiquetado claramente, no uno de los cuatro de juego.
- **Alternativa:** si se quisiera conservar la puntuación máxima o hacer una pausa, habría que usar un quinto botón en una GPIO y código adicional. Para la versión 1, el reset es la opción más simple y coherente.

### 4.7 Puntuación en 2 dígitos hexadecimales

Dos dígitos hex representan `00`–`FF`, es decir, 0–255. La puntuación clásica de Tetris supera ese rango enseguida. Opciones:

1. **Puntuación comprimida:** +1 por cada línea eliminada, sin bonus por pieza ni por tetris, saturando en `FF`. Es la más simple y la que implementa la v1.
2. **Mostrar líneas en hexadecimal:** `00`–`FF` líneas. No es exactamente "puntuación", pero es útil y cabe.
3. **Mostrar nivel/líneas:** un dígito para nivel y otro para líneas. Se aleja de lo pedido.
4. **Cuatro dígitos:** requeriría más pines o multiplexación adicional; no cabe en el diseño de 2 dígitos.

La v1 usa la opción 1 con la escala medida: una línea suma `01`, dos líneas `02` (acumulado `03`), tres `03` (acumulado `06`) y cuatro `04` (acumulado `0A`). Al llegar a `FF` el marcador se satura y no vuelve a `00`; el firmware hace `INC R4`, comprueba el acarreo y retrocede. El marcador final se queda visible tras el game over.

---

## 5. Arquitectura del firmware

### 5.1 Estructura general

```text
RESET
  -> inicializar puertos, timer, RAM
  -> limpiar tablero, superposición y variables
  -> generar primera pieza
  -> loop principal

Loop principal:
  -> esperar a que la ISR incremente FRAME
  -> decrementar GRAVITY; si llega a 0, intentar bajar pieza
  -> si la pieza no puede bajar: LOCK (fijar), CLEAR_LINES, SPAWN
  -> leer P2, filtrar muestra estable y procesar flancos de botones
     (izquierda, derecha, rotar, bajar)
  -> si SPAWN no cabe: GAME_OVER y GO_HALT
  -> repetir

ISR del timer (cada 0,8 ms):
  -> guardar A
  -> recargar timer (10 ticks)
  -> apagar filas/dígitos
  -> si slot < 18: extraer fila del tablero, OR superposición, seleccionar fila
  -> si slot >= 18: poner segmentos, seleccionar dígito
  -> avanzar slot (0..19, vuelta en 20)
  -> restaurar A
  -> RETR
```

### 5.2 Representación del tablero y de las piezas

**Tablero:** plano de bits dividido de 23 B (sección 4.1).

**Piezas en ROM:** el juego usa cuatro tipos dentro de una caja de **3×3**. Cada rotación se guarda como una **máscara de 9 bits** en 2 bytes (little-endian); el bit `y*3+x` representa la celda `(x,y)` de la caja:

```text
4 tipos × 4 rotaciones × 2 bytes = 32 bytes
orden: L, I, +, cuadrado
offset: 2 * (tipo*4 + rotación)
```

Máscaras finales:

| Tipo | Rot 0 | Rot 1 | Rot 2 | Rot 3 |
|---|---|---|---|---|
| L | `C9/00` | `0F/00` | `26/01` | `E0/01` |
| I | `38/00` | `49/00` | `38/00` | `49/00` |
| + | `BA/00` | `BA/00` | `BA/00` | `BA/00` |
| cuadrado | `1B/00` | `1B/00` | `1B/00` | `1B/00` |

La I horizontal ocupa la fila central (bits 3–5). La I vertical ocupa la **columna izquierda** (bits 0, 3 y 6), no la central: así `x=0` alcanza la columna 0 y `x=9` la columna 9. Las rotaciones simétricas se duplican para simplificar el índice.

**Pieza en RAM:** no se guarda la pieza completa. Se guardan el tipo, la rotación, `x` e `y` en registros y una **superposición** de 3 filas × 2 bytes = **6 bytes** en `0x10–0x15`; `0x16–0x17` quedan para `TMP4`/`TMP5`:

```text
pieceRows[0..2] = 3 filas de 10 bits, ya desplazadas a la x actual
orden intercalado: [lo0, hi0, lo1, hi1, lo2, hi2]
pieceLo[i] = bits 0..7 de la fila i
pieceHi[i] = bits 8..9 en los bits 0..1 (el resto debe ser 0)
```

La superposición se recalcula al aparecer, mover o rotar:

1. Limpiar los 6 bytes de `pieceRows`.
2. Para cada una de las 3 filas de la máscara, extraer el patrón de 3 bits y desplazarlo por `x`; si los bits 8–9 se salen del tablero o la fila supera 17, el movimiento no cabe.
3. La colisión se comprueba en los dos planos para `i = 0..2`: `pieceLo[i] & rowLo[y+i]` y `pieceHi[i] & rowHi(y+i)`, más los límites de x. `rowHi(r)` es `(rowHi[r>>2] >> ((r&3)*2)) & 3`.
4. La ISR hace `lo = rowLo[y] | pieceLo[y-piezaY]` y `hi = rowHi(y) | pieceHi[y-piezaY]` solo cuando `0 <= y-piezaY < 3`.

Esto evita un buffer de sombra de 18×2 bytes y hace que la ISR sea rápida. La superposición vive en `0x10–0x15` (área de pila libre) en el 8748.

**Rotación:** por tabla, no por manipulación de bits. No hay wall kicks en la v1: si la rotación colisiona, se recupera la rotación anterior. Es más simple y cabe en el presupuesto.

**Generación de piezas:** LCG real de 8 bits, `seed = 5*seed + 1 (mod 256)`, implementado con sumas (`ADD A,R2`), no con rotaciones que arrastren acarreo. El tipo se extrae de los bits 6–7 de la semilla nueva. Si coincide con el tipo de la semilla anterior, se vuelve a tirar; así nunca hay dos piezas iguales seguidas. Al arrancar se conserva la semilla anterior y se calcula `SEED = T XOR semilla_anterior`. En frío, la semilla previa es el contenido impredecible de la SRAM; el emulador lo modela llenando la RAM con bytes aleatorios en `powerCycle()`. Por eso la secuencia inicial no es fija ni en hardware ni en el emulador. `powerCycle(false)` deja la RAM a cero para obtener un arranque determinista en las pruebas. Un "7-bag" completo costaría RAM/código y no es necesario.

### 5.3 Presupuesto de RAM

**8748 + 10×18 (mapa exacto de 64 B):**

```text
0x00 - 0x07   banco 0: estado del juego
              R0 pieceX
              R1 puntero temporal a RAM
              R2 temporal
              R3 pieceY
              R4 marcador
              R5 tipo*4 + rotación (0..15)
              R6 temporal / fila relativa
              R7 temporal

0x08 - 0x0F   pila: 4 niveles x 2 bytes (máximo permitido)
0x10 - 0x15   pieceRows[3] = 6 bytes (superposición de la pieza)
0x16 - 0x17   TMP4, TMP5
0x18 - 0x1F   banco 1: registros exclusivos de la ISR
              R0 slot de barrido (0..19)
              R1 puntero para @R1
              R2 fila: bits 0..7
              R3 fila: bits 8..9 / valor de BUS
              R4 fila actual
              R5 n = fila & 3 / indice de digito
              R6 A guardada
              R7 temp / pieceHi

0x20 - 0x31   rowLo[18] = 18 bytes (columnas 0..7)
0x32 - 0x36   rowHi[5]  =  5 bytes (columnas 8..9, 4 filas/byte)
0x37 - 0x3F   variables = 9 bytes:
              0x37 PREVBTN
              0x38 LASTRAW
              0x39 GRAVITY
              0x3A SEED
              0x3B FRAME
              0x3C LASTFR
              0x3D TMP1
              0x3E TMP2
              0x3F TMP3
```

Total: **64 B exactos**. La pila solo puede usar 4 niveles; la ISR consume uno y el `main` puede anidar hasta 3 `CALL`. Si se supera, se corrompe `pieceRows`. El emulador comprueba `SP <= 4` y avisa.

Este es el único mapa del proyecto: no hay variante 8749. Cualquier feature extra debe caber en estos 64 B o reutilizar los 9 B de temporales; no queda RAM libre.

### 5.4 Presupuesto de EPROM

Tablas finales en la página 3 (`0x300`):

```text
0x300 - 0x31F   tabla de piezas: 4 × 4 × 2 B = 32 B
0x320 - 0x32F   fuente 7 segmentos = 16 B
0x330 - 0x331   ROWP2 para filas 16 y 17 = 2 B
0x332 - 0x335   máscaras de bit = 4 B
0x336 - 0x339   spawn x por tipo = 4 B
Total: 58 B
```

Resultado medido del firmware completo:

| Página | Usado | Libre |
|---|---:|---:|
| 0 (`0x000–0x0FF`) | 242 B | 14 B |
| 1 (`0x100–0x1FF`) | 249 B | 7 B |
| 2 (`0x200–0x2FF`) | 255 B | 1 B |
| 3 (`0x300–0x3FF`) | 253 B | 3 B |
| **Total** | **999 B** | **25 B** |

- Máximo: `0x3FC`. Checksum: `0x43`.
- La ISR ocupa **161 B** (`0x009–0x0A9`); `PLACE_ROW` empieza en `0x0B0` y `GET_HI` en `0x0E2`.
- El código del juego ocupa las páginas 1 y 2 y parte de la 3: `START` en `0x100`, `BUILD` en `0x200`, `COLLIDE` en `0x253`, `LOCK` en `0x2A1`, `DO_RIGHT` en `0x2E7`, `CLEAR_LINES` en `0x33A`, `SPAWN` en `0x39B`, `GAME_OVER` en `0x3CB`, `GO_HALT` en `0x3D4` y `SET_HI` en `0x3D6`.
- Los 25 B libres están **fragmentados**: 14 B en página 0, 7 B en página 1, 1 B en página 2 (`0x2FF`) y 3 B en página 3 (`0x3FD–0x3FF`). No hay sitio para una feature nueva sin sustituir código o reorganizar tablas.
- La ROM de prueba (barrido, tablero, dígitos y botones) sigue disponible y ocupa **445 B**, máximo `0x358`, checksum `0x12`.

Interpretación:

- El presupuesto inicial de ~1005 B era pesimista: el firmware real cabe en **999 B**, con 25 B de margen. Aun así, el margen útil es menor por la fragmentación de páginas: la página 2 solo deja 1 B y la 3 solo 3 B.
- La ISR final (161 B) es el bloque más caro, pero entra completa en la página 0 y deja sitio para `PLACE_ROW`/`GET_HI`.
- Cualquier mejora post-v1 (panel de circuito, caja, charlieplexing) es externa al firmware o debe entrar en los huecos de página 0/1. No hay variante 8749.

El emulador muestra en todo momento el tamaño ocupado, el espacio libre por página y un error si el binario supera 1 KB.

### 5.5 ISR de display y timer

La ISR debe ser corta y no usar `CALL`. Usa el banco 1 de registros y `RETR`.

```asm
; Constantes del mapa de RAM
ROWLO   EQU 20H
ROWHI   EQU 32H
ROWP2   EQU 30H          ; tabla en pagina 3: 0x330 = {0BCH, 07CH}
PIECE   EQU 10H          ; 6 B: 3 filas x 2 B
FONT_LO EQU 20H          ; fuente en 0x320; MOVP3 usa el byte bajo
FRAME   EQU 3BH          ; contador de frames

TICK:
        SEL RB1
        MOV R6,A              ; guardar A
        MOV A,#246            ; 10 ticks x 32 ciclos = 320 ciclos = 0,8 ms
        MOV T,A

        ; apagar todo antes de cambiar de slot
        MOV A,#80H
        OUTL BUS,A
        MOV A,#0FCH
        OUTL P2,A
        CLR A
        OUTL P1,A

        ; slot 0..17 = fila; 18..19 = digito
        MOV A,R0
        ADD A,#0EEH
        JC  DIGIT

        ; ---------- fila ----------
        MOV A,R0
        MOV R4,A              ; R4 = fila
        ADD A,#ROWLO
        MOV R1,A
        MOV A,@R1
        MOV R2,A              ; R2 = columnas 0..7

        ; superposicion de la pieza: i = fila - piezaY (banco 0, R3)
        CLR A
        MOV R7,A
        SEL RB0
        MOV A,R3
        SEL RB1
        JZ  PIECE_TOP
        CPL A
        INC A
        ADD A,R4
        JNC NO_PIECE
        JMP PIECE_INDEX
PIECE_TOP:
        MOV A,R4
PIECE_INDEX:
        ADD A,#0FDH           ; i - 3
        JC  NO_PIECE          ; i >= 3
        ADD A,#3              ; i = 0..2
        MOV R7,A
        ADD A,R7              ; 2*i
        ADD A,#PIECE
        MOV R1,A
        MOV A,@R1
        ORL A,R2
        MOV R2,A
        INC R1
        MOV A,@R1
        MOV R7,A

NO_PIECE:
        ; columnas 8..9: rowHi[fila>>2] >> ((fila&3)*2)
        MOV A,R4
        ANL A,#03H
        MOV R5,A
        MOV A,R4
        RR A
        RR A
        ANL A,#07H
        ADD A,#ROWHI
        MOV R1,A
        MOV A,@R1
        MOV R3,A
        MOV A,R5
        JZ  HI_DONE
HI_LOOP:
        MOV A,R3
        RR A
        RR A
        MOV R3,A
        DJNZ R5,HI_LOOP
HI_DONE:
        MOV A,R3
        ANL A,#03H
        ORL A,R7
        ANL A,#03H
        SWAP A
        RL A
        ORL A,R4
        MOV R3,A

        MOV A,R4
        ADD A,#0F0H
        JNC ROW_LO
        ADD A,#ROWP2
        MOVP3 A,@A
        JMP ROW_P2
ROW_LO:
        MOV A,#0FCH
ROW_P2:
        OUTL P2,A

        MOV A,R2
        OUTL P1,A
        MOV A,R3
        OUTL BUS,A
        JMP NEXT

        ; ---------- digito ----------
DIGIT:
        MOV R5,A
        SEL RB0
        MOV A,R4
        SEL RB1
        MOV R7,A
        MOV A,R5
        JZ  DIGIT0
        MOV A,R7
        ANL A,#0FH
        JMP DIGIT_LOOKUP
DIGIT0:
        MOV A,R7
        SWAP A
        ANL A,#0FH
DIGIT_LOOKUP:
        ADD A,#FONT_LO
        MOVP3 A,@A
        CPL A
        OUTL P1,A
        MOV A,#80H
        OUTL BUS,A
        MOV A,R5
        JZ  DIGIT_SEL0
        MOV A,#0FEH
        JMP DIGIT_OUT
DIGIT_SEL0:
        MOV A,#0FDH
DIGIT_OUT:
        OUTL P2,A
        JMP NEXT

NEXT:
        INC R0
        MOV A,R0
        ADD A,#0ECH
        JNC NOWRAP
        CLR A
        MOV R0,A
        MOV R1,#FRAME         ; un frame completo cada 20 slots
        MOV A,@R1
        INC A
        MOV @R1,A
NOWRAP:
        MOV A,R6
        RETR
```

Notas:

- **Recarga del timer al principio.** Si se recarga al final, el periodo real del slot es `0,8 ms + duración de la ISR`; el refresco baja y la estimación de CPU deja de ser válida. Al recargar al principio, el periodo es 0,8 ms (más la latencia de interrupción) y la ISR cabe dentro de él.
- **Puntero `@R1`.** En MCS-48, `MOV A,@R1` usa el contenido completo de R1 como dirección de RAM. Por eso hay que hacer `R1 = ROWLO + row` antes de leer `rowLo`; no basta con `R1 = row`.
- **Comparación y wrap del slot.** El contador debe dar la vuelta en 20, no en 32. `ADD A,#0EEH` (256−18) y `JC DIGIT` detectan el primer slot de dígito (18); el camino sin acarreo es fila. Al final, `ADD A,#0ECH` (256−20) y `JNC NOWRAP` dejan pasar los slots 1–19 y obligan a limpiar R0 solo cuando el slot incrementado es 20.
- **`MOVP3` y las tablas.** La fuente está en `0x320`; `FONT_LO = 20H` y `MOVP3 A,@A` lee `0x300 + A`, es decir, `0x320 + dígito`. `ROWP2 = 30H` apunta a `0x330`; el índice 0/1 selecciona `0BCH` (fila 16) o `07CH` (fila 17).
- **`ORL BUS,#...` y `ORL P2,#...` no se usan.** Esas instrucciones hacen lectura-modificación-escritura del pin, no del latch; con cargas externas o botones pueden devolver un valor inesperado. Todas las salidas se escriben con `MOV A,#...; OUTL ...`, que fija el latch completo.
- **`OUTL P2` y los botones.** Al apagar se escribe `0FCH`, no `0FFH`: `P2.0/P2.1` a 0 apagan los ánodos de los dígitos, `P2.6/P2.7` a 1 apagan las filas 16/17 y `P2.2–P2.5` a 1 dejan los botones como entrada. Al seleccionar un dígito se escribe `0FDH` o `0FEH`; al seleccionar una fila, `0FCH`, `0BCH` o `07CH`. Todos esos valores mantienen los botones en 1.
- **Orden del blanking.** Primero `BUS=80H`, después `P2=0FCH` y por último `P1=00H`. Si se bajara `P1` antes de apagar los dígitos, los cátodos quedarían a 0 con los ánodos aún altos y se encenderían todos los segmentos.
- **Caso especial `piezaY = 0`.** Con `piezaY = 0`, `CPL A; INC A` deja A = 0 y `ADD A,R4` nunca produce acarreo, así que el camino normal descartaría todas las filas. Por eso se prueba `MOV A,R3; JZ PIECE_TOP` antes de complementar: en MCS-48 `JZ` examina el acumulador directamente (no un flag Z), de modo que detecta `piezaY = 0` sin instrucciones extra de comparación. En ese caso `i = row` y el resto del rango (`i < 3`) se comprueba igual.
- **Rango de la superposición.** `ADD A,R4` deja carry=1 si `row >= piezaY`; `JNC NO_PIECE` descarta las filas por encima de la pieza. Después, `ADD A,#0FDH` y `JC NO_PIECE` descartan `i >= 3`; `ADD A,#3` recupera el índice 0..2. Sin el primer `JNC`, un `i` negativo (255) parecería válido y la ISR leería `pieceRows` fuera de rango.
- **Superposición y concurrencia.** La ISR lee `piezaY` (R3 del banco 0) y `pieceRows` en dos accesos. El `main` reconstruye la pieza y actualiza la posición en una ventana de pocos ciclos; si se quiere garantía estricta contra tearing, se pueden deshabilitar las interrupciones de timer (`DIS TCNTI`/`EN TCNTI`) durante `BUILD`. En la práctica no se observa glitch con el refresco a 62,39 Hz.
- **Optimización del byte alto.** El bucle `HI_LOOP` desplaza 0, 2, 4 o 6 bits. Si el presupuesto de ciclos aprieta, se puede mantener un registro `rowHiShift` que rote 2 bits por fila y se recargue cada 4 filas; ahorra el bucle a costa de un registro y de inicializarlo en el slot 0.
- **Contador de frames.** Al dar la vuelta el slot 20, la ISR incrementa `FRAME` (`0x3B`); el bucle principal compara con `LASTFR` y procesa exactamente un paso por frame.
- **Tiempo medido.** La ISR completa mide **105,4 ciclos de media y 132 ciclos en el peor caso** (263–330 µs a 2,5 µs/ciclo). Sobre un slot de 0,8 ms es **32,9 % de media y 41,3 % en el peor caso**. El refresco medido es **62,39 Hz**. El emulador muestra estas cifras en vivo.
- **Tamaño medido.** La ISR ocupa **161 B** (`0x009–0x0A9`). El firmware completo ocupa **999 B**, máximo `0x3FC`, checksum `0x43`, con 25 B libres repartidos en 14/7/1/3 B por página. La ISR es el bloque más caro, pero entra completa en la página 0 y deja sitio para `PLACE_ROW` y `GET_HI`.
- **Página.** La ISR debe caber en una sola página de 256 B (empieza en `0x007`); los saltos condicionales (`JC`, `JZ`, `DJNZ`) no pueden cruzar a la página siguiente. La versión medida mide 161 B y cabe en la página 0 (termina en `0x0A9`). Si crece, hay que reorganizarla o mover parte del código a otra página con un `JMP` de ida y vuelta fijo; no usar `CALL` porque consume pila.

### 5.6 Entrada y jugabilidad

- 4 botones: rotar, izquierda, derecha, bajar.
- Antirrebote por software: `READ_BTN` muestrea `P2` una vez por frame (~16,0 ms). Si la muestra difiere de `LASTRAW`, solo actualiza `LASTRAW` y descarta el frame; la acción se procesa cuando dos muestras consecutivas coinciden (~16–32 ms). Es un filtro de una confirmación, más barato que el de tres muestras previsto en el análisis.
- Las cuatro acciones son **solo de flanco**: `edge = muestra & ~PREVBTN`. Mantener un botón pulsado no repite la acción; hay que soltar y volver a pulsar. La v1 no tiene auto-repeat ni DAS.
- Izquierda/derecha: un paso de una columna por pulsación. Si el movimiento no cabe, la pieza no se mueve.
- Bajar: una fila por pulsación. Si la pieza ya está apoyada, `DO_DOWN` devuelve `A=1` (no salta `JZ`) y el firmware pone `GRAVITY=1`, de modo que el bloqueo ocurre en el frame siguiente. No hay hard drop.
- Rotar: solo en flanco, sin repetición. No hay wall kick: si la rotación colisiona, se recupera la rotación anterior.
- Gravedad: `GRAVITY=24` frames (~385 ms) por fila; baja manualmente y vuelve a 24.
- No hay pausa ni start: el juego arranca tras el reset; al terminar, se espera reset.
- Game over: si la pieza nueva colisiona al aparecer, `GAME_OVER` apaga la superposición, deja el marcador final y salta a `GO_HALT`; el juego no vuelve a responder hasta el reset.
- La lectura de P2 enmascara los bits 0–1 (selecciones de dígito) y 6–7 mediante `CPL A; RR A; RR A; ANL A,#0FH`; los botones activos a nivel bajo son los bits 2–5.

### 5.7 Esqueleto de arranque

```asm
        ORG 0000H
        JMP START

        ORG 0003H          ; interrupción externa no usada
        RETR

        ORG 0007H          ; timer
        JMP TICK

        ORG 0100H
START:
        DIS TCNTI
        DIS I
        MOV A,#0FCH        ; digitos y filas 16/17 off, botones como entrada
        OUTL P2,A
        CLR A
        OUTL P1,A
        MOV A,#80H         ; blanking del BUS
        OUTL BUS,A

        ; conservar la semilla: el reset no borra la RAM
        MOV R1,#SEED
        MOV A,@R1
        MOV R6,A

        ; limpiar 0x08..0x3F (tablero, superposicion, variables y pila)
        CLR A
        MOV R0,#08H
        MOV R7,#56
CLR_ALL:
        MOV @R0,A
        INC R0
        DJNZ R7,CLR_ALL
        MOV R4,A           ; marcador = 0

        ; SEED = T XOR semilla anterior
        CLR A
        MOV T,A
        STRT T
        MOV R7,#0
SEED_DLY:
        DJNZ R7,SEED_DLY
        MOV A,T
        XRL A,R6
        MOV R1,#SEED
        MOV @R1,A

        MOV R1,#GRAVITY
        MOV @R1,#24
        MOV A,#246         ; 0,8 ms por slot
        MOV T,A
        STRT T
        EN TCNTI
        CALL SPAWN         ; primera pieza
MAIN:
        ; esperar un frame, gravedad, botones por flanco
        JMP MAIN
```

El reset no borra la RAM, así que `START` limpia `0x08–0x3F` (incluye `pieceRows` en `0x10–0x15`, `TMP4`/`TMP5`, el tablero y las variables). La semilla se lee **antes** del borrado; si no, cada partida empezaría igual. En el 8748 real, la SRAM al encender contiene valores impredecibles; el emulador reproduce ese comportamiento con `powerCycle()` aleatorio. `SPAWN` fija `R0` (x), `R3` (y) y `R5` (tipo·4 + rotación), y el resto de registros se escribe antes de leerse.

### 5.8 Alternativas si el 8748 no alcanzara (no necesarias en la v1)

El firmware final **sí entró**: 999 B de 1024 B y 64 B de RAM exactos. Esta sección queda como plan de contingencia documentado, no como trabajo pendiente. El objetivo es 8748, así que no se considera el 8749. Si en el futuro una feature no cupiera, las opciones serían:

1. **Optimizar el código:** mover tablas a la página actual con `MOVP`, usar una tabla de piezas con solo rotaciones únicas, reutilizar subrutinas y medir cada bloque en el emulador.
2. **Recortar features:** eliminar el filtro de flanco doble, reducir la gravedad a un valor fijo, quitar la variabilidad de la semilla o usar una puntuación aún más simple. El juego base (10×18, 4 piezas, 4 botones, marcador hex) se mantiene.
3. **EPROM externa + 8243:** `EA` alto, 2732/2716 externa y un 8243 en `P2.4–P2.7` para recuperar E/S. Es un rediseño grande, añade código y sale del 8748 "de un solo chip"; solo como último recurso.
4. **RAM externa:** no es necesaria; el mapa de 64 B ya cabe. Si se usara, consumiría el BUS y agravaría el problema de E/S.

No se contempla cambiar a 8749: la decisión del proyecto es **8748 exclusivamente**.

---

## 6. Emulador y entorno de desarrollo en un solo HTML

### 6.1 Requisitos

El archivo `tetris8748.html` debe:

- Abrirse directamente desde el disco (`file://`) sin servidor.
- No hacer ninguna petición externa: sin CDN, sin fuentes remotas, sin imágenes remotas.
- Incluir todo el CSS y JavaScript embebido.
- Ensamblar el código fuente MCS-48 a binario.
- Cargar y ejecutar el binario en un núcleo MCS-48.
- Mostrar el hardware: matriz **10×18**, 2 displays 7 segmentos, 4 botones de juego y botón de reset.
- Mostrar el estado del CPU: PC, A, PSW, flags, bancos de registros, pila, timer, prescaler, interrupciones, puertos, ciclos.
- Mostrar desensamblado, RAM, EPROM y traza de ejecución.
- Permitir `Run`, `Pause`, `Step`, `Reset`, cambio de velocidad y breakpoints.
- Exportar `.bin` e Intel HEX de 1 KB, con relleno `0xFF`.
- Guardar/cargar el estado y el código (descarga/upload; `localStorage` es opcional).
- Advertir de página cruzada, pila excedida, RAM fuera de rango y binario demasiado grande.

### 6.2 Arquitectura interna del archivo

```text
+---------------------------------------------------------------+
| MCS48Core                                                     |
|  - 4 KB ROM, 64 B RAM, puertos, timer, interrupciones           |
|  - pila en RAM 0x08..0x17, PSW, DBF, bancos                    |
|  - reset real: no borra RAM                                    |
+---------------------------------------------------------------+
| MCS48Assembler                                                |
|  - lexer/parser, dos pasadas, expresiones, ORG/EQU/DB/DS       |
|  - validación de página y banco                               |
|  - salida BIN + Intel HEX + listing + símbolos                |
+---------------------------------------------------------------+
| HardwareBoard                                                 |
|  - matriz 10x18, 74ACT154, 2x 74ACT541, dígitos               |
|  - botones, reset, modelo de scan por slots                   |
+---------------------------------------------------------------+
| Debugger / Disassembler / UI                                  |
|  - editor, breakpoints, step, traza, memoria, canvas           |
+---------------------------------------------------------------+
```

### 6.3 Núcleo del CPU

Debe implementar el MCS-48 oficial, no solo el subconjunto que use el Tetris, para que sirva como entorno de desarrollo general:

- Juego completo de instrucciones de 1 y 2 bytes.
- Ciclos de 1 y 2 ciclos de máquina; 15 clocks por ciclo.
- `PSW` con `CY`, `AC`, `F0`, `BS`, `SP`; `F1`, `DBF` e interrupción como estados separados.
- Pila en RAM `0x08`–`0x17`, con `SP` de 3 bits.
- Semántica de página de 256 B para saltos condicionales, `MOVP`, `JMPP`.
- `JMP`/`CALL` de 2 KB, `SEL MB0/MB1` para el banco.
- Timer/contador de 8 bits, preescalador /32, overflow, `JTF`, interrupción.
- Interrupciones externa y de timer, vectores `0x003`/`0x007`, `RETR`.
- Puertos cuasi-bidireccionales: latch de salida y pin de entrada; botones que fuerzan a 0.
- Reset con el comportamiento real: PC=0, interrupciones off, timer off, puertos altos, RAM intacta.
- Modelo 8748 (1 KB/64 B) exclusivamente; sin selector de 8749.
- Detección de pila llena/desbordada y de acceso a RAM fuera de rango.
- En el modelo 8748, aviso si el programa usa más de 4 niveles de pila (porque `0x10–0x15` es la superposición y `0x16–0x17` son temporales).

Para validar la exactitud:

- Comparar trazas contra el núcleo `mcs48` de MAME (licencia BSD-3-Clause) o contra un 8048 real.
- Programas de prueba por instrucción, con resultados esperados.
- Pruebas de timer, interrupciones, pila, puertos y reset.
- Ensamblar los mismos programas con `asm48` y comparar los binarios.

### 6.4 Ensamblador integrado

El ensamblador debe ser propio y vivir en JavaScript, sin depender de binarios externos. Alcance mínimo:

- Etiquetas, `ORG`, `EQU`, `DB`, `DS`, `END`, comentarios con `;`.
- Expresiones: `+`, `-`, `*`, `/`, `&`, `|`, `^`, `<<`, `>>`, paréntesis, `$`, caracteres.
- Todos los mnemónicos MCS-48 y sus modos de direccionamiento.
- Dos pasadas: la primera calcula direcciones y símbolos; la segunda emite bytes.
- Validación de página para saltos condicionales; error claro si se cruza.
- Validación de rango para `JMP`/`CALL`; advertencia si se usa un banco.
- Análisis de pila: estimar la profundidad máxima y avisar si supera 4 niveles en el 8748.
- Salida:
  - binario de 1024 bytes, relleno `0xFF`;
  - Intel HEX con checksum;
  - listing con dirección, bytes y línea fuente;
  - tabla de símbolos y errores con línea/columna.

No se necesita `eval`; el parser debe ser explícito. Si se quiere compatibilidad con `asm48`, se puede importar un `.asm` ya ensamblado y cargar el `.bin`/`.hex` directamente.

### 6.5 Modelo de hardware

El emulador no debe limitarse a pintar una matriz: debe modelar el circuito para que los bugs de polaridad y blanking se vean.

- **Matriz 10×18:** cada LED se enciende si su fila está activa (baja) y su columna está alta. Modelar el sentido real de la corriente: el 541 fuente la columna y el 154/541 #2 hunden la fila.
- **74ACT154:** 4 entradas de dirección (`BUS.0–BUS.3`), salidas activas bajas, `E1=BUS.4` y `E2=BUS.7`. Solo una salida activa; si `BUS.4=1` o `BUS.7=1`, todas las salidas quedan altas.
- **Filas 16–17:** OUT4/OUT5 del 541 #2, desde `P2.6/P2.7`; activas bajas. El 154 está deshabilitado en esos slots.
- **74ACT541:** no inversor. El #1 bufferiza las columnas 0–7 y hunde los cátodos de los segmentos; el #2 maneja columnas 8–9, ánodos de dígitos y filas 16–17.
- **Dígitos:** ánodo común; `P2.0/P2.1` activos altos a través del 541 #2. Los segmentos se encienden con `P1` bajo (el 541 #1 hunde el cátodo), así que la fuente se complementa antes de `OUTL P1`.
- **Botones:** activos bajos; pull-ups; `P2.0/P2.1` y `P2.6/P2.7` son salidas y no deben contarse como botones. Enmascarar bits 0–1 y 6–7.
- **Reset:** reinicia el CPU pero no la RAM; el modelo debe conservar la RAM y mostrar que el firmware la limpia.
- **Scan:** 20 slots (0–17 filas, 18–19 dígitos); el emulador debe mostrar el slot actual, la fila/dígito seleccionado, el byte de `P2` y el patrón de columnas.
- **Blanking:** modelar el orden `BUS=80H`, `P2=0FCH`, `P1=00H`. Si el firmware cambia de slot sin apagar, el emulador puede resaltar el ghosting y advertir.
- **ROWP2:** modelar la tabla de `0x330–0x331` para que las filas 16/17 solo se enciendan con `P2.6/P2.7` a 0.

### 6.6 Interfaz visual

Distribución propuesta:

```text
+----------------------------------------------------------------------+
| TETRIS 8748   [Ensamblar] [Run] [Pause] [Step] [Reset]  6 MHz  [x]  |
+------------------------+---------------------------+-----------------+
| Editor de código       | Hardware                  | CPU / depuración |
| 0000 START: ...        |  Matriz 10x18 LEDs        | PC  A  PSW       |
| 0001 ...               |  [00] [00] 7 segmentos    | R0..R7 bancos    |
| ...                    |  [<] [>] [R] [v] [RESET]  | pila, timer      |
|                        |  LEDs de puertos          | desensamblado    |
+------------------------+---------------------------+-----------------+
| Consola / errores / RAM / ROM / traza / inspector de bits            |
+----------------------------------------------------------------------+
```

Detalles de UI:

- **Editor:** `textarea` monoespaciado con números de línea; resaltado de la línea actual; breakpoints por línea/dirección. El resaltado de sintaxis puede ser una capa `<pre>` detrás del texto o quedarse para una segunda versión.
- **Matriz:** `canvas` de alta resolución, LEDs con brillo; opción de ver la matriz física y el patrón de scan.
- **7 segmentos:** dos dígitos dibujados con segmentos; muestran `00`–`FF`.
- **Botones:** clic/touch y teclado (flechas, Z/X, etc.); el botón `RESET` debe verse distinto de los 4 de juego.
- **Puertos:** LEDs que muestran P1, BUS y P2, con los bits activos resaltados.
- **CPU:** PC, A, PSW, `CY/AC/F0/BS/SP`, `F1`, `DBF`, `I`, timer, prescaler, ciclos, instrucción actual y siguiente.
- **Memoria:** RAM en hex, con la pila resaltada; ROM en hex; mapa de uso.
- **Inspector de bits:** al hacer clic en una celda de la matriz, mostrar `rowLo[y]`, `rowHi[y>>2]`, el bit, la máscara y si pertenece al tablero o a la superposición.
- **Inspector del plano de bits:** ver los 18 bytes `rowLo`, los 5 bytes `rowHi`, `pieceRows[3]` y el patrón de 10 bits de cada fila.
- **Analizador lógico:** líneas de `BUS.0–4`, `/ROW_EN`, `P1`, `BUS.5–6`, `P2.0–1`, `P2.6–7`; ver el timing de los 20 slots.
- **Presupuesto:** RAM usada/libre, EPROM usada/libre por página, profundidad de pila, ciclos de ISR, refresco y carga de CPU.
- **Traza:** buffer circular de las últimas N instrucciones; exportable.
- **Breakpoints/watchpoints:** parar en PC, en escritura a una dirección de RAM o en un puerto.
- **Reset real:** el botón de hardware reinicia el CPU pero **no borra la RAM**; debe verse claramente. Añadir un botón separado de "Power cycle" que borra/aleatoriza la RAM para probar la inicialización.
- **Estado:** guardar/cargar JSON con CPU, RAM, puertos y timer.

### 6.7 Estrategia de un solo archivo

Hay dos formas:

1. **Escribir directamente `tetris8748.html`** con secciones `<style>` y `<script>`. Es lo más simple para cumplir el requisito, pero un archivo de 3.000–6.000 líneas se vuelve incómodo de mantener.
2. **Desarrollar en módulos** (`src/core.js`, `src/assembler.js`, `src/ui.js`) y usar un script de build (esbuild, rollup o similar) que los incruste en un único HTML. El artefacto final sigue siendo **un solo archivo autocontenido**. Recomendado si el proyecto va a crecer.

Reglas para el archivo final:

- Sin `import` externos ni `fetch()` de recursos locales.
- Sin fuentes, imágenes o scripts remotos.
- Iconos en SVG inline o caracteres Unicode.
- Descargas con `Blob` y `<a download>`.
- Carga de archivos con `<input type="file">` + `FileReader`.
- `localStorage` solo como comodidad; no depender de él.
- Un `meta` CSP puede bloquear cargas externas, pero debe permitir el script inline; probar en Chrome/Edge/Firefox.
- Tamaño estimado: 100–250 KB de HTML; no es un problema.

### 6.8 Rendimiento

- 6 MHz = 400.000 ciclos de máquina/s. Un motor JS bien escrito ejecuta millones de operaciones simples por segundo; no hace falta Web Worker para tiempo real.
- Loop con `requestAnimationFrame`: calcular ciclos según `dt`, ejecutar en bloques, actualizar UI una vez por frame.
- Modo "máximo": ejecutar varios millones de ciclos por frame o hasta breakpoint.
- Si se añade un Worker, puede hacerse con un `Blob` inline; el archivo sigue siendo uno solo. No es necesario en la v1.

### 6.9 Pruebas integradas

- **Self-test de CPU:** ROM de prueba que ejercita aritmética, flags, saltos, pila, timer e interrupciones; muestra `PASS`/`FAIL` en los displays.
- **Test de display:** encender todos los LEDs, recorrer las 18 filas, mostrar `00`–`FF` en los dígitos.
- **Test de botones:** cada botón enciende un LED/segmento identificable.
- **Test de reset:** comprobar que el CPU vuelve a `0x000`, que los puertos quedan altos y que la RAM no se borra; el firmware debe limpiarla.
- **Test de pila:** provocar 4 niveles y comprobar que no se toca `0x10–0x17` (superposición y temporales); el emulador avisa si se supera.
- **Fuzzing:** entradas aleatorias y ejecución de millones de ciclos para detectar bloqueos.

---

## 7. Toolchain de EPROM y grabación

### 7.1 Salida del ensamblador

- `firmware.bin`: 1024 bytes para el 8748, relleno `0xFF`.
- `firmware.hex`: Intel HEX con checksum, 16 bytes por línea.
- `firmware.lst`: listing con direcciones y bytes.
- `firmware.map`: símbolos y rangos de página.

### 7.2 Programador

El 8748 **no es un EPROM paralelo estándar**. Su programación requiere:

- reloj en `XTAL1` (1–6 MHz),
- secuencia de direcciones y datos por `BUS` y `P2.0/P2.1`,
- pulsos de programa,
- tensiones de programación: **~21 V en `Vdd`** y **~18 V en `EA` y `PROG`** (confirmar con la hoja de datos de la versión exacta del 8748),
- uso de `RESET` para el latch de dirección.

Las listas actuales de **TL866II Plus** y **T48** (XGecu, V13.16) **no incluyen el 8748**. No conviene comprar uno de esos programadores esperando que grabe este chip.

Opciones:

- **Programador dedicado MCS-48** (por ejemplo, el proyecto HVEprom de Matt Millman, que soporta el 8748, o el programador de Bygone Bytes).
- **Programador comercial** con soporte explícito, por ejemplo Elnec BeeProg4/BeeHive404 (verificar adaptador y versión de software).
- **Diseñar un programador propio** con una fuente de 21 V, pulsos de 18 V, drivers y secuencia de pulsos. Es un proyecto aparte y con riesgos; no se recomienda como primer paso.

Además hace falta un **borrador UV** para el 8748 con ventana (20–30 minutos típicos, según lámpara), o usar una versión OTP si se encuentra.

### 7.3 Precauciones de programación

- Programar el chip **fuera de la placa** o con jumpers que desconecten:
  - la red RC y el botón de `RESET`,
  - la conexión de `EA` a GND,
  - el cristal de 6 MHz.
- No aplicar las tensiones de programación (~18–21 V) a la placa de juego.
- Verificar en blanco antes de grabar y verificar después.
- Etiquetar el chip y mantener una copia del `.bin`/`.hex` de cada versión.

---

## 8. Plan de desarrollo ejecutado

| Fase | Estado | Resultado |
|---|---|---|
| 0 — Análisis | Completada | 10×18, 8748 exclusivo, 3 integrados y mapa de 64 B definidos. |
| 1 — Emulador mínimo | Completada | `tetris8748.html` con núcleo MCS-48, ensamblador, UI, hardware y ROM de prueba. |
| 2 — Depuración y validación | Completada | ISR medida, pruebas por pieza/colisión/líneas/game over, avisos de pila y página. |
| 3 — Firmware Tetris | Completada | `full.asm`: 999 B, checksum `0x43`, 64 B de RAM, juego completo y randomizer. |
| 4 — Prototipo físico | Pendiente | Requiere chip, programador y material; bloqueada por disponibilidad. |
| 5 — Placa y acabado | Post-v1 | PCB, caja y panel de circuito (sección 12). |

### Fase 3 — Resultado del firmware

- Cuatro piezas 3×3 (L, I, +, cuadrado) con cuatro rotaciones cada una.
- Movimiento lateral, rotación sin wall kick, bajada manual, gravedad de 24 frames y bloqueo.
- Borrado de 1–4 líneas con desplazamiento del plano de bits y marcador `+1` por línea, saturado en `FF`.
- Generador LCG `5s+1` con semilla variable y rechazo de repeticiones consecutivas.
- Game over en `0x3D4` y reinicio por reset.
- Entregables: `full.asm`, binario/HEX exportables desde el emulador y pruebas headless documentadas en `docs/DESARROLLO.md`.

### Fase 4 — Prototipo físico (pendiente)

- Montar la matriz de 180 LEDs, los 74ACT154/541, displays, botones, reset, cristal y fuente en breadboard.
- Grabar el 8748 y probar.
- Ajustar brillo, ghosting y antirrebote.
- Verificar la corriente de fila (~18 mA), la de los dígitos (~12,6 mA) y la temperatura de los 74ACT.

### Fase 5 — Placa y acabado (post-v1)

- PCB, zócalo, borrador UV accesible, etiquetas.
- Caja con matriz, dígitos encima y botones debajo.
- Panel central conmutable juego/circuito en el emulador.

Criterios de aceptación de la v1:

- [x] El emulador ejecuta el firmware a velocidad real sin bloquearse.
- [x] El binario entra en **1 KB** y el mapa de RAM no pisa la pila ni la superposición.
- [x] El display no parpadea y los botones responden con antirrebote por flanco.
- [x] El reset reinicia el juego de forma fiable con una secuencia distinta.
- [ ] El programador verifica el chip sin errores (pendiente de hardware).

---

## 9. Riesgos y mitigaciones

| Riesgo | Estado en la v1 | Mitigación / siguiente paso |
|---|---|---|
| EPROM de 1 KB insuficiente | **Cerrado, justo** | 999 B, 25 B libres fragmentados (14/7/1/3 por página). No hay sitio para features nuevas sin sustituir código. |
| RAM de 64 B insuficiente | **Cerrado, exacto** | Mapa de 5.3; 64 B usados; pila limitada a 4 niveles. Cualquier variable nueva exige quitar otra. |
| Pila corrompe `pieceRows` | **Controlado** | ISR sin `CALL`, máximo medido `maxSP=4`; el emulador avisa si se supera. |
| Programador incompatible | **Abierto** | TL866II Plus y T48 V13.16 no soportan el 8748. Hace falta un programador MCS-48 dedicado o comercial con soporte explícito. |
| Reset interfiere con la programación | Abierto | Jumper/zócalo separado; programar fuera de la placa. |
| 74ACT154/541 DIP difíciles de conseguir | **Abierto** | Verificar existencias antes de comprar; si no hay, 74HCT + 18 transistores de fila. |
| Corriente de fila cerca del límite | Pendiente de prototipo | 18 mA a 1,2 kΩ y 22 mA a 1,0 kΩ, dentro de 24 mA; no bajar de 1,0 kΩ; medir. |
| Brillo bajo, sobre todo en los dígitos | **Pendiente de prototipo** | LEDs y displays de alta eficiencia; 1,0 kΩ; si hace falta, 2 slots por dígito o resistencias de segmento separadas. |
| 24 pines usados, sin reserva | **Cerrado** | No se añaden features que necesiten GPIO; solo quedan T0/T1/INT. |
| Ghosting | **Controlado en emulador** | Orden `BUS=80H`, `P2=0FCH`, `P1=00H`; falta verificarlo en hardware. |
| Emulador inexacto | **Mitigado** | Pruebas de piezas, colisiones, líneas, game over y saturación; comparación con MAME pendiente. |
| Un solo HTML difícil de mantener | **Aceptado** | El proyecto prioriza el archivo único offline; hay scripts de apoyo para ensamblar y probar. |
| Marca "Tetris" | Bajo | Uso privado; si se distribuye, usar otro nombre. |

---

## 10. Decisiones cerradas y pendientes

Decisiones cerradas en la v1:

1. **CPU:** Intel **8748 exclusivamente**; el 8749 queda fuera.
2. **Tablero:** **10×18** LEDs.
3. **Display:** **74ACT154 + 2×74ACT541 = 3 integrados, 0 transistores**, multiplexado directo de 20 slots.
4. **Reset:** reinicio duro; el firmware limpia la RAM y conserva la semilla para variar la partida.
5. **Piezas:** cuatro tipos en caja **3×3** (L, I, +, cuadrado), con cuatro rotaciones por tabla.
6. **Puntuación:** `+1` por línea, dos dígitos hex, saturación en `FF`.
7. **Generador:** LCG `5s+1` con rechazo de repeticiones consecutivas y semilla variable.
8. **Entrada:** cuatro botones de flanco, sin auto-repeat, con filtro de muestra estable.
9. **Emulador:** un único `tetris8748.html` offline, sin CDN, con firmware completo por defecto y ROM de prueba disponible.

Pendientes para la fase física:

1. **Matriz:** ¿LEDs discretos o módulos de matriz? ¿Difusor?
2. **Display 7 segmentos:** ¿ánodo común (recomendado) o cátodo común?
3. **Programador:** hace falta uno compatible con el 8748; ni TL866II Plus ni T48 V13.16 lo soportan.
4. **Disponibilidad:** confirmar 74ACT154/74ACT541 en DIP.
5. **Brillo real:** medir a 1,2 kΩ y ~0,09 mA medio por segmento en protoboard.

No se contempla EPROM externa + 8243: el firmware ya entra en 1 KB. Solo se consideraría si una feature futura rompiera el presupuesto.

---

## 11. Referencias y recursos

- Intel, *MCS-48 Family of Single Chip Microcomputers User's Manual*, 1980. Contiene arquitectura, reset, timer, pila y programación de EPROM.
- Intel, hoja de datos del 8748/8748-6/8748-8.
- Lowell O. Turner, *Intel MCS-48 Information Page* (pinout y diferencias de pines): http://www.nyx.net/~lturner/mcs48_pin.html
- MAME, núcleo `mcs48` (referencia de comportamiento y temporización): `src/devices/cpu/mcs48/`.
- `asm48`, ensamblador cruzado para 8048: https://github.com/daveho/asm48
- Matt Millman, programador HVEprom para MCS-48: https://www.mattmillman.com/projects/hveprom-project/
- Elnec, dispositivo 8748 y programadores compatibles: https://www.elnec.com/en/device/Intel/8748/
- XGecu, listas de dispositivos TL866II Plus y T48 (V13.16): https://github.com/Kreeblah/XGecu_Software
- Bygone Bytes, programador 8748: https://www.bygonebytes.co.uk/8748_Programmer.html
- Wikipedia, Intel MCS-48: https://en.wikipedia.org/wiki/Intel_MCS-48

---

## 12. Tareas post-v1

Estas tareas no forman parte del firmware de 999 B ni de la validación actual. Quedan para después de cerrar la primera versión.

### 12.1 Panel central conmutable: juego o circuito

- Añadir un selector **Juego / Circuito** en el panel central del emulador.
- **Juego** mantiene la placa actual: matriz 10×18, dos dígitos y botones.
- **Circuito** muestra un diagrama tentativo y offline del hardware:
  - 8748 con P1, P2 y BUS,
  - 74ACT154 para las filas 0–15,
  - 74ACT541 #1 para columnas/segmentos,
  - 74ACT541 #2 para columnas 8–9, dígitos y filas 16–17,
  - matriz de 180 LEDs, displays de ánodo común, botones, reset, cristal y resistencias de 1,2 kΩ.
- El cambio de vista no debe alterar el estado del emulador ni consumir ciclos del 8748. Puede dibujarse con SVG/canvas inline.
- Opcional: resaltar en el diagrama las señales activas (fila, dígito, botón).

### 12.2 Caja física

- Frontal: matriz de **10×18 LEDs**.
- Encima de la matriz: los **dos dígitos 7 segmentos**.
- Debajo de la matriz: los **cuatro botones** de juego (izquierda/derecha arriba; rotar/bajar abajo).
- Reset en un lugar protegido (recessed) para no borrar la partida por accidente.
- Electrónica dentro de la caja: 8748, 74ACT154, 2×74ACT541, resistencias, cristal, desacoplo y fuente.
- Prever acceso para programar el 8748 fuera de la placa o mediante jumpers.
- Documentar medidas, separación de LEDs, difusor y ángulo de visión.

### 12.3 Análisis de charlieplexing

El análisis preliminar indica que **no compensa** para este diseño, pero debe cerrarse con números y una prueba en protoboard:

- **Pines:** 180 LEDs requieren `n(n−1) ≥ 180`; con **14 líneas** se cubren 182 LEDs. El 8748 tiene 24 pines de puerto, así que el conteo de pines no es el problema.
- **Tri-state:** charlieplexing necesita alta impedancia real. Los puertos del MCS-48 son cuasi-bidireccionales (no tri-state); harían falta drivers externos con enable por línea o por grupos, no un simple 74ACT541 de OE común.
- **Componentes:** se eliminaría el 74ACT154, pero aparecerían los drivers tri-state y probablemente más integrados que los 3 actuales; las resistencias pasan de 10 a 14. El ahorro de componentes no está garantizado.
- **Refresco:** 180 LEDs a 60 Hz exigen ~10,8 kHz, es decir, ~92 µs por LED. La ISR del 8748 tendría que seleccionar el par de líneas, la polaridad y el patrón en ese tiempo; es probable que no quepa sin bajar la frecuencia y provocar parpadeo.
- **Brillo:** con un LED encendido a la vez, el duty sería 1/180 y el promedio ~0,01 mA a 1,8 mA de pico, muy por debajo de los ~0,09 mA actuales.
- **Conclusión preliminar:** mantener el multiplexado directo de 20 slots. El ahorro de componentes no se materializa y el coste de código, refresco y brillo es peor. La decisión final se confirmará con una maqueta.

### 12.4 Otras mejoras posibles

- Guardar el marcador máximo en la RAM no volátil no es posible sin hardware externo; el 8748 no tiene EEPROM de datos.
- Añadir pausa requeriría un quinto botón o una combinación; hoy no hay GPIO libre.
- Si se quiere auto-repeat lateral, debe implementarse en firmware y comprobar que sigue cabiendo en las páginas 1/2, que están casi llenas.

---

## 13. Conclusión

El tablero de **10×18 es posible en un 8748**, y la v1 lo demuestra con un firmware completo:

- **RAM:** 64 B exactos. Tablero de 23 B en plano de bits dividido, superposición de 3 filas × 2 B en `0x10–0x15`, `TMP4`/`TMP5` en `0x16–0x17`, estado en registros y 9 B de variables. Pila limitada a 4 niveles; `maxSP=4` medido y cero corrupciones.
- **EPROM:** **999 B de 1024**, máximo `0x3FC`, checksum `0x43`, 25 B libres fragmentados (14/7/1/3 por página). Es el límite real del proyecto: no hay espacio para features nuevas sin sustituir código.
- **Juego:** cuatro piezas 3×3 (L, I, +, cuadrado), cuatro rotaciones por tabla, colisiones en dos planos, borrado de 1–4 líneas, marcador `+1` por línea saturado en `FF`, gravedad de 24 frames, bajada manual, game over en `0x3D4` y reinicio por reset con semilla variable.
- **Entrada:** cuatro botones de flanco con filtro de muestra estable; sin auto-repeat. La I vertical usa la columna izquierda de su caja y alcanza las columnas 0 y 9.
- **Display:** 24 pines de puerto (P1, BUS y P2) y **74ACT154 + 2×74ACT541 = 3 integrados, 0 transistores**. Refresco medido de **62,39 Hz**; ISR de **161 B**, **105,4 ciclos de media** y **132 en el peor caso** (32,9–41,3 % del CPU).
- **Emulador:** un único HTML offline con núcleo MCS-48, ensamblador, matriz 10×18, displays, botones, visor del plano de bits, analizador lógico, CPU/RAM/EPROM, desensamblador y exportación BIN/HEX. Carga el firmware completo por defecto y conserva la ROM de prueba.
- **Pruebas:** piezas y rotaciones, colisiones, columnas 8/9 y fila 17, borrado de 1–4 líneas, game over, reset, saturación `FF`, randomizer de 200 piezas sin repeticiones consecutivas y regresión específica de la I vertical.

Queda pendiente la validación física: programador de 8748, disponibilidad de los 74ACT en DIP, brillo real a 1,2 kΩ y comportamiento del multiplexado en protoboard. El firmware y el emulador ya están cerrados; el siguiente paso es montar el prototipo, no seguir ampliando el código.

