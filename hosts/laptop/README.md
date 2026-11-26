# laptop

## Applying changes

```bash
# Build only (check for errors)
sudo nixos-rebuild build --flake .#laptop

# Activate temporarily (reverts on reboot)
sudo nixos-rebuild test --flake .#laptop

# Activate and set as boot default
sudo nixos-rebuild switch --flake .#laptop
```

## Known issues

### Reloading Sway temporarily resets display scaling

A Sway reload resets outputs to the settings in the Sway config, which leave
scale and position automatic. In the laptop and Dell monitor setup, this resets
the Dell to scale 1.0 and makes applications appear very small. Reloads happen
on Mod+Shift+c and whenever a switch changes the Sway config, because Home
Manager runs `swaymsg reload` to apply it.

Kanshi keeps running through a reload and only reapplies its profile when
outputs are plugged in or removed. The Sway config therefore runs
`kanshictl reload` on every reload, which restores the profile straight away.

Some applications may not recover cleanly from the brief scale change. If the
layout is still wrong after a reload, restart Kanshi:

```bash
systemctl --user restart kanshi
```

Verify the active layout with:

```bash
swaymsg -t get_outputs | jq '.[] | {name, scale, rect}'
```

If an application remains incorrectly scaled after the output settings have
been restored, restart the application or log out of Sway and back in.
