--!strict
-- Driver comfort model. Speeds are metres per second; health loss is normalized 0..1.
local M = {}
function M.score(seconds: number, speeding: number, brakes: number, damage: number, target: number): number
    local duration = math.max(seconds, 1)
    local penalties = math.min(1.5, 4 * math.max(0, speeding) / duration)
        + math.min(1.5, math.max(0, brakes) * 0.20)
        + math.min(4, math.max(0, damage) * 12)
        + math.min(1, math.max(0, duration / math.max(1, target) - 1.5))
    return math.max(1, math.min(5, math.floor(5 - penalties + 0.5)))
end
function M.tip(fare: number, stars: number): number
    local rates = {0, 0, 0.05, 0.12, 0.25}
    return math.floor(math.max(0, fare) * (rates[stars] or 0) + 0.5)
end
return M
