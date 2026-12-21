-- Fake third-party addons: Auctionator's public API.
local Module = {}

function Module.Install(world, env)
	local options = world.options
	world.auction = {} -- itemID -> minimum buyout (copper)
	world.auctionAge = {} -- itemID -> days since the price was seen
	world.vendorCache = {} -- itemID -> unit price Auctionator saw at a merchant
	world.auctionatorCallbacks = {}
	world.ahSearches = {} -- what MultiSearchAdvanced was asked for
	-- Auctionator's settings (Auctionator.Config), by option name.
	world.auctionatorConfig = { crafting_info_show = true }
	if options.auctionator ~= false then
		world.loadedAddons.Auctionator = true
		local function Caller(callerID)
			assert(callerID == "TimmyUI", "Auctionator callerID must be the addon name")
		end
		env.Auctionator = {
			Config = {
				Options = { CRAFTING_INFO_SHOW = "crafting_info_show" },
				Get = function(name)
					return world.auctionatorConfig[name]
				end,
				Set = function(name, value)
					world.auctionatorConfig[name] = value
				end,
			},
			API = {
				v1 = {
					GetAuctionPriceByItemID = function(callerID, itemID)
						Caller(callerID)
						return world.auction[itemID]
					end,
					GetAuctionAgeByItemID = function(callerID, itemID)
						Caller(callerID)
						return world.auctionAge[itemID]
					end,
					GetVendorPriceByItemID = function(callerID, itemID)
						Caller(callerID)
						return world.vendorCache[itemID]
					end,
					RegisterForDBUpdate = function(callerID, callback)
						Caller(callerID)
						world.auctionatorCallbacks[#world.auctionatorCallbacks + 1] = callback
					end,
					-- Like Auctionator: refuses unless the auction house is open.
					MultiSearchAdvanced = function(callerID, terms)
						assert(callerID == "Grey Tools", "the name people see on Auctionator's list")
						if not (env.AuctionHouseFrame and env.AuctionHouseFrame:IsShown()) then
							error("Auction house is not open")
						end
						world.ahSearches[#world.ahSearches + 1] = terms
					end,
				},
			},
		}
	end
end

--- Simulates Auctionator finishing a scan (its callbacks run synchronously).
function Module.ScanFinished(world)
	for _, callback in ipairs(world.auctionatorCallbacks) do
		callback()
	end
end

return Module
