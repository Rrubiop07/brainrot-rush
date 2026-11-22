--!strict
-- Claude (Nov 22 2026, Ronaldo's train-station brief): the boarding queue for one platform, as plain logic (no
-- Instances, so it can be tested with made-up players and times).
-- Studio location: ReplicatedStorage.Shared.Logic.TrainQueue (ModuleScript)
--   * a train holds CAPACITY players; the countdown starts when the first player boards
--   * everyone stepping off resets it; a full train leaves at once; when the timer runs out whoever is aboard leaves
--   * depart() locks that train's passenger list and opens the next queue straight away (empty)
local TrainQueue = {}

TrainQueue.CAPACITY = 20
TrainQueue.COUNTDOWN = 30 -- seconds from the first passenger to departure

export type Queue = {
	capacity: number,
	countdown: number,
	order: { any }, -- passengers in boarding order
	aboard: { [any]: boolean },
	departsAt: number?,
	trainId: number,
}

function TrainQueue.new(capacity: number?, countdown: number?): Queue
	return {
		capacity = capacity or TrainQueue.CAPACITY,
		countdown = countdown or TrainQueue.COUNTDOWN,
		order = {},
		aboard = {},
		departsAt = nil,
		trainId = 1,
	}
end

-- Adds a passenger. False when already aboard or the train is full (they wait for the next one).
function TrainQueue.board(q: Queue, key: any, now: number): boolean
	if q.aboard[key] or #q.order >= q.capacity then
		return false
	end
	q.aboard[key] = true
	table.insert(q.order, key)
	if q.departsAt == nil then
		q.departsAt = now + q.countdown
	end
	return true
end

-- Removes a passenger who stepped off. The countdown resets when nobody is left.
function TrainQueue.leave(q: Queue, key: any): boolean
	if not q.aboard[key] then
		return false
	end
	q.aboard[key] = nil
	local i = table.find(q.order, key)
	if i then
		table.remove(q.order, i)
	end
	if #q.order == 0 then
		q.departsAt = nil
	end
	return true
end

function TrainQueue.count(q: Queue): number
	return #q.order
end

-- Should this train leave now? (full, or the timer ran out with someone aboard)
function TrainQueue.due(q: Queue, now: number): boolean
	if #q.order == 0 then
		return false
	end
	return #q.order >= q.capacity or (q.departsAt ~= nil and now >= q.departsAt)
end

-- Locks and returns this train's passengers and opens the next queue.
function TrainQueue.depart(q: Queue): ({ any }, number)
	local passengers = q.order
	local id = q.trainId
	q.order = {}
	q.aboard = {}
	q.departsAt = nil
	q.trainId += 1
	return passengers, id
end

-- What the trackers show: "WAITING" (nobody aboard) or "BOARDING", the count and the seconds left.
function TrainQueue.view(q: Queue, now: number): (string, number, number, number?)
	local n = #q.order
	if n == 0 then
		return "WAITING", 0, q.capacity, nil
	end
	return "BOARDING", n, q.capacity, math.max(0, math.ceil((q.departsAt or now) - now))
end

return TrainQueue
