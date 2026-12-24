# UI

### one-menu-on-escape — One menu on Esc or Start, sorted by what the player wants
**Date:** 2026-12-24
**Status:** active
**Decision:** Wilderness has one menu, game_menu.gd, on Esc or the controller's Start button. Its pages are Play, Controls, Sound, Graphics, Sky + weather, Travel and Developer. Feature scripts still build their own controls; the menu moves them onto a page. Fights, weapons and vehicles wait while it is open. New options go on one of these pages, not in a new window or on a new key. Tests and comparisons go under Developer, and keys that disturb play stay off until switched on there. Player choices are remembered. Time and weather are not.
**Why:** Options had spread over five windows and several hidden keys. Some appeared twice, some did nothing because another system overrode them, and ordinary ones such as volume, sensitivity and Quit did not exist. The world editor and vehicle setup stay separate because the player works in them while looking at the scene.
