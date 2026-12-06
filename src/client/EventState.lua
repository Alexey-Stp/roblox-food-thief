-- EventState.lua  (ModuleScript in GameClient)
-- One listener per server-to-client state event on this client. Roblox
-- queues events that arrive before any script listens and hands them all to
-- the first connection only, so when two scripts listen to the same event
-- directly, one of them can miss the update sent as the player joins.
-- Scripts subscribe here instead: a subscriber gets the latest payload at
-- once, then every new one. Used for events more than one script needs
-- (QuestUpdate: QuestUI and LetterUI; MysteryUpdate: LetterUI and MysteryClient).

local EventState = {}

-- A tracker for one RemoteEvent. subscribe(fn) calls fn(payload) with the
-- latest payload (if any) and then with every new one. fn must not yield.
function EventState.new(remoteEvent)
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

local trackers = {} -- [event name] = tracker

-- This client's tracker for the event named eventName in Shared.Events,
-- made by the first script to ask
function EventState.get(eventName)
	if not trackers[eventName] then
		local events = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Events")
		local event = events:WaitForChild(eventName)
		-- Another script may have made it while this one waited
		trackers[eventName] = trackers[eventName] or EventState.new(event)
	end
	return trackers[eventName]
end

return EventState
