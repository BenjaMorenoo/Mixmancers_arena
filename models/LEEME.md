# Modelos básicos de Mixmancers

1 unidad de Blender = 1 stud. Hechos para importarse con **Scale Unit: Stud** (valor por defecto). Los de la primera tabla ya están subidos a Roblox e importados en Studio con `tools/setup_models.luau`, que tiene los números de cada uno.

| Archivo (`fbx/`) | Triángulos | Máximo | Medidas en studs (ancho × fondo × alto) |
| --- | --- | --- | --- |
| varita_basica | 496 | 800 | 0,42 × 0,41 × 2,65 |
| sombrero_mago | 630 | 1.500 | 3,36 × 3,31 × 2,31 |
| capa_corta | 944 | 2.000 | 2,56 × 0,98 × 2,51 |
| lanza_hielo | 94 | 300 | 0,81 × 4,50 × 0,81 |
| escudo_arcano | 380 | 500 | 8 × 4 × 8 |
| muro_8 / muro_16 | 226 / 394 | 500 | 8 × 2 × 8 / 16 × 2 × 8 |
| piso_8 / piso_16 | 58 / 194 | 500 | 8 × 8 × 1 / 16 × 16 × 1 |
| escalera_8 / escalera_16 | 374 / 470 | 500 | 8 × 8 × 8 / 16 × 8 × 8 |
| columna_entera / columna_rota | 464 / 344 | 1.000 | 5 × 5 × 16 / 5 × 5 × 9,8 |
| arco_entero / arco_roto | 668 / 592 | 1.000 | 16 × 3 × 15,8 / 16 × 4 × 15,4 |
| estante_entero / estante_roto | 676 / 468 | 1.500 | 8 × 2,6 × 10 / 8 × 4,4 × 9,3 |
| libros_pila / libro_atril | 234 / 274 | 1.500 | 4,7 × 4,2 × 4,4 / 3,9 × 2,9 × 4,4 |
| telescopio_entero / telescopio_caido | 638 / 644 | 1.500 | 5,3 × 8,4 × 9,9 / 10,3 × 10,1 × 3,1 |
| cristal_chico / mediano / grande | 54 / 90 / 144 | 300 | alto 2,6 / 4,6 / 8 |
| rastro_fuego_suelo / rastro_fuego_llamas | 240 / 1.848 | 600 / 2.200 | 10,7 × 11,5 × 0,3 / 11 × 11,1 × 3,6 |
| rastro_hielo | 615 | 1.500 | 11,5 × 10,2 × 1,7 |
| nube_vapor / nube_volutas | 5.600 / 2.699 | 6.000 / 3.000 | 26,5 × 26,4 × 16,5 / 30 × 30,1 × 3,9 |

## Cosméticos e islas (subidos y en Studio)

| Archivo (`fbx/`) | Triángulos | Máximo | Medidas en studs (ancho × fondo × alto) | `Tip` desde el centro |
| --- | --- | --- | --- | --- |
| varita_luna | 570 | 1.500 | 0,71 × 0,34 × 2,65 | (0, 1.325, -0.051) |
| varita_brasa | 642 | 1.500 | 0,65 × 0,67 × 2,65 | (0.002, 1.325, 0.029) |
| varita_raiz | 680 | 1.500 | 1,03 × 0,82 × 2,65 | (0.010, 1.325, 0.072) |
| varita_astrolabio | 732 | 1.500 | 0,72 × 0,69 × 2,63 | (-0.014, 1.315, 0.009) |
| sombrero_bosque | 851 | 1.500 | 3,60 × 3,55 × 2,06 | |
| sombrero_astral | 970 | 1.500 | 3,20 × 3,15 × 2,62 | |
| capa_bosque | 913 | 2.000 | 2,56 × 1,12 × 2,34 | |
| capa_astral | 1.328 | 2.000 | 2,68 × 0,98 × 2,60 | |
| isla_chica | 1.665 | 4.000 | 35 × 35 × 29 | |
| isla_mediana | 3.177 | 4.000 | 58 × 56 × 45 | |
| isla_grande | 3.917 | 4.000 | 80 × 82 × 57 | |

La punta de las cuatro varitas está en el mismo lugar que la básica respecto al mango; el `Tip` cambia porque se mide desde el centro de cada malla, con los ejes que ya usa `setup_models.luau`. Sombreros y capas usan el mismo origen que los básicos. En las islas, el origen es el centro de la superficie con pasto, y las rocas sueltas son parte de la misma malla.

Números en Roblox. `tools/setup_models.luau` y `tools/setup_art.luau` ya los incluyen.

| Pieza | Número | Nombre en `ReplicatedStorage/Assets` |
| --- | --- | --- |
| varita_luna | 113111042790556 | WandMoon |
| varita_brasa | 118145715940779 | WandEmber |
| varita_raiz | 73178223553954 | WandRoot |
| varita_astrolabio | 74814336798659 | WandAstrolabe |
| sombrero_bosque | 112500085494396 | HatForest |
| sombrero_astral | 99809295631777 | HatAstral |
| capa_bosque | 91183024233285 | CapeForest |
| capa_astral | 108892463880298 | CapeAstral |

| Pieza de arena (`ServerStorage/ArenaPieces`) | Número | Lugar en la arena, giro en radianes |
| --- | --- | --- |
| isla_chica | 127218891492525 | (-205, 16, 95), 4.1 |
| isla_mediana | 114847279371905 | (235, 4, -70), 2.2 |
| isla_grande | 97132862218013 | (-60, -14, -255), 0.6 |
| columna_rota (corregida) | 117139412978696 | donde estaba |
| arco_roto (corregido) | 125320157503941 | donde estaba |
| estante_roto (corregido) | 116074079295602 | donde estaba |

Las capas usan el mismo `Offset` que la básica. Los tres sombreros, también el básico, van en `(0, -0.05, -0.12)`, para que el pelo no los atraviese por delante.

## Hechizos de la etapa 5

| Archivo (`fbx/`) | Triángulos | Máximo | Medidas en studs (ancho × fondo × alto) | Origen |
| --- | --- | --- | --- | --- |
| rayo | 136 | 500 | 2,9 × 7 × 1,5 | centro; la punta es el frente |
| rastro_rayo | 383 | 500 | radio 5,9 × 2,2 | punto del impacto |
| rafaga | 288 | 500 | 2,9 × 3,9 × 3 | centro; gira sobre su eje de vuelo |
| rastro_rafaga | 360 | 500 | radio 6 × 2,4 | punto del impacto |
| muro_piedra | 494 | 500 | 12 × 3,5 × 9,4 | centro del muro, a 4 studs del piso |
| muro_piedra_agrietado | 580 | 600 | 12 × 3,7 × 9,4 | igual que el entero |
| impulso_astral | 352 | 500 | radio 3,5 × 5,7 | piso, entre los pies |

| Pieza | Número | Nombre en `ReplicatedStorage/Assets` |
| --- | --- | --- |
| rayo | 80158845600667 | Lightning |
| rastro_rayo | 135664811607501 | LightningTrail |
| rafaga | 126075987109208 | Gust |
| rastro_rafaga | 130600258340684 | GustTrail |
| muro_piedra | 128468021966688 | StoneWall |
| muro_piedra_agrietado | 105450776256193 | StoneWallCracked |
| impulso_astral | 114411217167986 | AstralLeap |

- **Muro:** calza con las cinco piedras de `WallService` (12 × 8 × 2, con sus anchos y altos) y baja 1,5 studs bajo el piso. Los escombros sobresalen hasta 0,9 studs por lado y no chocan: el modelo es solo visual y las piedras invisibles dan la colisión. No hay que ajustarlo a 12 × 8 × 2, porque se deformaría. El agrietado pasa de 500 triángulos por las grietas de ambas caras. Las puntas gastadas dejan libre parte de la esquina superior, donde el bloque que choca sigue existiendo.
- **Formas, para no depender del color:** rayo, vetas quebradas que se ramifican; ráfaga, brazos curvos en espiral; hielo, placa con púas; fuego, placas con llamas.
- **En Studio:** llevan la textura `paleta_hechizos_256`. Con Neon se ven casi igual, así que usan SmoothPlastic; el brillo viene de las luces y chispas del código.
- `rastro_rafaga` e `impulso_astral` giran sobre su eje vertical, y el impulso crece hacia arriba (`ComboEffects` y `EffectsController`).

## Al importar

- **Frente:** llegan a Studio mirando a +Z. `setup_models.luau` lo corrige con el pivote, así que conviene colocarlas con `PivotTo`.
- **Attachment `Tip` de la varita:** `(-0.058, 1.325, -0.030)` desde el centro de la malla.
- **Origen:** mango en la varita, base en la arena, centro del ala en el sombrero, nuca en la capa, centro del jugador en el escudo, centro en la lanza.
- **Escudo:** necesita *DoubleSided* y algo de transparencia (0,1) para que se vea el alfa de la textura. La SurfaceAppearance importada no carga bien.
- **Lanza y cristales:** sin textura; elegir color y material Neon o Glass en Studio.
- **Rastros y nube:** el origen es el punto del impacto; en la nube, 2 studs más arriba. La nube es opaca hasta 0,9 de sus 12 de radio y no debe bajar de 0,88, porque el juego cuenta con que tape la vista. Usa Plaster para no brillar como plástico.
- **Colisión:** Box en muros y pisos, Default en arcos, sin colisión en cosméticos. Para las escaleras conviene una rampa invisible.

## Rehacer

`crear_modelos.py` genera las mallas y texturas, `crear_efectos.py` las de los rastros y el vapor, `crear_cosmeticos_islas.py` las de los cosméticos y las islas, `crear_hechizos.py` las de los hechizos de la etapa 5, `revisar_exportar.py` revisa y exporta, `crear_vistas.py`, `crear_vistas_2.py` y `crear_vistas_3.py` hacen las imágenes. Se ejecutan dentro de Blender.
