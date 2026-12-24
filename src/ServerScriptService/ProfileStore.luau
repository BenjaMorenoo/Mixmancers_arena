--!strict
-- Lee y escribe los datos de un jugador en el DataStore. Cada visita pone su
-- llave en los datos: así dos servidores nunca escriben a la vez los del mismo
-- jugador.

local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME = "PlayerData"
-- Segundos entre un intento de guardar y el siguiente. Todos juntos caben en los
-- 30 s que Roblox da al cerrar un servidor.
local SAVE_DELAYS = { 1, 2, 4, 8 }

export type LoadStatus = "Loaded" | "Locked" | "Error"
export type SaveStatus = "Saved" | "LostLock" | "Error"

local ProfileStore = {}

local function update(userId: number, transform: (any) -> any): (boolean, any)
	return pcall(function()
		local store = DataStoreService:GetDataStore(STORE_NAME)
		return store:UpdateAsync(`User_{userId}`, function(saved)
			local value = transform(saved)
			-- Los jugadores simulados de Studio tienen un UserId negativo.
			return value, if userId > 0 then { userId } else nil
		end)
	end)
end

-- Un intento de cargar. Devuelve "Loaded" y lo guardado (nil si es nuevo),
-- "Locked" si otra visita aún no termina de guardar, o "Error" y el motivo.
-- `force` toma los datos aunque los tenga otra visita.
function ProfileStore.load(userId: number, lock: string, force: boolean): (LoadStatus, any)
	local isLocked = false
	local loaded: any = nil
	local ok, err = update(userId, function(saved)
		isLocked = saved ~= nil and saved.Lock ~= nil and saved.Lock ~= lock and not force
		if isLocked then
			return nil -- no escribe
		end
		loaded = saved
		local value = if saved then table.clone(saved) else {}
		value.Lock = lock
		return value
	end)
	if not ok then
		return "Error", err
	end
	return if isLocked then "Locked" else "Loaded", loaded
end

-- Guarda con reintentos. `data` se lee en cada intento, así que siempre se
-- escribe lo más reciente. `isFinal` suelta la llave.
function ProfileStore.save(userId: number, lock: string, data: { [string]: any }, isFinal: boolean): (SaveStatus, any)
	local lastError
	for attempt = 1, #SAVE_DELAYS + 1 do
		local isOwner = false
		local ok, err = update(userId, function(saved)
			isOwner = saved ~= nil and saved.Lock == lock
			if not isOwner then
				return nil
			end
			local value = table.clone(data)
			value.Lock = if isFinal then nil else lock
			return value
		end)
		if ok then
			return if isOwner then "Saved" else "LostLock"
		end
		lastError = err
		if SAVE_DELAYS[attempt] then
			task.wait(SAVE_DELAYS[attempt] + math.random() / 2)
		end
	end
	return "Error", lastError
end

return ProfileStore
