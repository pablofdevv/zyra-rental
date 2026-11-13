local Framework = nil
local ESX, QBCore, vRP = nil, nil, nil

CreateThread(function()
    local fwSetting = Config.Framework
    if fwSetting == "auto" then
        if GetResourceState('es_extended') == 'started' then Framework = 'esx'
        elseif GetResourceState('qb-core') == 'started' then Framework = 'qb'
        elseif GetResourceState('qbox-core') == 'started' then Framework = 'qbox'
        elseif GetResourceState('ox_core') == 'started' then Framework = 'ox'
        elseif GetResourceState('vrp') == 'started' then Framework = 'vrp'
        else Framework = 'standalone' end
    else Framework = fwSetting end

    if Framework == 'esx' then
        pcall(function() ESX = exports['es_extended']:getSharedObject() end)
    elseif Framework == 'qb' or Framework == 'qbox' then
        pcall(function() QBCore = exports['qb-core']:GetCoreObject() end)
    elseif Framework == 'vrp' then
        pcall(function()
            local Proxy = module("vrp", "lib/Proxy")
            vRP = Proxy.getInterface("vRP")
        end)
    end
end)

local function SendNotification(src, text, nType)
    nType = nType or 'info'
    if Config.Notification == "zyra" or Config.Notification == "zyra_notify" then
        TriggerClientEvent('zyra_notify:Notify', src, "ALQUILER", text, nType, 4000)
        TriggerClientEvent('zyra-rentals:client:notify', src, text, nType)
    elseif Config.Notification == "ox_lib" and GetResourceState('ox_lib') == 'started' then
        TriggerClientEvent('ox_lib:notify', src, { title = 'ALQUILER', description = text, type = nType })
    elseif Config.Notification == "qb" or Framework == 'qb' or Framework == 'qbox' then
        TriggerClientEvent('QBCore:Notify', src, text, nType)
    elseif Config.Notification == "esx" or Framework == 'esx' then
        TriggerClientEvent('esx:showNotification', src, text)
    else
        TriggerClientEvent('zyra-rentals:client:notify', src, text, nType)
    end
end

RegisterNetEvent("zyra-rentals:server:processRent", function(model, price, rentalId)
    local src = source
    local hasMoney = false

    price = tonumber(price) or 0

    if Framework == 'esx' then
        local xPlayer = ESX and ESX.GetPlayerFromId(src)
        if xPlayer then
            if xPlayer.getMoney() >= price then
                xPlayer.removeMoney(price)
                hasMoney = true
            elseif xPlayer.getAccount('bank').money >= price then
                xPlayer.removeAccountMoney('bank', price)
                hasMoney = true
            end
        end
    elseif Framework == 'qb' or Framework == 'qbox' then
        local Player = QBCore and QBCore.Functions.GetPlayer(src)
        if Player then
            if Player.Functions.GetMoney('cash') >= price then
                hasMoney = Player.Functions.RemoveMoney('cash', price)
            elseif Player.Functions.GetMoney('bank') >= price then
                hasMoney = Player.Functions.RemoveMoney('bank', price)
            end
        end
    elseif Framework == 'ox' then
        local player = exports.ox_core:GetPlayer(src)
        if player then
            if player.getGroupAccount('money') and player.getGroupAccount('money') >= price then
                player.removeMoney(price)
                hasMoney = true
            end
        end
    elseif Framework == 'vrp' then
        if vRP then
            local user_id = vRP.getUserId({src})
            if user_id then
                if vRP.tryPayment({user_id, price}) then
                    hasMoney = true
                end
            end
        end
    elseif Framework == 'standalone' then
        hasMoney = true
    end

    if hasMoney then
        TriggerClientEvent("zyra-rentals:client:spawnVehicle", src, model, price, rentalId)
    else
        SendNotification(src, "¡No tienes suficiente dinero!", "error")
    end
end)

RegisterNetEvent("zyra-rentals:server:cancelRent", function(price)
    local src = source
    if not Config.RefundOnCancel or not price then return end
    price = tonumber(price) or 0
    if price <= 0 then return end

    if Framework == 'esx' then
        local xPlayer = ESX and ESX.GetPlayerFromId(src)
        if xPlayer then xPlayer.addMoney(price) end
    elseif Framework == 'qb' or Framework == 'qbox' then
        local Player = QBCore and QBCore.Functions.GetPlayer(src)
        if Player then Player.Functions.AddMoney('cash', price) end
    elseif Framework == 'vrp' then
        if vRP then
            local user_id = vRP.getUserId({src})
            if user_id then vRP.giveMoney({user_id, price}) end
        end
    end
end)