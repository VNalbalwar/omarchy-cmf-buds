# CMF Buds Control

The Nothing X settings you reach for, in the Omarchy bar. Built for **CMF Buds 2 Plus**.

<img src="preview.png" alt="The CMF Buds Control panel" width="373">

- Battery for each bud, and the case when the buds report it
- Noise control: off, transparency, noise cancelling (low, mid, high, adaptive)
- Equalizer presets: Dirac Opteo, Pop, Rock, Classical, Electronic, Vocals, Custom
- Ultra bass (off, 1–5), spatial audio, low lag mode, in-ear detection
- Find my buds (two clicks, stops by itself after 8 seconds)

Right click the bar icon to flip between transparency and noise cancelling.
The icon only shows while the earbuds are connected.

## Install

```sh
omarchy plugin add https://github.com/VNalbalwar/omarchy-cmf-buds.git --enable
```

Pair and connect the earbuds over Bluetooth as usual. There is no setup step:
no packages, no build, no system service, nothing written outside the plugin
folder.

Update with `omarchy plugin update io.github.vnalbalwar.cmf-buds`, remove with
`omarchy plugin remove io.github.vnalbalwar.cmf-buds`.

## Supported devices

| Model | Status |
|---|---|
| CMF Buds 2 Plus (firmware 1.0.1.54) | Every setting written and read back, except Find my buds |
| Other Nothing and CMF earbuds | Untested. The protocol is shared, but preset names and bass levels differ between models |

A control appears only when the earbuds answer the question behind it.
If you try another model, please
[open an issue](https://github.com/VNalbalwar/omarchy-cmf-buds/issues).

Not yet covered: tap and hold gestures, the custom equalizer curve, firmware updates.

## How it works

`Service.qml` watches BlueZ for a connected device named like a CMF or Nothing
product and runs `buds.py` (Python standard library only) as your user. The
script holds one RFCOMM connection to the earbuds and exchanges JSON lines with
the shell. It makes no network connections and stores nothing.

The earbuds accept one control connection at a time, so disable other Nothing
plugins or tools (`earctl`, ear-web) while this one is enabled.

```sh
python3 -m unittest discover -s tests          # protocol tests, no hardware
python3 buds.py AA:BB:CC:DD:EE:FF              # talk to your earbuds by hand
```

## Credits

The protocol was worked out by others. This plugin is an independent
implementation informed by [ear-web](https://github.com/radiance-project/ear-web),
[earctl](https://github.com/DaanHessen/earctl) and
[omarchy-nothing-buds](https://github.com/SaiAungMinKhant/omarchy-nothing-buds).

MIT licensed. Not affiliated with or endorsed by Nothing Technology Limited;
"Nothing", "CMF" and product names are their trademarks.
