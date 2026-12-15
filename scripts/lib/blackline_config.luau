--!strict
-- Blackline Private: distances in miles, payments in whole game dollars.
-- Edit with the shift ended and phone closed. Keep the same save-data key.
local METRES_PER_MILE = 1609.344
return {
    base_min = 200,
    base_max = 1000,
    per_mile = 185,
    per_estimated_minute = 0.30,
    max_payout = 4000, -- total including the passenger tip
    min_route_m = 0.5 * METRES_PER_MILE,
    max_route_m = 12 * METRES_PER_MILE,
    -- A shuffled 20-card deck: 35%, 35%, 20%, 10% of requested routes.
    ride_bands = {
        { cards = 7, lo = 0.5 * METRES_PER_MILE, hi = 2 * METRES_PER_MILE },
        { cards = 7, lo = 2 * METRES_PER_MILE, hi = 4 * METRES_PER_MILE },
        { cards = 4, lo = 4 * METRES_PER_MILE, hi = 7 * METRES_PER_MILE },
        { cards = 2, lo = 7 * METRES_PER_MILE, hi = 12 * METRES_PER_MILE },
    },
}
