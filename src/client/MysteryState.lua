-- MysteryState.lua  (ModuleScript in GameClient)
-- The one MysteryUpdate listener on this client. Roblox queues events that
-- arrive before any script listens and hands them all to the first
-- connection only, so a second script listening directly could miss the
-- update sent when the player joins. LetterUI and MysteryClient subscribe
-- here instead: a subscriber gets the latest state at once, then every update.

local MysteryState = {}

-- A tracker for one RemoteEvent. subscribe(fn) calls fn(payload) with the
-- latest payload (if any) and then with every new one. fn must not yield.
function MysteryState.new(remoteEvent)
	local tracker = { latest = nil }
	local subscribers = {}

	remoteEvent.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		tracker.latest = payload
		for _, fn in ipairs(subscribers) do
			fn(payload)
		end
	end)

	function tracker.subscribe(fn)
		table.insert(subscribers, fn)
		if tracker.latest then
			fn(tracker.latest)
		end
	end

	return tracker
end

local shared = nil

-- This client's tracker for MysteryUpdate, made by the first script to ask
function MysteryState.get()
	if not shared then
		local events = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Events")
		local event = events:WaitForChild("MysteryUpdate")
		-- Another script may have made it while this one waited
		shared = shared or MysteryState.new(event)
	end
	return shared
end

return MysteryState
