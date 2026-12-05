-- Alerts > Range: how far the target is, from the game's yes/no range answers and your position.
-- Pure Lua (no game calls), so the tests can walk it through made-up fights.
--
-- Every answer puts the target inside or outside a circle round you, so a round of answers gives a
-- ring, [lo, hi] yards centre to centre. In the open world the game gives your own position, and a
-- particle filter narrows the ring down as you move: a cloud of guesses at where the target stands,
-- each kept in proportion to how well it fits every answer so far, drifting a little in case the
-- target walks. An answer that flips while you move pins the target to that circle, so a few steps
-- turn a 5-yard ring into a number. Inside instances the game hides your position: the ring is all.
--
-- The method and its numbers come from Distance to Target (jlblancolb, MIT, see
-- THIRD_PARTY_NOTICES), measured on Forever 1.60.1: item and spell checks flip about 2.25 yards past
-- their range (the target's size), the duel and follow distances at 9.85 and 29.9 yards.
local _, ns = ...

local Estimator = {}
ns.RangeEstimator = Estimator

local huge, sqrt, abs, exp, log, cos, sin, pi =
	math.huge, math.sqrt, math.abs, math.exp, math.log, math.cos, math.sin, math.pi
local min, max = math.min, math.max

Estimator.REACH = 2.25 -- yards past its range an item's or spell's answer flips
Estimator.INTERACT = { [3] = 9.85, [4] = 29.9 } -- CheckInteractDistance index -> where it flips
Estimator.WIDE = 25 -- yards: a ring this wide says too little for a number
local SIGMA = 0.5 -- yards: how soft an answer's edge is (they vary a little)
local WANDER, RUN, RUNNING = 1, 7, 0.1 -- target movement, yards a second: usual, running; share running
local GUESSES = 200
local GAP = 1 -- seconds without a round that start the cloud over
local JUMP = 40 -- yards you can move between rounds before it starts over (a port, a mount)
local START_RING = 60 -- yards of ring at most to spread a new cloud over

--- Where an item's or spell's answer for `range` yards flips, centre to centre.
function Estimator.Edge(range)
	return range + Estimator.REACH
end

--- Narrows the ring [lo, hi] by one answer: within `outer` when `inRange`, else beyond it. A check
--- with a minimum range (`inner`, an edge too) only says something when in range: "out" could be
--- too close.
function Estimator.Narrow(lo, hi, inner, outer, inRange)
	if inner then
		if inRange then
			return max(lo, inner), min(hi, outer)
		end
		return lo, hi
	end
	if inRange then
		return lo, min(hi, outer)
	end
	return max(lo, outer), hi
end

-- The standard normal distribution's CDF (Abramowitz and Stegun 7.1.26, error under 1.5e-7).
local function Phi(z)
	local x = abs(z) / sqrt(2)
	local t = 1 / (1 + 0.3275911 * x)
	local erf = 1
		- (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592)
			* t
			* exp(-x * x)
	return z >= 0 and 0.5 * (1 + erf) or 0.5 * (1 - erf)
end
Estimator.Phi = Phi

local function Gaussian(random)
	local u = random()
	while u <= 1e-12 do
		u = random()
	end
	return sqrt(-2 * log(u)) * cos(2 * pi * random())
end

------------------------------------------------------------------------------
-- The cloud of guesses

local Cloud = {}
Cloud.__index = Cloud

local function NewCloud(random, count)
	return setmetatable(
		{ n = count or GUESSES, random = random or math.random, x = {}, y = {}, w = {}, x2 = {}, y2 = {} },
		Cloud
	)
end

-- Spreads the guesses evenly over the ring [lo, hi] round you at (px, py).
function Cloud:Reset(px, py, lo, hi)
	hi = min(hi, lo + START_RING)
	local random, n = self.random, self.n
	for i = 1, n do
		local r, a = lo + (hi - lo) * random(), 2 * pi * random()
		self.x[i], self.y[i], self.w[i] = px + r * cos(a), py + r * sin(a), 1 / n
	end
end

-- Draws a fresh cloud from the weighted one (low-variance resampling), each guess nudged a little.
function Cloud:Resample()
	local n, x, y, w, x2, y2 = self.n, self.x, self.y, self.w, self.x2, self.y2
	local step = 1 / n
	local u, sum, i = self.random() * step, w[1], 1
	for k = 1, n do
		while u > sum and i < n do
			i = i + 1
			sum = sum + w[i]
		end
		x2[k], y2[k] = x[i] + Gaussian(self.random) * 0.2, y[i] + Gaussian(self.random) * 0.2
		u = u + step
	end
	self.x, self.y, self.x2, self.y2 = x2, y2, x, y
	for k = 1, n do
		w[k] = step
	end
end

-- One round: every guess drifts (`dt` seconds of the target perhaps walking), is weighed by how well
-- it fits [lo, hi] from you at (px, py), and the cloud is redrawn once few guesses carry the weight.
-- Returns the weighted mean distance and its spread.
function Cloud:Step(px, py, dt, lo, hi)
	local n, random = self.n, self.random
	local x, y, w = self.x, self.y, self.w
	local root = sqrt(max(dt, 0.02))
	local slow, fast = WANDER * root, RUN * root
	local total = 0
	for i = 1, n do
		local drift = random() < RUNNING and fast or slow
		x[i], y[i] = x[i] + Gaussian(random) * drift, y[i] + Gaussian(random) * drift
		local dx, dy = x[i] - px, y[i] - py
		local d = sqrt(dx * dx + dy * dy)
		local fit = Phi((d - lo) / SIGMA) * (hi == huge and 1 or Phi((hi - d) / SIGMA))
		w[i] = w[i] * fit + 1e-12
		total = total + w[i]
	end
	local squares = 0
	for i = 1, n do
		w[i] = w[i] / total
		squares = squares + w[i] * w[i]
	end
	if 1 / squares < n / 2 then
		self:Resample()
		x, y = self.x, self.y
	end
	local mean, meanSquare = 0, 0
	for i = 1, n do
		local dx, dy = x[i] - px, y[i] - py
		local d = sqrt(dx * dx + dy * dy)
		mean = mean + w[i] * d
		meanSquare = meanSquare + w[i] * d * d
	end
	return mean, sqrt(max(meanSquare - mean * mean, 0))
end

------------------------------------------------------------------------------
-- One target's estimate

local Tracker = {}
Tracker.__index = Tracker

--- A tracker for one target. `random` (math.random by default) makes tests repeatable.
function Estimator.NewTracker(random, count)
	return setmetatable({ cloud = NewCloud(random, count) }, Tracker)
end

--- Forgets everything (a new target).
function Tracker:Reset()
	self.time, self.px, self.py = nil, nil, nil
	self.lo, self.hi, self.distance, self.spread = nil, nil, nil, nil
end

--- The game measured the distance (centre to centre): no guessing needed.
function Tracker:Exact(distance)
	self:Reset()
	self.lo, self.hi, self.distance, self.spread = distance, distance, distance, 0
end

--- One round of answers, the ring [lo, hi], at `now` (seconds) with you at (px, py), nil where the
--- game hides your position. Afterwards: lo, hi, and distance and spread when there's an estimate.
function Tracker:Update(now, px, py, lo, hi)
	if lo > hi then -- answers read a moment apart can disagree briefly
		lo, hi = hi, lo
	end
	self.lo, self.hi = lo, hi
	if not px or lo <= 0 or hi == huge then
		self.time, self.distance, self.spread = nil, nil, nil
		return
	end
	local dt = self.time and now - self.time or 0
	if not self.time or dt > GAP or dt < 0 or abs(px - self.px) + abs(py - self.py) > JUMP then
		self.cloud:Reset(px, py, lo, hi)
		dt = 0
	end
	local distance, spread = self.cloud:Step(px, py, dt, lo, hi)
	self.distance, self.spread = min(max(distance, lo), hi), spread
	self.time, self.px, self.py = now, px, py
end
