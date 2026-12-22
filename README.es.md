[English](README.md) · **Español**

# QueueCountdown

Cuando salta una cola de campo de batalla, arena o mazmorra, QueueCountdown te enseña cuánto tiempo te queda para entrar. Además esconde el botón de abandonar la cola, para que no lo pulses sin querer.

**Para World of Warcraft 3.3.5a (Wrath of the Lich King, compilación 12340).** No está hecho para Retail ni para los clientes Classic.

[![Latest release](https://img.shields.io/github/v/release/zxxdev/QueueCountdown)](https://github.com/zxxdev/QueueCountdown/releases/latest)
[![License: PolyForm Strict 1.0.0](https://img.shields.io/badge/license-PolyForm%20Strict%201.0.0-blue)](LICENSE)

## Qué hace

- **Una barra de cuenta atrás** en la parte de abajo de la ventana de la cola. Se pone roja en los últimos 15 segundos, y el tiempo que queda aparece también escrito justo debajo de la ventana.
- **Los segundos en el botón de entrar**: `Enter Battle (37)`, `Enter Dungeon (12)`.
- **Sin contadores duplicados.** Si KPack o Leatrix Plus también ponen un contador en la ventana, el suyo se esconde mientras se ve este.

Puedes seguir abandonando la cola como siempre: con clic derecho en el icono de la cola del minimapa.

## Instalación

1. Descarga **QueueCountdown-&lt;version&gt;.zip** de la [última versión publicada](https://github.com/zxxdev/QueueCountdown/releases/latest) (no los ficheros "Source code").
2. Descomprímelo en la carpeta `Interface\AddOns` de tu carpeta de WoW. Te tiene que quedar `Interface\AddOns\QueueCountdown`.
3. Reinicia el juego. Al actualizar, basta con `/reload`.

No hay nada que configurar.

## Conviene saber

- El juego no dice cuánto dura una invitación a mazmorra, así que la barra cuenta los 40 segundos habituales. Algunos servidores dan unos segundos más, de modo que quizá puedas entrar aún después de que la barra llegue a cero.
- Si haces `/reload` con una invitación a mazmorra abierta, esa se queda sin barra. La siguiente ya la tendrá.

## ¿Problemas?

¿Has encontrado un fallo? Cuéntanoslo en las [incidencias](https://github.com/zxxdev/QueueCountdown/issues).

## Licencia

Copyright (c) 2026 zxxdev. [PolyForm Strict License 1.0.0](LICENSE): puedes descargar QueueCountdown y usarlo para jugar. Para modificarlo, compartirlo o publicarlo en otro sitio hace falta permiso antes: pídelo en las [incidencias](https://github.com/zxxdev/QueueCountdown/issues).
