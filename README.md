# Z-City

A Garry's Mod addon that changes character damage and controls, with its own weapon base and a dedicated gamemode.

> This is the Project: Resilience fork of [Z-City](https://github.com/uzelezz123/Z-City) by [uzelezz123](https://github.com/uzelezz123). All credit for the original work goes to them. For the original version, and to support its author, see the [upstream repository](https://github.com/uzelezz123/Z-City).

## What this fork changes

- Spectator halos. Dead and spectating players see a neutral outline around every living player and every player corpse, with the player's Steam name, in-game name (when different) and avatar. No role or team data is used, so the view does not reveal traitors or teams.
- Admin role view. While spectating, or while alive with `zb_halos_admin_alive` set to `1`, admins see role-coloured halos and labels with the player's role and, in Homicide, the main traitor, gunner, sub-role and profession. Role data is sent only to admins. Corpses keep the role the player had at death.
- `zb.GiveRole` now passes the role colour to the `ZB_GettingRole` hook, so admin halos use the role's colour. Players who were never given a role fall back to their team name and colour.

## Features

- Reworked character damage and controls.
- A custom weapon base.
- The `zcity` gamemode with these modes: Homicide, Homicide2, Deathmatch, Team Deathmatch, Counter-Strike, CO-OP, Crisis Response, NPC Defense, Gang Wars, Half-Life 2 Deathmatch, Riot, Superfighters 3D, Slug Arena, Pathowogen and Event.
- Bundled vehicles (Glide), fire (vFire) and animation (wiltOS Dynamic Base) systems. See [Credits](#credits).

## Installation

The Steam Workshop item [3657285193](https://steamcommunity.com/sharedfiles/filedetails/?id=3657285193) is the original upstream build. It does not include this fork's changes.

To install this fork on a server:

1. Clone the repository into your server's `addons` folder. Use a lowercase folder name.

   ```sh
   cd garrysmod/addons
   git clone https://github.com/Project-Marauth/Z-City.git z-city
   ```

2. Start the server with the `zcity` gamemode, for example with `+gamemode zcity`. The gamemode lists maps with the prefixes `hmcd_`, `md_`, `mu_`, `murder_`, `zc` and `zb`.

### Content

This repository holds code only. The `materials`, `models`, `sound` and other asset folders are excluded by `.gitignore`. The content comes from these Steam Workshop items:

- [3657897364](https://steamcommunity.com/sharedfiles/filedetails/?id=3657897364) (main content)
- [3257937532](https://steamcommunity.com/sharedfiles/filedetails/?id=3257937532)

When `hg_loadcontent` is `1` (the default), the server adds both items to the client download list with `resource.AddWorkshop`. The server also needs this content mounted, for example through a Workshop collection.

### Binary modules

- **8bit (server).** Compiled builds for Windows and Linux, 32-bit and 64-bit, are already in [`lua/bin`](lua/bin). The source is [uzelezz123/8bit_zcity](https://github.com/uzelezz123/8bit_zcity). The module is optional: the code only loads it when it is installed. On Linux, the server prints a reminder that the 32-bit glibc libraries may need updating if the module does not work.
- **Rich Presence (client, optional).** Players can install these to show their game status:
  - [Steam Rich Presence](https://github.com/YuRaNnNzZZ/gmcl_steamrichpresencer/releases/tag/2023.07.20)
  - [Discord Rich Presence](https://github.com/fluffy-servers/gmod-discord-rpc/releases/tag/1.2.1)

## Configuration

### Server

| Setting | Default | Description |
| :--- | :--- | :--- |
| `hg_loadcontent` | `1` | Adds the content Workshop items to the client download list. Needs a server restart to apply. |

### Database

On first start the server writes `data/zbattle/sql.json` with these defaults:

```json
{
	"dbmodule": "sqlite",
	"hostname": "your_MySQLServerAddres",
	"username": "your_username",
	"password": "your_password",
	"database": "your_db",
	"port": 3306
}
```

With `sqlite`, the other fields are not needed. To use MySQL, install the `mysqloo` binary module, set `dbmodule` to `mysqloo` and fill in the connection details.

### Spectator halos (client)

| Console variable | Default | Description |
| :--- | :--- | :--- |
| `zb_halos` | `1` | Shows halos and names around players and corpses while spectating. |
| `zb_halos_distance` | `3000` | Maximum distance for name labels (250 to 20000). |
| `zb_halos_admin_alive` | `0` | Admins only: also show halos and roles while alive. |

Modes can add their own lines to the admin labels on the server with the `ZB_HaloAdminExtras` hook:

```lua
hook.Add("ZB_HaloAdminExtras", "MyMode", function(ply, extras)
	extras[#extras + 1] = "Example line"
end)
```

## Credits

- [uzelezz123](https://github.com/uzelezz123) and the [upstream contributors](https://github.com/uzelezz123/Z-City/graphs/contributors), for Z-City.
- [Glide](https://steamcommunity.com/sharedfiles/filedetails/?id=3389728250) and the VGUI theme utilities, by StyledStrike.
- [Glide GTA:V Helicopters](https://steamcommunity.com/sharedfiles/filedetails/?id=3389795738).
- [vFire](https://steamcommunity.com/sharedfiles/filedetails/?id=1525218777), by Vioxtar.
- [wiltOS Dynamic Base](https://steamcommunity.com/workshop/filedetails/?id=2916561591), by wiltOS Technologies.
- The mysql wrapper and NetStream, by Alexander Grist-Hucker.
- [pON](https://github.com/thelastpenguin/gLUA-Library/tree/master/pON), by thelastpenguin.
- utf8.lua, by Kyle Smith.
- The 3D2D VGUI wrapper, by Alexander Overvoorde and Matt Stevens.
- The quaternion module, by WLKRE.
- tween.lua, by Enrique García Cota, Yuichi Tateno and Emmanuel Oga.
- [8bit_zcity](https://github.com/uzelezz123/8bit_zcity), [gmcl_steamrichpresencer](https://github.com/YuRaNnNzZZ/gmcl_steamrichpresencer) and [gmod-discord-rpc](https://github.com/fluffy-servers/gmod-discord-rpc), for the binary modules.

## Licence

Z-City is licensed under the [GNU Affero General Public License v3.0](./LICENSE). This fork stays under the same licence. Bundled third-party files keep the licence notices in their own headers.
