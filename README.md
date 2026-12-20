# Tooltips

Machine tooltips for Zenith, the 3D view for Factorio: a small card by the cursor and a fuller
machine side panel, each part of which you can switch on or off. Needs Zenith's add-on API 1.98
(Zenith 0.3.3).

Nothing it does changes the game: it only changes what Zenith shows when you point at a machine.

## What it does

- **Cursor card.** Point at a machine and a card by the pointer shows, depending on the machine,
  what it holds or makes, its ingredients or inputs, its speed, a bar for the craft, fuel, charge,
  temperature or output, and its status.
- **Fluids.** A compact card for pipes and tanks: the fluid, how much there is and the capacity.
  The fluid's temperature is off unless you switch it on.
- **Machine side panel.** Production rates above the stored amounts, modules and beacons, turret
  figures, logistics, energy, health and more, each section on its own switch.
- **Every building.** Factorio 2.1 and Space Age: assemblers, furnaces, rocket silos, mining drills,
  pumpjacks, labs, boilers, generators, reactors, solar panels, accumulators, beacons, roboports,
  turrets, pumps, inserters, combinators, loaders, chests, electric poles, train stops, signals,
  vehicles, walls, lamps, ghosts and the Space Age buildings.
- **Belts.** A tooltip for transport belts, undergrounds and splitters, off unless you switch it on.

Turn the add-on off and Zenith's standard cursor and panel come back.

## Install

Zenith 0.3.3 and later carry Tooltips in their add-ons list: switch it on or off in **Add-ons**.

For another version, put `tooltips_<version>.zip` (from this repository's releases) or this folder
in Zenith's add-ons folder and switch Tooltips on in **Add-ons**. Zenith reads the zip as it is.

## Settings

In **Settings -> Add-ons -> Tooltips**; changes are saved as you make them.

- **Cursor:** tooltip size (75 to 150%) and distance from the pointer.
- **Machine cursor:** show the machine card, ingredient and input icons, input amounts, output
  amounts, speed, progress bar, bar label, progress percentage.
- **Fluids:** compact fluid card, fluid capacity, fluid temperature (off by default).
- **Buildings:** the expanded cards for buildings other than machines, and the transport belt
  tooltip (off by default).
- **Machine side panel:** use the detailed panel, mod names, machine status, speed, production
  rates, quality, pollution, products and kills, inventory, last user, health, energy.

Zenith's `--entity-tooltip=legacy` keeps Zenith's own side panel, and `--fluid-cursor-label=styled`
keeps Zenith's own fluid cursor label.

## Changes

See [CHANGELOG.md](CHANGELOG.md).

## Licence

GPL-3.0, as Zenith and its other add-ons. Icons and pictures come from your own Factorio install
while you play; the add-on carries none of the game's files.

## Running in development

```bash
godot --path client -- --addons=<path to this add-on's folder>
```

`python make_zip.py` packs `dist/tooltips_<version>.zip`.
