# Nyx Daily Rewards

Nyx Daily Rewards is a compact QBCore reward resource built for roleplay servers that want clean daily engagement without background spam loops.

Players can claim a daily login gift after character selection, unlock a second gift after playing for a configurable amount of time, and view their tracked playtime from a side-drawer NUI. Playtime is calculated from join and leave timestamps, with a one-shot timer only for the active hourly reward unlock.

## Features

- Daily login reward
- Configurable playtime reward, defaulting to 1 hour
- Total and daily playtime tracking
- Live playtime countdown while the drawer is open
- ox_inventory support with automatic detection
- QBCore inventory fallback
- Configurable reward groups for cash, bank, and items
- Custom NUI reward drawer and playtime notification
- No permanent `while true` reward tracking loop
- Automatic SQL table creation

## Dependencies

- QBCore
- oxmysql
- ox_inventory, optional

## Installation

1. Place the resource in your server resources folder.
2. Rename the folder to `nyx-dailyrewards` if it is not already named that.
3. Make sure `oxmysql` starts before this resource.
4. Add this to `server.cfg`:

```cfg
ensure nyx-dailyrewards
```

The SQL table is created automatically when `Config.Database.CreateTable` is enabled.

## Configuration

Open `config.lua` and tune the resource for your server.

### Core

```lua
Config.Core = {
    Resource = 'qb-core'
}
```

### Inventory

```lua
Config.Inventory = {
    Type = 'auto',
    ShowQbItemBox = true
}
```

Inventory modes:

- `auto` uses ox_inventory when it is started, otherwise QBCore inventory
- `ox` forces ox_inventory
- `qb` forces QBCore inventory

### UI Branding

```lua
Config.Ui = {
    HeaderLabel = 'NYX DEVELOPMENT',
    ShowHeaderLabel = true,
    Title = 'Daily Rewards',
    Accent = '#26ffd1'
}
```

Set `HeaderLabel` to your server name, community name, or leave it empty and set `ShowHeaderLabel = false`.

### Rewards

Rewards live in `Config.RewardGroups`.

Cash reward:

```lua
{ type = 'cash', account = 'cash', min = 750, max = 1250, label = 'Pocket Cash' }
```

Bank reward:

```lua
{ type = 'cash', account = 'bank', amount = 2000, label = 'Bank Bonus' }
```

Item reward:

```lua
{ type = 'item', name = 'lockpick', amount = 1, label = 'Lockpick' }
```

ox_inventory metadata is supported:

```lua
{ type = 'item', name = 'water_bottle', amount = 2, label = 'Water', metadata = { quality = 100 } }
```

## Commands

- `/daily` opens the rewards drawer
- `/nyxrewardnotify` previews the playtime reward notification

Command names can be changed in `Config.Commands`.

## Database

Default table:

```lua
Config.Database.Table = 'nyx_daily_rewards'
```

Stored values:

- `citizenid`
- `total_seconds`
- `today_seconds`
- `play_date`
- `last_login_reward`
- `last_hour_reward`
- `pending_hour_reward`

## Credits

Created and maintained by Nyx Development.

## License

Released under the MIT License.
