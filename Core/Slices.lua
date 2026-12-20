-- Slices.lua: long work done a few milliseconds a frame, so the game never freezes for it.

local _, ns = ...

local Slices = {}
ns.Slices = Slices

local BUDGET = 5

local jobs = {}
local inJob, waiting, started = false, false, 0

function Slices.Pause()
    if inJob and debugprofilestop() - started > BUDGET then coroutine.yield() end
end

local function DropJobs(gone)
    for i = #jobs, 1, -1 do
        if gone(jobs[i]) then table.remove(jobs, i) end
    end
end

local Step
local function NextFrame()
    if waiting or not jobs[1] then return end
    waiting = true
    C_Timer.After(0, Step)
end

function Step()
    waiting = false
    local job = jobs[1]
    if not job then return end
    inJob, started = true, debugprofilestop()
    local ok, result = coroutine.resume(job.thread)
    inJob = false
    if coroutine.status(job.thread) == "dead" then
        DropJobs(function(j) return j == job end)
        if not ok then geterrorhandler()(result) end
        xpcall(function() job.done(ok and result or nil) end, geterrorhandler())
    end
    NextFrame()
end

-- Redraw only in done, never in work: Lua 5.1 can't pause inside a frame's callback.
function Slices.Run(id, work, done)
    DropJobs(function(j) return j.id == id end)
    jobs[#jobs + 1] = { id = id, thread = coroutine.create(work), done = done }
    NextFrame()
end
