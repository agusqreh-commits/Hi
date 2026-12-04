--!nonstrict
-- Tabbed Shop UI configuration (kit by BlaineCreates), wired to North Pole Yeet!.
-- Categories map to the four kit tabs. Each item carries an `Action` that
-- ShopClient sends to the server; `Price` text is filled in live from state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local upgrades = {}
for _, u in Config.Upgrades do
	table.insert(upgrades, {
		Name = u.Name,
		Desc = u.Desc,
		Price = "",
		GamePassId = 0,
		IconType = u.IconType,
		ImageId = "",
		Action = { Kind = "Upgrade", Id = u.Id },
	})
end

local throwables = {}
for _, t in Config.Throwables do
	table.insert(throwables, {
		Name = t.Short,
		Desc = t.Perk,
		Price = "",
		GamePassId = 0,
		IconType = "Throwable:" .. t.Id,
		ImageId = "",
		Action = { Kind = "Throwable", Id = t.Id },
	})
end

local zones = {}
for _, z in Config.Zones do
	table.insert(zones, {
		Name = z.Short,
		Desc = if z.UnlockDistance > 0 then "or throw " .. z.UnlockDistance .. "m (x" .. z.CoinMult .. " Coins)" else "Starter zone",
		Price = "",
		GamePassId = 0,
		IconType = "Zone:" .. z.Index,
		ImageId = "",
		Action = { Kind = "Zone", Id = z.Index },
	})
end
table.insert(zones, {
	Name = "REBIRTH",
	Desc = "Reset for +50% forever",
	Price = "",
	GamePassId = 0,
	IconType = "Crown",
	ImageId = "",
	Action = { Kind = "Rebirth" },
})

return {
	Categories = {
		{
			Id = "Upgrades",
			Label = "UPGRADES",
			IconType = "Bolt",
			Items = upgrades,
		},
		{
			Id = "Throwables",
			Label = "THROWABLES",
			IconType = "Throwable:Present",
			Items = throwables,
		},
		{
			Id = "Pets",
			Label = "PETS",
			IconType = "Egg:Holiday",
			Items = {
				-- Name and icon follow the egg of the zone the player is in.
				{ Name = "ZONE EGG", Desc = "Best:", Price = "", GamePassId = 0, IconType = "Egg:Holiday", ImageId = "", Action = { Kind = "Egg", Id = 1 } },
				{ Name = "TRIPLE HATCH", Desc = "3 pets! Best:", Price = "", GamePassId = 0, IconType = "Egg3:Holiday", ImageId = "", Action = { Kind = "Egg", Id = 3 } },
				{ Name = "EQUIP BEST", Desc = "", Price = "EQUIP", GamePassId = 0, IconType = "Pet:IceDragon", ImageId = "", Action = { Kind = "EquipBest" } },
				{ Name = "PET SLOT", Desc = "", Price = "", GamePassId = 0, IconType = "Backpack", ImageId = "", Action = { Kind = "PetSlot" } },
			},
		},
		{
			Id = "Zones",
			Label = "ZONES",
			IconType = "Zone:3",
			Items = zones,
		},
	},
}
