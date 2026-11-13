local Framework, NotificationSystem = nil, nil
local activeNPCs = {}
local activeBlips = {}
local isUIOpen = false

local activeRental = {
    vehicle = nil,
    model = nil,
    price = 0,
    name = "",
    remainingSeconds = 0,
    timerActive = false
}

CreateThread(function()
    if Config.Framework == "auto" then
        if GetResourceState('es_extended') == 'started' then Framework = 'esx'
        elseif GetResourceState('qb-core') == 'started' then Framework = 'qb'
        elseif GetResourceState('qbox-core') == 'started' then Framework = 'qbox'
        elseif GetResourceState('ox_core') == 'started' then Framework = 'ox'
        elseif GetResourceState('vrp') == 'started' then Framework = 'vrp'
        else Framework = 'standalone' end
    else Framework = Config.Framework end

    NotificationSystem = Config.Notification
    
    SetupNPCs()
    SetupBlips()
    SetupInteraction()
end)

function ShowNotification(text, nType)
    nType = nType or 'info'
    if NotificationSystem == "zyra" or NotificationSystem == "zyra_notify" then
        if GetResourceState('zyra_notify') == 'started' then
            pcall(function()
                exports['zyra_notify']:Notify("ALQUILER", text, nType, 4000)
            end)
            TriggerEvent('zyra_notify:Notify', "ALQUILER", text, nType, 4000)
        else
            BeginTextCommandPrint("STRING") AddTextComponentString(text) EndTextCommandPrint(3000, 1)
        end
    elseif NotificationSystem == "ox_lib" and GetResourceState('ox_lib') == 'started' then
        exports.ox_lib:notify({ title = 'ALQUILER', description = text, type = nType })
    elseif NotificationSystem == "qb" or Framework == 'qb' or Framework == 'qbox' then
        TriggerEvent('QBCore:Notify', text, nType)
    elseif NotificationSystem == "esx" or Framework == 'esx' then
        TriggerEvent('esx:showNotification', text)
    elseif NotificationSystem == "custom" and type(Config.CustomNotification) == "function" then
        Config.CustomNotification(text, nType)
    else
        BeginTextCommandPrint("STRING") AddTextComponentString(text) EndTextCommandPrint(3000, 1)
    end
end

RegisterNetEvent("zyra-rentals:client:notify", function(text, nType)
    ShowNotification(text, nType)
end)

function SetupNPCs()
    for _, rental in ipairs(Config.Rentals) do
        local modelHash = GetHashKey(rental.npcModel)
        RequestModel(modelHash)
        while not HasModelLoaded(modelHash) do Wait(0) end
        
        local npc = CreatePed(4, modelHash, rental.npcCoords.x, rental.npcCoords.y, rental.npcCoords.z - 1.0, rental.npcCoords.w, false, true)
        SetEntityAsMissionEntity(npc, true, true)
        SetBlockingOfNonTemporaryEvents(npc, true)
        FreezeEntityPosition(npc, true)
        SetEntityInvincible(npc, true)
        activeNPCs[rental.id] = npc
    end
end

function SetupBlips()
    for _, rental in ipairs(Config.Rentals) do
        if rental.blip and rental.blip.enable then
            local blip = AddBlipForCoord(rental.npcCoords.x, rental.npcCoords.y, rental.npcCoords.z)
            SetBlipSprite(blip, rental.blip.sprite or 225)
            SetBlipDisplay(blip, 4)
            SetBlipScale(blip, rental.blip.scale or 0.8)
            SetBlipColour(blip, rental.blip.color or 3)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName("STRING")
            AddTextComponentString(rental.name)
            EndTextCommandSetBlipName(blip)
            activeBlips[rental.id] = blip
        end
    end
end

function OpenRentalMenu(rentalId, rentalName, categories, enableCategories)
    if Config.MenuType == "ox_lib" and GetResourceState('ox_lib') == 'started' and lib then
        local options = {}

        for i = 1, #categories do
            local category = categories[i]
            if enableCategories and category.label then
                table.insert(options, {
                    title = "--- " .. category.label .. " ---",
                    disabled = true
                })
            end

            if category.vehicles then
                for j = 1, #category.vehicles do
                    local vehicle = category.vehicles[j]
                    local titleText = vehicle.name
                    if vehicle.brand then
                        titleText = vehicle.brand .. " - " .. vehicle.name
                    end

                    table.insert(options, {
                        title = titleText,
                        description = string.format("Precio: $%s", vehicle.price),
                        icon = 'car',
                        onSelect = function()
                            TriggerServerEvent("zyra-rentals:server:processRent", vehicle.model, vehicle.price, rentalId)
                        end
                    })
                end
            end
        end

        lib.registerContext({
            id = 'rental_menu_' .. rentalId,
            title = rentalName or "Alquiler de Vehículos",
            options = options
        })

        lib.showContext('rental_menu_' .. rentalId)
        return
    end

    isUIOpen = true
    SendNUIMessage({ action = "update3DHint", visible = false }) 
    SetNuiFocus(true, true)

    local resourceName = GetCurrentResourceName()
    local formattedCategories = json.decode(json.encode(categories))
    for i = 1, #formattedCategories do
        local category = formattedCategories[i]
        if category.vehicles then
            for j = 1, #category.vehicles do
                local vehicle = category.vehicles[j]
                if vehicle.image then
                    vehicle.image = string.format("https://cfx-nui-%s/%s", resourceName, vehicle.image)
                end
            end
        end
    end

    SendNUIMessage({
        action = "open",
        rentalId = rentalId,
        rentalName = rentalName or "ALQUILER DE VEHÍCULOS",
        enableCategories = enableCategories,
        categories = formattedCategories
    })
end

function IsNearAnyRentalLocation(playerCoords, maxDist)
    local cancelDist = maxDist or Config.CancelDistance or 15.0
    for i = 1, #Config.Rentals do
        local rental = Config.Rentals[i]
        local npcCoords = vector3(rental.npcCoords.x, rental.npcCoords.y, rental.npcCoords.z)
        if #(playerCoords - npcCoords) <= cancelDist then
            return true
        end
    end
    return false
end

function CancelRental()
    if not activeRental.timerActive and not (activeRental.vehicle and DoesEntityExist(activeRental.vehicle)) then
        ShowNotification("No tienes ningún alquiler activo.", "error")
        return
    end

    activeRental.timerActive = false

    local playerPed = PlayerPedId()
    local playerCoords = GetEntityCoords(playerPed)
    local nearGarage = IsNearAnyRentalLocation(playerCoords, Config.CancelDistance or 15.0)

    if activeRental.vehicle and DoesEntityExist(activeRental.vehicle) then
        DeleteEntity(activeRental.vehicle)
    end

    if nearGarage then
        TriggerServerEvent("zyra-rentals:server:cancelRent", activeRental.price)
        ShowNotification("¡Alquiler anulado con éxito! Se ha devuelto tu dinero.", "success")
    else
        ShowNotification("¡Alquiler anulado con éxito!", "success")
    end

    SendNUIMessage({ action = "updateRentalHUD", visible = false })

    activeRental.vehicle = nil
    activeRental.model = nil
    activeRental.price = 0
    activeRental.name = ""
    activeRental.remainingSeconds = 0
end

RegisterCommand("rent", function()
    CancelRental()
end, false)

RegisterCommand("cancelrent", function()
    CancelRental()
end, false)

function StartRentalTimer(vehicle, model, price, vehName)
    activeRental.timerActive = false
    Wait(100)

    activeRental.vehicle = vehicle
    activeRental.model = model
    activeRental.price = price
    activeRental.name = vehName or "VEHÍCULO"
    activeRental.remainingSeconds = Config.RentalDuration or 300
    activeRental.timerActive = true

    CreateThread(function()
        while activeRental.timerActive and activeRental.remainingSeconds > 0 do
            local minutes = math.floor(activeRental.remainingSeconds / 60)
            local seconds = activeRental.remainingSeconds % 60
            local clockStr = string.format("%02d:%02d", minutes, seconds)

            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            local nearGarage = IsNearAnyRentalLocation(playerCoords, Config.CancelDistance or 15.0)

            SendNUIMessage({
                action = "updateRentalHUD",
                visible = true,
                vehName = activeRental.name,
                clock = clockStr,
                canCancel = nearGarage,
                cancelText = "ANULAR ALQUILER"
            })

            Wait(1000)
            if activeRental.timerActive then
                activeRental.remainingSeconds = activeRental.remainingSeconds - 1
            end
        end

        if activeRental.timerActive and activeRental.remainingSeconds <= 0 then
            SendNUIMessage({ action = "updateRentalHUD", visible = false })
            ShowNotification("¡El tiempo de alquiler de tu vehículo ha finalizado!", "error")
            activeRental.timerActive = false
            activeRental.vehicle = nil
        end
    end)

    -- Separate Input Thread with Zero Lag
    CreateThread(function()
        while activeRental.timerActive do
            local sleep = 500
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)

            if IsNearAnyRentalLocation(playerCoords, Config.CancelDistance or 15.0) then
                sleep = 0
                if IsControlJustPressed(0, 38) then -- Press E
                    CancelRental()
                    break
                end
            end
            Wait(sleep)
        end
    end)
end

function SetupInteraction()
    if Config.InteractionType == "textui" and GetResourceState('ox_lib') == 'started' then
        CreateThread(function()
            local inZone = false
            local currentRental = nil

            while true do
                local sleep = 500
                if not isUIOpen then
                    local playerPed = PlayerPedId()
                    local playerCoords = GetEntityCoords(playerPed)
                    local foundNPC = nil

                    for i = 1, #Config.Rentals do
                        local rental = Config.Rentals[i]
                        local npc = activeNPCs[rental.id]

                        if npc and DoesEntityExist(npc) then
                            local npcCoords = GetEntityCoords(npc)
                            local dist = #(playerCoords - npcCoords)

                            if dist <= 2.5 then
                                foundNPC = rental
                                break
                            end
                        end
                    end

                    if foundNPC then
                        sleep = 0
                        if not inZone or currentRental ~= foundNPC.id then
                            inZone = true
                            currentRental = foundNPC.id
                            if lib then
                                lib.showTextUI('[E] - ' .. (foundNPC.name or "Alquilar Vehículo"), {
                                    position = "right-center",
                                    icon = 'key'
                                })
                            end
                        end

                        if IsControlJustPressed(0, 38) then
                            if lib then lib.hideTextUI() end
                            inZone = false
                            currentRental = nil
                            OpenRentalMenu(foundNPC.id, foundNPC.name, foundNPC.categories, foundNPC.enableCategories)
                        end
                    else
                        if inZone then
                            inZone = false
                            currentRental = nil
                            if lib then lib.hideTextUI() end
                        end
                    end
                else
                    if inZone then
                        inZone = false
                        currentRental = nil
                        if lib then lib.hideTextUI() end
                    end
                end
                Wait(sleep)
            end
        end)

    elseif Config.InteractionType == "ox_target" and GetResourceState('ox_target') == 'started' then
        for _, rental in ipairs(Config.Rentals) do
            local npc = activeNPCs[rental.id]
            if npc then
                exports.ox_target:addLocalEntity(npc, {
                    {
                        name = 'open_rental_' .. rental.id,
                        icon = 'fa-solid fa-key',
                        label = 'Abrir Menú de Alquiler',
                        onSelect = function()
                            OpenRentalMenu(rental.id, rental.name, rental.categories, rental.enableCategories)
                        end
                    }
                })
            end
        end

    elseif Config.InteractionType == "qb-target" and GetResourceState('qb-target') == 'started' then
        for _, rental in ipairs(Config.Rentals) do
            local npc = activeNPCs[rental.id]
            if npc then
                exports['qb-target']:AddTargetEntity(npc, {
                    options = {
                        {
                            type = "client",
                            icon = 'fas fa-key',
                            label = 'Abrir Menú de Alquiler',
                            action = function()
                                OpenRentalMenu(rental.id, rental.name, rental.categories, rental.enableCategories)
                            end
                        }
                    },
                    distance = 2.0
                })
            end
        end

    elseif Config.InteractionType == "interact" then
        CreateThread(function()
            local lastVisible = false

            while true do
                local sleep = 500
                if not isUIOpen then
                    local playerPed = PlayerPedId()
                    local playerCoords = GetEntityCoords(playerPed)
                    local foundNPC = false

                    for i = 1, #Config.Rentals do
                        local rental = Config.Rentals[i]
                        local npc = activeNPCs[rental.id]

                        if npc and DoesEntityExist(npc) then
                            local npcCoords = GetEntityCoords(npc)
                            local dist = #(playerCoords - npcCoords)

                            if dist <= 6.0 then
                                sleep = 0
                                foundNPC = true
                                
                                local boneCoords = GetPedBoneCoords(npc, 24818, 0.0, 0.0, 0.0)
                                local onScreen, screenX, screenY = GetScreenCoordFromWorldCoord(boneCoords.x, boneCoords.y, boneCoords.z + 0.05)
                                
                                if onScreen then
                                    local showKey = dist <= 5.0
                                    local showText = dist <= 3.0

                                    lastVisible = true
                                    SendNUIMessage({
                                        action = "update3DHint",
                                        visible = true,
                                        x = screenX,
                                        y = screenY,
                                        showKey = showKey,
                                        showText = showText,
                                        title = "VER ALQUILER"
                                    })
                                else
                                    if lastVisible then
                                        lastVisible = false
                                        SendNUIMessage({ action = "update3DHint", visible = false })
                                    end
                                end

                                if dist <= 2.0 and IsControlJustPressed(0, 38) then
                                    OpenRentalMenu(rental.id, rental.name, rental.categories, rental.enableCategories)
                                end
                                break
                            end
                        end
                    end

                    if not foundNPC and lastVisible then
                        lastVisible = false
                        SendNUIMessage({ action = "update3DHint", visible = false })
                    end
                else
                    if lastVisible then
                        lastVisible = false
                        SendNUIMessage({ action = "update3DHint", visible = false })
                    end
                    sleep = 500
                end
                Wait(sleep)
            end
        end)
    end
end

local function SetVehicleFuel(vehicle, amount)
    local fuelSystem = Config.FuelSystem or "none"

    if fuelSystem == "ox_fuel" then
        Entity(vehicle).state.fuel = amount
        SetVehicleFuelLevel(vehicle, amount)
    elseif fuelSystem ~= "none" and GetResourceState(fuelSystem) == 'started' then
        exports[fuelSystem]:SetFuel(vehicle, amount)
    else
        SetVehicleFuelLevel(vehicle, amount)
        Entity(vehicle).state.fuel = amount
    end
end

RegisterNUICallback("rentVehicle", function(data, cb)
    TriggerServerEvent("zyra-rentals:server:processRent", data.model, data.price, data.rentalId)
    cb("ok")
end)

RegisterNetEvent("zyra-rentals:client:spawnVehicle", function(model, price, rentalId)
    local rentalData = nil
    for i = 1, #Config.Rentals do
        if Config.Rentals[i].id == rentalId then 
            rentalData = Config.Rentals[i] 
            break 
        end 
    end
    if not rentalData then return end

    local spawnPos = nil
    if type(rentalData.spawnCoords) == "table" and #rentalData.spawnCoords > 0 then
        spawnPos = rentalData.spawnCoords[math.random(1, #rentalData.spawnCoords)]
    else
        spawnPos = rentalData.spawnCoords
    end

    if not spawnPos then 
        ShowNotification("¡No se encontraron coordenadas de aparición!", "error")
        return 
    end

    local hash = GetHashKey(model)
    RequestModel(hash) 
    while not HasModelLoaded(hash) do Wait(0) end

    local vehicle = CreateVehicle(hash, spawnPos.x, spawnPos.y, spawnPos.z, spawnPos.w, true, false)
    
    SetVehicleDirtLevel(vehicle, 0.0)
    SetVehicleFixed(vehicle)
    SetVehicleDeformationFixed(vehicle)
    SetVehicleEngineHealth(vehicle, 1000.0)
    SetVehicleBodyHealth(vehicle, 1000.0)
    SetVehiclePetrolTankHealth(vehicle, 1000.0)

    SetVehicleFuel(vehicle, 100.0)

    TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)
    SetModelAsNoLongerNeeded(hash)

    if Config.GiveKeys and (Framework == 'qb' or Framework == 'qbox') then
        local plate = GetVehicleNumberPlateText(vehicle)
        TriggerEvent("vehiclekeys:client:SetOwner", plate)
    end

    ShowNotification("¡Vehículo alquilado con éxito!", "success")

    -- Start active rental timer and cancellation HUD widget
    StartRentalTimer(vehicle, model, price or 100, model)
end)

RegisterNUICallback("close", function(data, cb)
    isUIOpen = false
    SetNuiFocus(false, false)
    cb("ok")
end)

AddEventHandler('onResourceStop', function(resourceName)
    if (GetCurrentResourceName() ~= resourceName) then return end
    for _, npc in pairs(activeNPCs) do if DoesEntityExist(npc) then DeleteEntity(npc) end end
    for _, blip in pairs(activeBlips) do if DoesBlipExist(blip) then RemoveBlip(blip) end end
end)