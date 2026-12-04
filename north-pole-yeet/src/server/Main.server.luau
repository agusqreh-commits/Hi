--!strict
-- Boots North Pole Yeet!: world, player data, throwing, shop, boss.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Create remotes before any client asks for them.
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local Server = script.Parent
local WorldBuilder = require(Server.WorldBuilder)
local DataManager = require(Server.DataManager)
local ThrowService = require(Server.ThrowService)
local ShopService = require(Server.ShopService)
local BossService = require(Server.BossService)
local RewardsService = require(Server.RewardsService)
local SelfTest = require(Server.SelfTest)

local world = WorldBuilder.Build()
BossService.Init(world.Yeti)
ThrowService.Init(world)
ShopService.Init(world)
RewardsService.Init()
DataManager.Init()

print(string.format("[NorthPoleYeet] World ready: %d pads, %d rings, %d targets", #world.Pads, #world.Rings, #world.Sensors))

-- Studio only: automatic playtest report in Output (see SelfTest.luau).
SelfTest.Run(world)
