--!strict
-- Session-locked profile storage over any DataStore-like object (UpdateAsync). Retries with exponential backoff.
-- Injectable now/wait so it is fully unit-testable with a fake store.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)

local ProfileStore = {}
ProfileStore.__index = ProfileStore

export type Store = { UpdateAsync: (self: any, key: string, fn: (any) -> any) -> any }
export type Opts = {
	jobId: string,
	now: (() -> number)?,
	wait: ((number) -> ())?,
	lockSeconds: number?,
	retries: number?,
	baseDelay: number?,
	lockRetries: number?,
	-- Phase E13: size guard. encode measures the record (default JSON); a profile over hardBytes is not written
	-- (the previous save is kept, the lock is still refreshed/released).
	encode: ((any) -> string)?,
	hardBytes: number?,
}

-- Extra save details for logging: sanitize issues and the encoded size in bytes.
export type SaveInfo = { issues: { string }, size: number }

function ProfileStore.new(store: Store, opts: Opts)
	return setmetatable({
		_store = store,
		_job = opts.jobId,
		_now = opts.now or os.time,
		_wait = opts.wait or task.wait,
		_lock = opts.lockSeconds or 1800,
		_retries = opts.retries or 5,
		_delay = opts.baseDelay or 1,
		_lockRetries = opts.lockRetries or 4,
		_encode = opts.encode or function(v: any): string
			return game:GetService("HttpService"):JSONEncode(v)
		end,
		_hard = opts.hardBytes,
	}, ProfileStore)
end

function ProfileStore:_update(key: string, fn: (any) -> any): (boolean, any)
	local delay = self._delay
	local lastErr: any = "unknown"
	for attempt = 1, self._retries do
		local ok, res = pcall(self._store.UpdateAsync, self._store, key, fn)
		if ok then
			return true, res
		end
		lastErr = res
		if attempt < self._retries then
			self._wait(delay)
			delay = math.min(delay * 2, 30)
		end
	end
	return false, lastErr
end

-- Returns profile, nil  |  nil, reason ("locked" | "datastore").
function ProfileStore:load(key: string): (any?, string?)
	local job, now, lockFor = self._job, self._now, self._lock
	for attempt = 1, self._lockRetries do
		local ok, rec = self:_update(key, function(old)
			local t = now()
			if old and old.lock and old.lock.job ~= job and t - old.lock.t < lockFor then
				return nil -- held by another live session: abort write
			end
			local rec = old or {}
			rec.lock = { job = job, t = t }
			rec.data = rec.data or ProfileSchema.default()
			return rec
		end)
		if not ok then
			return nil, "datastore"
		end
		if rec and rec.lock and rec.lock.job == job then
			return ProfileSchema.migrate(rec.data), nil
		end
		if attempt < self._lockRetries then
			self._wait(self._delay * attempt)
		end
	end
	return nil, "locked"
end

-- Writes data only if we still own the lock. release=true frees the lock (player left / shutdown).
-- Returns ok, reason ("datastore" | "lost-lock" | "too-large" | "encode"), info.
-- Data is sanitized first (ProfileSchema.sanitize); a record that cannot be encoded or is too large keeps the
-- previously saved data, so a bad session can never overwrite a good save.
function ProfileStore:save(key: string, data: any, release: boolean): (boolean, string?, SaveInfo)
	local job, now = self._job, self._now
	local info: SaveInfo = { issues = ProfileSchema.sanitize(data), size = 0 }
	local encOk, encoded = pcall(self._encode, data)
	local refused: string? = nil
	if not encOk or type(encoded) ~= "string" then
		refused = "encode"
	else
		info.size = #encoded
		if self._hard and info.size > self._hard then
			refused = "too-large"
		end
	end
	local owned = true
	local ok = self:_update(key, function(old)
		if old and old.lock and old.lock.job ~= job then
			owned = false
			return nil
		end
		local lock = (not release) and { job = job, t = now() } or nil
		if refused then
			if not old then
				return nil
			end
			return { data = old.data, lock = lock }
		end
		return { data = data, lock = lock }
	end)
	if not ok then
		return false, "datastore", info
	end
	if not owned then
		return false, "lost-lock", info
	end
	if refused then
		return false, refused, info
	end
	return true, nil, info
end

-- H3: reads a record without taking the lock and without writing. Returns data | nil, reason ("datastore").
function ProfileStore:peek(key: string): (any?, string?)
	local found: any = nil
	local ok = self:_update(key, function(old)
		found = old and old.data
		return nil
	end)
	if not ok then
		return nil, "datastore"
	end
	return found, nil
end

-- H3: a small value next to the profiles (which slot was used last). set = nil only reads.
function ProfileStore:pointer(key: string, set: number?): number?
	local value: number? = nil
	self:_update(key, function(old)
		value = old and tonumber(old.last)
		if set == nil or set == value then
			return nil
		end
		value = set
		return { last = set }
	end)
	return value
end

-- H3: empties a record that this server holds or nobody holds. The old data stays in `was` until something new is saved.
function ProfileStore:erase(key: string): (boolean, string?)
	local job, now, lockFor = self._job, self._now, self._lock
	local free = true
	local ok = self:_update(key, function(old)
		free = true
		if old and old.lock and old.lock.job ~= job and now() - old.lock.t < lockFor then
			free = false
			return nil
		end
		return { was = old and old.data }
	end)
	if not ok then
		return false, "datastore"
	end
	return free, if free then nil else "locked"
end

return ProfileStore
