# Mixmancers_arena

Arena PvP de magos para Roblox. Etapa actual: 4 (modelos, animaciones, efectos y sonido).

- `src/`: scripts, en la misma estructura que en Roblox Studio. `.server.luau` es un Script, `.client.luau` un LocalScript y `.luau` un ModuleScript.
- `tools/setup_place.luau`: crea en un lugar vacío los remotos, los controles, la interfaz, el lobby y la arena de bloques grises. Se pega en la barra de comandos de Studio.
- `tools/setup_models.luau` y `tools/setup_art.luau`: se pegan después, en ese orden. El primero trae los 29 modelos ya subidos a Roblox; el segundo los pone sobre los bloques y crea la noche.
- `models/`: los modelos de Blender.

Los valores para balancear están en `src/ReplicatedStorage/Config`. Ahí también se eligen los sonidos, en `SoundConfig`.

Los archivos y Studio no se sincronizan solos: un cambio en uno hay que copiarlo al otro.
