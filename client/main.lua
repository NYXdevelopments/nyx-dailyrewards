local QBCore = exports[Config.Core.Resource]:GetCoreObject()
local ResourceName = GetCurrentResourceName()
local uiOpen = false

local function showHourReadyNotification()
    SendNUIMessage({
        action = 'notify',
        title = '1 Hour Gift Ready',
        message = Config.Notify.HourReady,
        resourceName = ResourceName,
        ui = Config.Ui
    })
end

local function requestState(cb)
    QBCore.Functions.TriggerCallback(ResourceName .. ':server:getState', function(state)
        if cb then cb(state) end
    end)
end

local function setUi(open, state)
    uiOpen = open
    SetNuiFocus(open, open)
    SendNUIMessage({
        action = open and 'open' or 'close',
        state = state,
        resourceName = ResourceName,
        ui = Config.Ui
    })
end

local function openRewards(force)
    requestState(function(state)
        if not state then return end

        if force or state.login.available or state.hour.available then
            setUi(true, state)
        end
    end)
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    TriggerServerEvent(ResourceName .. ':server:playerLoaded')

    SetTimeout(2500, function()
        openRewards(false)
    end)
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    setUi(false)
    TriggerServerEvent(ResourceName .. ':server:playerUnloaded')
end)

RegisterNetEvent(ResourceName .. ':client:hourRewardReady', function()
    showHourReadyNotification()

    if uiOpen then
        requestState(function(state)
            SendNUIMessage({ action = 'state', state = state })
        end)
    end
end)

RegisterCommand(Config.Commands.Open, function()
    openRewards(true)
end, false)

RegisterCommand(Config.Commands.TestNotify, function()
    showHourReadyNotification()
end, false)

RegisterNUICallback('close', function(_, cb)
    setUi(false)
    cb({ ok = true })
end)

RegisterNUICallback('collect', function(data, cb)
    local rewardType = data and data.rewardType

    QBCore.Functions.TriggerCallback(ResourceName .. ':server:claimReward', function(result)
        if result and result.ok then
            QBCore.Functions.Notify(Config.Notify.Claimed, 'success')
        elseif result and result.message then
            QBCore.Functions.Notify(result.message, 'error')
        end

        requestState(function(state)
            SendNUIMessage({ action = 'state', state = state, claim = result })
        end)

        cb(result or { ok = false })
    end, rewardType)
end)
