# Lanzamiento

Lo que falta para publicar, en orden. Requisitos de Roblox revisados el 24 de diciembre de 2026.

## 1. Guardar

- [ ] En Studio: **File ⟩ Save to Roblox**. El lugar tiene cambios sin guardar de las etapas 5, 6 y 7.
- [x] Subir a GitHub los cambios de las etapas 5, 6 y 7: están en la rama `etapas-5-a-7`.

## 2. Preparar el juego sin abrirlo al público

- [ ] Confirmar el nombre (ver [El nombre](#el-nombre)) y cambiarlo en Roblox: hoy el lugar se llama "Magos de la mezcla".
- [ ] Subir el ícono y las miniaturas, y escribir la descripción y el género. Aún no existen.
- [ ] En [Creator Hub](https://create.roblox.com/dashboard/creations), entrar a **Configurations ⟩ Places ⟩ (lugar de inicio) ⟩ Access** y bajar el máximo de jugadores de 30 a **12**. La arena tiene 12 puntos de aparición. La ruta sale del foro de Roblox; el menú puede haber cambiado.
- [ ] En **Publish settings ⟩ Manage Audience ⟩ Manage access**, comprobar que solo esté activa la pestaña **Playtest**.

**Cuidado:** la primera pregunta de contenido en **File ⟩ Publish** termina con un botón que abre el juego a mayores de 16. No sigas por ahí hasta el paso 6.

## 3. Crear los passes

- [ ] Seguir `PASSES.md`. Son 15, y Roblox pide que el juego ya esté publicado, aunque siga privado.
- [ ] Copiar cada ID con cuidado y comprobar que el pass sea de este juego. Roblox ya no permite vender passes de otro juego, y en Studio una compra simulada no avisa de ese error.
- [ ] Con el juego privado, comprar un pass barato desde otra cuenta y ver que llegue el cosmético. Es la única forma de probar una compra real, y gasta Robux.

## 4. Prueba cerrada

- [ ] En Studio, **File ⟩ Invite early testers**: hasta 10 amigos de edad parecida. Roblox puede pedirte comprobar tu edad. Qué edades puedes invitar está en la [guía de publicación](https://create.roblox.com/docs/production/publishing/publish-games-and-places).
- [ ] Jugar varias rondas completas de 4 minutos, con al menos un celular de gama media.

Qué mirar:

| Qué | Cómo saber si está bien |
| --- | --- |
| Apuntar en celular | Aciertan sin pelear con la cámara |
| Rendimiento | 30 cuadros por segundo en el celular con 12 jugadores |
| Guardado | Al salir y volver siguen las monedas, los hechizos y las opciones |
| Movimiento | Nadie siente tirones hacia atrás |
| Diversión | Piden otra ronda |

### Ver los datos de cada hechizo

- **En el momento:** dentro del juego, F9 ⟩ **Log ⟩ Server**. Al terminar cada ronda aparece "Hechizos de la ronda (usos / aciertos / eliminaciones)".
- **Acumulado:** en Creator Hub, **Analytics ⟩ Explore**, eventos `SpellUses`, `SpellHits` y `SpellKills`, separados por el primer campo. Tardan hasta 24 horas y Studio no los envía.

Una caída al vacío cuenta para el último hechizo que golpeó a la víctima en los 5 segundos anteriores.

### Si alguien siente tirones

En el mismo registro busca "Movimiento corregido a". Si le pasa a alguien que juega limpio, sube `TravelReserve` (de lado) o `ClimbReserve` (hacia arriba) en `CombatConfig.Movement`.

## 5. Ajustar

- [ ] Cambiar los valores en `SpellConfig` según lo que muestren los datos, en Studio y en la carpeta.
- [ ] Decidir si los jugadores de prueba conservan su progreso. Para que todos empiecen de cero, cambiar `STORE_NAME` en `ProfileStore` antes de publicar. No cambiarlo después: todos perderían sus datos.

## 6. Publicar para mayores de 16

Es gratis. Roblox pide:

- [ ] Cuenta sin sanciones y con al menos 2 días.
- [ ] Comprobar tu edad, con la cámara o con un documento.
- [ ] Responder si hay contenido restringido para menores de 18. Mixmancers no tiene: la respuesta es **No**.

Luego, **File ⟩ Publish** y confirmar. Queda visible para usuarios de 16 o más con la edad comprobada.

## 7. Abrir a menores de 16

Este paso importa: buena parte del público de Roblox es menor de 16. Además de lo anterior:

- [ ] Verificar la cuenta: con la cámara si tienes menos de 18, con documento si tienes 18 o más.
- [ ] Activar la verificación en dos pasos.
- [ ] Tener Roblox Plus o Premium desde hace 2 meses seguidos, **o** pagar 1.000 Robux por el juego. El pago se devuelve si se cumplen las condiciones; no se devuelve si Roblox elimina el juego por romper sus normas.
- [ ] Completar todo el cuestionario de contenido en **Publish settings ⟩ Content ratings**. Hay que declarar violencia fantástica frecuente, sin sangre, y compras con Robux sin premios al azar. Para 9 a 15 años sirve hasta Moderate; para 5 a 8, hasta Mild.
- [ ] Pasar la evaluación: 100 partidas de jugadores distintos muy activos, de 16 o más, en 60 días. El avance se ve en **Manage Audience**.

Con la suscripción, tiene que seguir activa cada vez que publiques una actualización para todas las edades. El pago se hace una sola vez por juego.

## El nombre

Búsqueda del 24 de diciembre de 2026. Es una revisión inicial, no una opinión legal.

| Dónde | Resultado |
| --- | --- |
| Buscador de Roblox, "Mixmancers" | Ningún juego con ese nombre en la primera página |
| [TMview](https://www.tmdn.org/tmview/), "mixmancer" | Ninguna marca. Reúne registros de la Unión Europea, Estados Unidos y muchos otros países |
| Web | [*Mixmancer*](https://www.kickstarter.com/projects/511329223/mixmancer), un cómic de 2015 sobre un DJ místico |
| Web | Un video menciona un juego de navegador llamado *Mixmancer*, en Playgama. No encontré su página |

El nombre está libre en Roblox y en los registros consultados, pero no es único: "Mixmancer", en singular, ya se usó en un cómic. Recomiendo mantenerlo para la prueba cerrada. Antes de invertir en publicidad o registrarlo, busca también en el registro de marcas de tu país o consulta a un abogado. Las alternativas del GDD, Elemix Arena y Runas Rotas, no están revisadas.

## Qué se probó

Con 2 y 3 jugadores simulados, datos simulados y rondas cortas:

- Rondas completas, monedas, podio, compra de un hechizo, compra simulada de un pass, salir y volver a entrar.
- Movimiento normal con red 4G, 3G y cortes de 1,3 segundos: ninguna corrección injusta.
- Trampas: correr a 60, teletransportarse y flotar. Se corrigen sin expulsar.
- Podio en pantalla de celular: ya no tapa el marcador.

Sin probar: personas reales, un celular real, 12 jugadores a la vez, compras reales y los eventos en Creator Hub.

## Más adelante

El control de movimiento limita velocidad, altura y vuelo, pero no detecta a quien atraviesa paredes. Un teletransporte puede ganar hasta unos 30 studs antes de la corrección. Roblox recomienda [Server Authority](https://create.roblox.com/docs/projects/server-authority), que lo resuelve de raíz, pero obliga a rehacer el movimiento y los hechizos. Conviene evaluarlo si aparecen tramposos.

Fuentes: [publicar juegos](https://create.roblox.com/docs/production/publishing/publish-games-and-places), [Kids y Select](https://create.roblox.com/docs/production/publishing/kids-and-select), [clasificación de contenido](https://create.roblox.com/docs/production/promotion/content-ratings), [passes](https://create.roblox.com/docs/production/monetization/passes), [eventos propios](https://create.roblox.com/docs/production/analytics/custom-events) y [máximo de jugadores (foro)](https://devforum.roblox.com/t/cant-change-the-max-amount-of-players/2482458).
