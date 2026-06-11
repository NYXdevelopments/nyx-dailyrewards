local QBCore = exports[Config.Core.Resource]:GetCoreObject()
local ResourceName = GetCurrentResourceName()
local TableName = ('`%s`'):format((Config.Database.Table or 'nyx_daily_rewards'):gsub('`', ''))
local Sessions = {}
local ClaimLocks = {}
local SessionToken = 0

local function dateKey()
    return Config.Reset.UseUTC and os.date('!%Y-%m-%d') or os.date('%Y-%m-%d')
end

local function now()
    return os.time()
end

local function dbReady()
    return MySQL and MySQL.query and MySQL.update
end

local function query(sql, params, cb)
    if not dbReady() then
        print(('[%s] MySQL is not ready.'):format(ResourceName))
        cb({})
        return
    end

    MySQL.query(sql, params or {}, cb)
end

local function update(sql, params, cb)
    if not dbReady() then
        print(('[%s] MySQL is not ready.'):format(ResourceName))
        if cb then cb(0) end
        return
    end

    MySQL.update(sql, params or {}, cb)
end

local function ensureRow(citizenid, cb)
    update(([[
        INSERT INTO %s
            (citizenid, total_seconds, today_seconds, play_date, pending_hour_reward)
        VALUES
            (?, 0, 0, ?, 0)
        ON DUPLICATE KEY UPDATE citizenid = citizenid
    ]]):format(TableName), { citizenid, dateKey() }, function()
        query(('SELECT * FROM %s WHERE citizenid = ? LIMIT 1'):format(TableName), { citizenid }, function(rows)
            local row = rows and rows[1]

            if row and row.play_date ~= dateKey() then
                update(([[
                    UPDATE %s
                    SET today_seconds = 0, play_date = ?, pending_hour_reward = 0
                    WHERE citizenid = ?
                ]]):format(TableName), { dateKey(), citizenid }, function()
                    row.today_seconds = 0
                    row.play_date = dateKey()
                    row.pending_hour_reward = 0
                    cb(row)
                end)
                return
            end

            cb(row)
        end)
    end)
end

local function getCitizenId(src)
    local Player = QBCore.Functions.GetPlayer(src)
    return Player and Player.PlayerData and Player.PlayerData.citizenid
end

local function getSessionElapsed(src)
    local session = Sessions[src]
    if not session then return 0 end

    return math.max(0, now() - session.startedAt)
end

local function formatRewardForUi(reward)
    local amount = reward.amount
    if reward.min and reward.max then
        amount = ('%s-%s'):format(reward.min, reward.max)
    end

    return {
        type = reward.type,
        account = reward.account,
        name = reward.name,
        label = reward.label or reward.name or reward.account or reward.type,
        amount = amount or 1
    }
end

local function rewardsForUi(rewards)
    local formatted = {}

    for index, reward in ipairs(rewards) do
        formatted[index] = formatRewardForUi(reward)
    end

    return formatted
end

local function buildState(src, row)
    local today = dateKey()
    local sessionElapsed = getSessionElapsed(src)
    local todaySeconds = tonumber(row.today_seconds) or 0
    local totalSeconds = tonumber(row.total_seconds) or 0
    local visibleTodaySeconds = todaySeconds + sessionElapsed
    local hourClaimed = row.last_hour_reward == today
    local loginClaimed = row.last_login_reward == today
    local hourPending = tonumber(row.pending_hour_reward) == 1 and not hourClaimed
    local remaining = math.max(Config.Playtime.HourRewardSeconds - visibleTodaySeconds, 0)

    return {
        login = {
            title = Config.RewardGroups.login.title,
            subtitle = Config.RewardGroups.login.subtitle,
            available = not loginClaimed,
            claimed = loginClaimed,
            rewards = rewardsForUi(Config.RewardGroups.login.rewards)
        },
        hour = {
            title = Config.RewardGroups.hour.title,
            subtitle = Config.RewardGroups.hour.subtitle,
            available = hourPending or (visibleTodaySeconds >= Config.Playtime.HourRewardSeconds and not hourClaimed),
            claimed = hourClaimed,
            pending = hourPending,
            remaining = remaining,
            rewards = rewardsForUi(Config.RewardGroups.hour.rewards)
        },
        stats = {
            totalSeconds = totalSeconds + sessionElapsed,
            todaySeconds = visibleTodaySeconds,
            thresholdSeconds = Config.Playtime.HourRewardSeconds
        }
    }
end

local function randomAmount(reward)
    if reward.min and reward.max then
        return math.random(tonumber(reward.min), tonumber(reward.max))
    end

    return tonumber(reward.amount) or 1
end

local function usingOxInventory()
    local inventoryType = Config.Inventory.Type or 'auto'

    if inventoryType == 'ox' then return true end
    if inventoryType == 'qb' then return false end

    return GetResourceState('ox_inventory') == 'started'
end

local function addItemReward(src, Player, reward, amount)
    if usingOxInventory() then
        return exports.ox_inventory:AddItem(src, reward.name, amount, reward.metadata)
    end

    local added = Player.Functions.AddItem(reward.name, amount, false, reward.metadata)

    if added and Config.Inventory.ShowQbItemBox and QBCore.Shared and QBCore.Shared.Items and QBCore.Shared.Items[reward.name] then
        TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[reward.name], 'add', amount)
    end

    return added
end

local function giveRewards(src, groupKey)
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return {} end

    local issued = {}
    local group = Config.RewardGroups[groupKey]
    if not group then return issued end

    for _, reward in ipairs(group.rewards) do
        local amount = randomAmount(reward)

        if reward.type == 'cash' then
            local account = reward.account or 'cash'
            Player.Functions.AddMoney(account, amount, ('%s-%s'):format(ResourceName, groupKey))
        elseif reward.type == 'item' and reward.name then
            if not addItemReward(src, Player, reward, amount) then
                TriggerClientEvent('QBCore:Notify', src, Config.Notify.InventoryFull, 'error')
                goto continue
            end
        end

        issued[#issued + 1] = {
            type = reward.type,
            account = reward.account,
            name = reward.name,
            label = reward.label or reward.name or reward.account or reward.type,
            amount = amount
        }

        ::continue::
    end

    return issued
end

local function markHourReady(src, token)
    local session = Sessions[src]
    if not session or session.token ~= token then return end

    ensureRow(session.citizenid, function(row)
        if not row or row.last_hour_reward == dateKey() then return end

        update(('UPDATE %s SET pending_hour_reward = 1 WHERE citizenid = ?'):format(TableName), { session.citizenid }, function()
            TriggerClientEvent(ResourceName .. ':client:hourRewardReady', src)
        end)
    end)
end

local function scheduleHourReward(src, row)
    local session = Sessions[src]
    if not session then return end

    if row.last_hour_reward == dateKey() or tonumber(row.pending_hour_reward) == 1 then
        return
    end

    local todaySeconds = tonumber(row.today_seconds) or 0
    local remaining = math.max(Config.Playtime.HourRewardSeconds - todaySeconds, 0)

    if remaining <= 0 then
        markHourReady(src, session.token)
        return
    end

    SetTimeout(remaining * 1000, function()
        markHourReady(src, session.token)
    end)
end

local function startSession(src)
    if Sessions[src] then return end

    local citizenid = getCitizenId(src)
    if not citizenid then return end

    SessionToken = SessionToken + 1
    Sessions[src] = {
        citizenid = citizenid,
        startedAt = now(),
        token = SessionToken
    }

    ensureRow(citizenid, function(row)
        if row then
            scheduleHourReward(src, row)
        end
    end)
end

local function finishSession(src)
    local session = Sessions[src]
    if not session then return end

    Sessions[src] = nil
    local elapsed = math.max(0, now() - session.startedAt)
    if elapsed <= 0 then return end

    ensureRow(session.citizenid, function(row)
        if not row then return end

        local today = dateKey()
        local todaySeconds = tonumber(row.today_seconds) or 0
        local totalSeconds = tonumber(row.total_seconds) or 0
        local pending = tonumber(row.pending_hour_reward) == 1 and 1 or 0

        if row.play_date ~= today then
            todaySeconds = 0
            pending = 0
        end

        todaySeconds = todaySeconds + elapsed

        if todaySeconds >= Config.Playtime.HourRewardSeconds and row.last_hour_reward ~= today then
            pending = 1
        end

        update(([[
            UPDATE %s
            SET total_seconds = ?, today_seconds = ?, play_date = ?, pending_hour_reward = ?
            WHERE citizenid = ?
        ]]):format(TableName), { totalSeconds + elapsed, todaySeconds, today, pending, session.citizenid })
    end)
end

CreateThread(function()
    if not Config.Database.CreateTable then return end

    update(([[
        CREATE TABLE IF NOT EXISTS %s (
            citizenid varchar(64) NOT NULL,
            total_seconds int NOT NULL DEFAULT 0,
            today_seconds int NOT NULL DEFAULT 0,
            play_date varchar(10) DEFAULT NULL,
            last_login_reward varchar(10) DEFAULT NULL,
            last_hour_reward varchar(10) DEFAULT NULL,
            pending_hour_reward tinyint(1) NOT NULL DEFAULT 0,
            updated_at timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (citizenid)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]]):format(TableName))
end)

RegisterNetEvent(ResourceName .. ':server:playerLoaded', function()
    startSession(source)
end)

RegisterNetEvent(ResourceName .. ':server:playerUnloaded', function()
    finishSession(source)
end)

AddEventHandler('playerDropped', function()
    finishSession(source)
end)

QBCore.Functions.CreateCallback(ResourceName .. ':server:getState', function(source, cb)
    local citizenid = getCitizenId(source)
    if not citizenid then
        cb(nil)
        return
    end

    if not Sessions[source] then
        startSession(source)
    end

    ensureRow(citizenid, function(row)
        cb(row and buildState(source, row) or nil)
    end)
end)

QBCore.Functions.CreateCallback(ResourceName .. ':server:claimReward', function(source, cb, rewardType)
    if rewardType ~= 'login' and rewardType ~= 'hour' then
        cb({ ok = false, message = Config.Notify.NotReady })
        return
    end

    local citizenid = getCitizenId(source)
    if not citizenid then
        cb({ ok = false, message = Config.Notify.NotReady })
        return
    end

    local lockKey = citizenid .. ':' .. rewardType
    if ClaimLocks[lockKey] then
        cb({ ok = false, message = Config.Notify.NotReady })
        return
    end

    ClaimLocks[lockKey] = true

    local function finish(result)
        ClaimLocks[lockKey] = nil
        cb(result)
    end

    ensureRow(citizenid, function(row)
        if not row then
            finish({ ok = false, message = Config.Notify.NotReady })
            return
        end

        local today = dateKey()
        local state = buildState(source, row)
        local rewardState = state[rewardType]

        if not rewardState or not rewardState.available then
            finish({ ok = false, message = rewardState and rewardState.claimed and Config.Notify.AlreadyClaimed or Config.Notify.NotReady })
            return
        end

        local issued = giveRewards(source, rewardType)

        if rewardType == 'login' then
            update(('UPDATE %s SET last_login_reward = ? WHERE citizenid = ?'):format(TableName), { today, citizenid }, function()
                finish({ ok = true, rewards = issued })
            end)
            return
        else
            update(('UPDATE %s SET last_hour_reward = ?, pending_hour_reward = 0 WHERE citizenid = ?'):format(TableName), { today, citizenid }, function()
                finish({ ok = true, rewards = issued })
            end)
            return
        end
    end)
end)
