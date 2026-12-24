# Mixmancers_arena

Arena PvP de magos para Roblox. Etapa actual: 2 (los cuatro hechizos iniciales y el vapor).

- `src/`: scripts, en la misma estructura que en Roblox Studio. `.server.luau` es un Script, `.client.luau` un LocalScript y `.luau` un ModuleScript.
- `tools/setup_place.luau`: crea en un lugar vacío los remotos, los controles y la arena de bloques grises. Se pega en la barra de comandos de Studio.

Los valores para balancear están en `src/ReplicatedStorage/Config`.

Los archivos y Studio no se sincronizan solos: un cambio en uno hay que copiarlo al otro.
