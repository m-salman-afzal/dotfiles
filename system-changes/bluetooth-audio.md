# Bluetooth and audio

**BlueZ Experimental on** · manual

Why: it exposes the `PreferredBearer` device property. When the Galaxy Buds come up over LE only (no A2DP, no sound),
setting it to `bredr` makes them connect over Classic. Right now it is `last-used` and the Buds connect fine.
`main.conf.dpkg-old` is the pre-26.10 file.

```sh
# /etc/bluetooth/main.conf  [General]
Experimental = true
# if the Buds connect LE-only: bluetoothctl bearer 8C:A3:EC:AB:B3:38 bredr
# undo: comment Experimental, sudo systemctl restart bluetooth
```
