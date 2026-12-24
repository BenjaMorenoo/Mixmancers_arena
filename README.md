# Mixmancers_arena

Arena PvP de magos para Roblox. Etapa actual: 7 (prueba cerrada y publicación). Los pasos que faltan están en `LANZAMIENTO.md`.

- `src/`: scripts, en la misma estructura que en Roblox Studio. `.server.luau` es un Script, `.client.luau` un LocalScript y `.luau` un ModuleScript.
- `tools/setup_place.luau`: crea en un lugar vacío los remotos, los controles, la interfaz, el lobby y la arena de bloques grises. Se pega en la barra de comandos de Studio.
- `tools/setup_models.luau` y `tools/setup_art.luau`: se pegan después, en ese orden. El primero trae los 47 modelos ya subidos a Roblox; el segundo los pone sobre los bloques y crea la noche.
- `models/`: los modelos de Blender.
- `PASSES.md`: los passes que hay que crear en Roblox para vender los cosméticos, con precio y pasos.

Los valores para balancear están en `src/ReplicatedStorage/Config`. Ahí también se eligen los sonidos, en `SoundConfig`.

Para que el guardado funcione al probar en Studio hay que activar "Habilitar el acceso de Studio a los servicios de API" en la seguridad del juego. Esas pruebas escriben en los datos reales del juego. Las monedas se ajustan en `ProgressConfig` y los precios en `SpellConfig`.

Los cosméticos, sus precios y los números de los passes están en `CosmeticConfig`. Lo comprado no se guarda en los datos del jugador: se le pregunta a Roblox cada vez que aparece. Sí se guarda lo ganado por logro y lo que lleva puesto. `ShopService.grant` y `ShopService.setWorn` entregan y ponen un cosmético desde el servidor sin comprarlo.

El dueño del juego tiene un menú privado (tecla P o botón "Mi menú") para darse monedas y ponerse cualquier cosmético; también funciona con el juego publicado. `OwnerService` lo entrega solo a la cuenta dueña del lugar (`game.CreatorId`) y comprueba cada pedido. Si el juego pasa a un grupo, el menú deja de aparecer. Los cosméticos quedan prestados mientras se llevan puestos, en el campo `Lent` de los datos, aparte de los ganados (`Cosmetics`) y de los passes. Los topes de monedas están al inicio de `OwnerService`.

El servidor corrige los movimientos imposibles sin expulsar a nadie (`MovementService`); sus límites están en `CombatConfig.Movement`. `StatsService` cuenta usos, aciertos y eliminaciones de cada hechizo, y los escribe en el registro del servidor al terminar cada ronda.

Los archivos y Studio no se sincronizan solos: un cambio en uno hay que copiarlo al otro.
