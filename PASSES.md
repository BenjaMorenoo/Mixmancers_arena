# Passes por crear

Son 15. El precio va en Robux y el nombre de la derecha es la línea que se rellena en `CosmeticConfig`.

| Pass | Precio | Línea en `CosmeticConfig` |
| --- | --- | --- |
| Conjunto del bosque | 299 | `SetForest` |
| Conjunto astral | 299 | `SetAstral` |
| Varita lunar | 99 | `WandMoon` |
| Varita de raíz | 99 | `WandRoot` |
| Varita astrolabio | 99 | `WandAstrolabe` |
| Sombrero del bosque | 99 | `HatForest` |
| Sombrero astral | 99 | `HatAstral` |
| Capa del bosque | 99 | `CapeForest` |
| Capa astral | 99 | `CapeAstral` |
| Estela rubí (color de hechizo) | 49 | `ColorRuby` |
| Estela zafiro (color de hechizo) | 49 | `ColorSapphire` |
| Luciérnagas (estela al caminar) | 79 | `TrailFireflies` |
| Polvo de estrellas (estela al caminar) | 79 | `TrailStardust` |
| Constelación (efecto de eliminación) | 149 | `KillConstellation` |
| Expediente volando (efecto de eliminación) | 149 | `KillPapers` |

- Conjunto del bosque: varita de raíz, sombrero, capa y luciérnagas.
- Conjunto astral: varita lunar, sombrero, capa y polvo de estrellas.

No crees passes para los tres que se ganan jugando: Varita de brasa (50 eliminaciones), Estela esmeralda (5 rondas ganadas) y Polvo de tiza (descubrir una mezcla).

## Pasos

1. El juego tiene que estar publicado en Roblox. Puede seguir privado.
2. En [Creations](https://create.roblox.com/dashboard/creations) elige el juego y entra a **Monetization ⟩ Passes**.
3. **Create pass**: sube un ícono (jpg, png o bmp de hasta 512 × 512, con lo importante dentro del círculo), escribe el nombre y la descripción, y confirma.
4. Abre el pass, entra a sus opciones de venta, ponlo a la venta y escribe el precio de la tabla.
5. En la lista de passes, **⋯** sobre el ícono y **Copy Asset ID**.
6. En Studio abre `ReplicatedStorage ⟩ Config ⟩ CosmeticConfig` y cambia el 0 de su línea por ese número. Repite el cambio en `src/ReplicatedStorage/Config/CosmeticConfig.luau`.
7. Vuelve a publicar el juego.

Mientras una línea tenga 0, ese artículo dice "Muy pronto": se puede probar en el maniquí, pero no comprar. Puedes crear los passes de a poco.

Pasos según la [guía de passes de Roblox](https://create.roblox.com/docs/production/monetization/passes), revisada el 24 de diciembre de 2026.
