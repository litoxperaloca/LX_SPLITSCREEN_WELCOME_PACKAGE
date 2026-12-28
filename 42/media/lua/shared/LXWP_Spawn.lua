--[[
    LXWP_Spawn - hacer algo una vez por personaje que aparece en esta maquina.
    COPIA de _claude_work/comun/LXSpawn.lua (la escribe scripts/comun.py): no editar aca.

    OnCreatePlayer llega antes de que el personaje este listo. Se espera a que tenga inventario, con
    un piso corto para no pisar el equipo inicial del juego y un techo por si no llegara nunca. No es
    un reloj fijo: en la primera carga casi no hay cuadros y un tiempo fijo hacia aparecer todo al final.

    OnPlayerUpdate corre por jugador y por cuadro: se engancha al aparecer alguien y se suelta al terminar.
]]

local Spawn = {}

local MIN_MS, MAX_MS = 400, 6000

local waiting, count = {}, 0
local listeners = {}

local function check(player)
    local n = player:getPlayerNum()
    local w = waiting[n]
    if not w then return end
    local now = getTimestampMs()
    if now < w.from or (player:getInventory() == nil and now < w.deadline) then return end
    waiting[n], count = nil, count - 1
    if count == 0 then Events.OnPlayerUpdate.Remove(check) end
    if player:isDead() then return end
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, player, n)
        if not ok then print("[LXWP] ERROR: " .. tostring(err)) end
    end
end

local function onCreatePlayer(n, player)
    if not player or n < 0 or n > 3 then return end
    local now = getTimestampMs()
    if not waiting[n] then
        count = count + 1
        if count == 1 then Events.OnPlayerUpdate.Add(check) end
    end
    waiting[n] = { from = now + MIN_MS, deadline = now + MAX_MS }
end

-- fn(player, playerNum)
function Spawn.onReady(fn)
    if #listeners == 0 then Events.OnCreatePlayer.Add(onCreatePlayer) end
    listeners[#listeners + 1] = fn
end

-- Los personajes locales que ya estan en juego: ni muertos ni a punto de recibir su turno.
function Spawn.eachReady(fn)
    for n = 0, 3 do
        local player = getSpecificPlayer(n)
        if player and not waiting[n] and not player:isDead() then fn(player, n) end
    end
end

return Spawn
