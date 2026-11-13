# Zyra Rental

Recurso para FiveM (GTA V) que añade puntos de alquiler de vehículos y barcos. Cada punto tiene un NPC, un blip opcional y una interfaz NUI propia con categorías, búsqueda, temporizador de alquiler y opción de anulación con reembolso.

Versión: 2.0.0 · Autor: Zyra Development

## Características

- Puntos de alquiler configurables en `config.lua` (NPC, coordenadas, puntos de spawn, blip, vehículos y precios).
- Alquiler de vehículos terrestres y de barcos.
- Interfaz NUI propia (`Config.MenuType = "nui"`) o menú de `ox_lib` (`Config.MenuType = "ox_lib"`).
- Categorías de vehículos y búsqueda por nombre en la interfaz.
- Temporizador de alquiler en pantalla con duración configurable (`Config.RentalDuration`).
- Anulación del alquiler con la tecla E cerca de un punto de alquiler, o con el comando `/cancelrent`, con reembolso opcional (`Config.RefundOnCancel`).
- Tipos de interacción: TextUI de `ox_lib`, indicador 3D propio (`interact`), `ox_target` y `qb-target`.
- Sistemas de combustible: LegacyFuel, cdn-fuel, ox_fuel o lc_fuel (`Config.FuelSystem`).
- Entrega de llaves para QBCore/QBOX mediante `vehiclekeys:client:SetOwner` (`Config.GiveKeys`).
- Notificaciones configurables (`zyra`, `zyra_notify`, `ox_lib`, `qb`, `esx` o `custom`).

## Tecnologías

- Lua (client y server scripts de FiveM, `fx_version 'cerulean'`, `game 'gta5'`).
- NUI en HTML, CSS y JavaScript con jQuery 3.6.0 incluido localmente en `nui/zyra/jquery.min.js`.
- Iconos de Font Awesome 6.5.0 cargados desde cdnjs en `nui/ui.html`.
- Fuente `Evogria` incluida en `nui/zyra/`.

## Requisitos

- Servidor FiveM con artifacts actualizados.
- Uno de los frameworks soportados: `es_extended` (ESX), `qb-core` (QBCore), `qbox-core` (QBOX), `ox_core`, `vrp`, o modo standalone.
- `ox_lib`: el manifiesto incluye `shared_script '@ox_lib/init.lua'`, por lo que debe estar instalado y arrancado antes que este recurso, aunque el README original lo presentaba como opcional. Ver la sección Estado.
- Según la configuración:
  - `ox_target` o `qb-target`, si se usa `Config.InteractionType` con esos valores.
  - Sistema de combustible elegido en `Config.FuelSystem`, si no se usa `"none"`.
  - `qb-vehiclekeys` (o equivalente), si `Config.GiveKeys` está activo en QBCore/QBOX.
  - `zyra_notify`, si `Config.Notification` es `"zyra"` o `"zyra_notify"`.

## Instalación

1. Copia la carpeta `zyra-rental` en el directorio de recursos del servidor (por ejemplo `resources/[scripts]/zyra-rental`).
2. Revisa `config.lua` y ajusta framework, notificaciones, tipo de interacción, combustible, puntos de alquiler y vehículos (ver Configuración).
3. Añade a `server.cfg`, después de las dependencias:

```cfg
ensure ox_lib
ensure zyra-rental
```

   Añade también los recursos del framework y de interacción que uses (`qb-core`, `es_extended`, `ox_target`, etc.) antes de `ensure zyra-rental`.
4. Reinicia el servidor o ejecuta `refresh` y `ensure zyra-rental` en la consola.

No requiere SQL: el recurso no crea tablas ni modifica la base de datos. Los cobros y reembolsos se hacen a través de la API del framework detectado.

## Configuración

Todas las opciones están en `config.lua`:

| Opción | Descripción |
|---|---|
| `Config.Framework` | `"auto"`, `"esx"`, `"qb"`, `"qbox"`, `"ox"`, `"vrp"` o `"standalone"`. |
| `Config.MenuType` | `"nui"` o `"ox_lib"`. |
| `Config.Notification` | `"zyra"`, `"zyra_notify"`, `"ox_lib"`, `"qb"`, `"esx"` o `"custom"`. En `"custom"` se llama a `Config.CustomNotification`. |
| `Config.InteractionType` | `"textui"`, `"interact"`, `"ox_target"` o `"qb-target"`. |
| `Config.FuelSystem` | Sistema de combustible a usar (ver comentario en el archivo). |
| `Config.GiveKeys` | Entrega de llaves en QBCore/QBOX. |
| `Config.RentalDuration` | Duración del alquiler en segundos (por defecto 300). |
| `Config.RefundOnCancel` | Reembolsa el importe al anular el alquiler. |
| `Config.CancelDistance` | Distancia máxima a un punto de alquiler para anular (por defecto 15.0). |
| `Config.Rentals` | Lista de puntos de alquiler: `id`, `name`, `npcModel`, `npcCoords`, `spawnCoords`, `blip` y `categories` con `vehicles` (`name`, `brand`, `model`, `price`, `image`). |

Las imágenes de los vehículos se leen desde `nui/images/vehicles/` y los barcos desde `nui/images/boats/`. Las rutas de `image` en `config.lua` deben apuntar a un archivo existente.

## Uso

Comandos:

- `/cancelrent`: anula el alquiler activo y retira el vehículo. Ambos comandos ejecutan la misma función.
- `/rent`: ejecuta la misma función que `/cancelrent` (anula el alquiler activo). No abre el menú de alquiler.

Interacción:

- En el NPC del punto de alquiler, con `Config.InteractionType` configurado, se abre el menú de alquiler (tecla E, código de control 38).
- Dentro de la distancia `Config.CancelDistance` de un punto de alquiler, pulsar E anula el alquiler activo.
- En la interfaz NUI se puede elegir categoría, buscar vehículo y pulsar el botón de alquiler.

Eventos de red usados (para integración con otros recursos):

- `zyra-rentals:server:processRent` (cliente a servidor): solicita el alquiler y el cobro.
- `zyra-rentals:server:cancelRent` (cliente a servidor): solicita el reembolso al anular.
- `zyra-rentals:client:spawnVehicle` (servidor a cliente): genera el vehículo tras el cobro.
- `zyra-rentals:client:notify` (servidor a cliente): notificación genérica.

Este recurso no expone exports propios.

## Estructura

```
zyra-rental/
├── fxmanifest.lua        Manifiesto del recurso
├── config.lua            Configuración del usuario
├── locales.lua           Traducciones (no cargado por el manifiesto, ver Estado)
├── client/client.lua     Lógica cliente: NPCs, blips, interacción, HUD, spawn
├── server/server.lua     Cobro, reembolso y notificaciones en servidor
├── nui/
│   ├── ui.html           Interfaz NUI
│   ├── ui.css            Estilos
│   ├── ui.js             Lógica de la interfaz
│   ├── zyra/             jQuery 3.6.0, fuente Evogria y font.css
│   └── images/           Imágenes de vehículos y barcos
└── .vscode/settings.json Ajustes de editor (excluido de git)
```

## Estado

Verificado en el código, no probado en servidor:

- La instalación y el funcionamiento no se han probado en un servidor FiveM. No hay entorno de ejecución disponible para esta revisión.
- `locales.lua` no aparece en `client_scripts` ni en `server_scripts` de `fxmanifest.lua`, así que `Locales` y `_L` no se cargan. Además, `Config.Locale` no está definido en `config.lua`. Las traducciones no están operativas: los textos son los de la interfaz y del cliente, tal como están escritos.
- `fxmanifest.lua` incluye `shared_script '@ox_lib/init.lua'`: ox_lib es una dependencia obligatoria del manifiesto, aunque el uso de funciones de ox_lib esté condicionado a la configuración.
- En `server/server.lua`, el importe del alquiler (`price`) y el del reembolso (`cancelRent`) llegan desde el cliente y no se contrastan con `Config.Rentals`. Un cliente modificado podría alquilar por menos de lo configurado o pedir reembolsos de importe arbitrario mientras `Config.RefundOnCancel` esté activo. Pendiente de revisión.
- Con `Config.Framework = "standalone"` (o si no se detecta framework) el alquiler es gratuito: `hasMoney` se fija a `true` sin cobro.
- La detección de framework y la obtención del objeto del framework está duplicada en `client/client.lua` y `server/server.lua`.
- El comando `/rent` no abre el menú de alquiler; ejecuta la anulación, igual que `/cancelrent`.
- La interfaz carga Font Awesome desde cdnjs. Sin acceso a ese CDN los iconos no se mostrarán.
- Discord: `fxmanifest.lua` indica `https://discord.gg/EbxjF6zTZP` y el README original indicaba otra invitación (`UNsyp2UQ6v`). Pendiente de confirmar cuál es la correcta.

Pendiente:

- Confirmar la licencia del recurso. El propietario no la ha definido en el código ni en el manifiesto.
- Confirmar el enlace oficial de Discord (ver Estado).
- Confirmar si se quiere mantener `locales.lua` (cargarlo en el manifiesto y definir `Config.Locale`) o retirarlo.
- Capturas de pantalla: el README original las enlazaba desde un servidor externo que no está en el repositorio. Pendiente de añadir si se desean.

## Créditos y terceros

- jQuery v3.6.0, según el banner de `nui/zyra/jquery.min.js` (OpenJS Foundation, enlace de licencia `jquery.org/license`).
- Font Awesome 6.5.0, cargado desde cdnjs en `nui/ui.html`.
- Fuente Evogria incluida en `nui/zyra/`. Pendiente: confirmar su licencia de uso.

## Licencia

Pendiente: la licencia de este recurso no está definida por el propietario. Hasta que se defina, no se concede permiso de uso, copia o redistribución más allá de lo que permita la ley aplicable.
