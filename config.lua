Config = {}

Config.Core = {
    Resource = 'qb-core'
}

Config.Inventory = {
    -- auto = ox_inventory when started, otherwise QBCore inventory
    -- ox   = force ox_inventory
    -- qb   = force QBCore inventory
    Type = 'auto',
    ShowQbItemBox = true
}

Config.Database = {
    CreateTable = true,
    Table = 'nyx_daily_rewards'
}

Config.Reset = {
    UseUTC = false
}

Config.Playtime = {
    HourRewardSeconds = 3600
}

Config.Commands = {
    Open = 'daily',
    TestNotify = 'nyxrewardnotify'
}

Config.Notify = {
    HourReady = 'You played for 1 hour. Open daily rewards to collect your gift.',
    Claimed = 'Reward collected.',
    AlreadyClaimed = 'You already collected this reward.',
    NotReady = 'This reward is not ready yet.',
    InventoryFull = 'You do not have enough inventory space.'
}

Config.RewardGroups = {
    login = {
        title = 'Login Gift',
        subtitle = 'Available once per day after selecting your character.',
        rewards = {
            { type = 'cash', account = 'cash', min = 750, max = 1250, label = 'Pocket Cash' },
            { type = 'item', name = 'sandwich', amount = 2, label = 'Sandwich' },
            { type = 'item', name = 'water_bottle', amount = 2, label = 'Water' }
        }
    },
    hour = {
        title = '1 Hour Gift',
        subtitle = 'Play for at least 1 hour today to unlock this reward.',
        rewards = {
            { type = 'cash', account = 'bank', min = 1500, max = 2500, label = 'Bank Bonus' },
            { type = 'item', name = 'lockpick', amount = 1, label = 'Lockpick' }
        }
    }
}

Config.Ui = {
    HeaderLabel = 'NYX DEVELOPMENT',
    ShowHeaderLabel = true,
    Title = 'Daily Rewards',
    Accent = '#26ffd1'
}
