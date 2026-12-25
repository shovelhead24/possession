# UI

### one-menu-on-escape — One menu on Esc or Start, sorted by what the player wants
**Date:** 2026-12-24
**Status:** active
**Decision:** Wilderness has one menu, game_menu.gd, on Esc or the controller's Start button. Its pages are Play, Controls, Sound, Graphics, Sky + weather, Travel and Developer. Feature scripts still build their own controls; the menu moves them onto a page. Fights, weapons and vehicles wait while it is open. New options go on one of these pages, not in a new window or on a new key. Tests and comparisons go under Developer, and keys that disturb play stay off until switched on there. Player choices are remembered. Time and weather are not.
**Why:** Options had spread over five windows and several hidden keys. Some appeared twice, some did nothing because another system overrode them, and ordinary ones such as volume, sensitivity and Quit did not exist. The world editor and vehicle setup stay separate because the player works in them while looking at the scene.

### nothing-dropped — An old control is repaired or brought back, never quietly dropped
**Date:** 2026-12-25
**Status:** active
**Decision:** When options are regrouped, every working control stays reachable and every broken or missing one is repaired or brought back. The player decides on any removal, one control at a time. Ordinary looks such as haze and clouds sit on Sky + weather, not under Developer. A control that another setting overrides says so and is greyed out. Sprint, patrol routes and pausing them, and steering a reptile or the T. rex are back in Wilderness.
**Why:** After the menus were merged the player could not find the haze controls and asked what else was missing. They then said: "i would prefer that we dropped nothing and rather fixed them. we can validate them together one by one if required".

### pick-then-adjust — A slider is picked first, then the menu makes way for it
**Date:** 2026-12-25
**Status:** active
**Decision:** Every slider in the Esc menu and in vehicle setup needs a click or Enter before it moves. The menu then fades and only that slider stays, along the bottom. Done, Enter or Esc brings the menu back. New sliders in either menu get this through slider_focus.gd.
**Why:** The player asked for it "so you have to select the slider first, then the menu fades leaving only the slider along the bottom, allowing me to see the screen as I adjust", as the default.
