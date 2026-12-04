--!strict
-- Types shared by WorldBuilder and ExpansionZones (kept separate to avoid a
-- require cycle).

export type Pad = { Zone: number, Part: BasePart, Forward: Vector3, Spawn: CFrame }
export type Ring = { Zone: number, Center: BasePart, Radius: number, Mult: number }
export type Belt = { Start: Vector3, Direction: Vector3, Length: number, Speed: number, Phases: { number } }
export type Snowman = { Model: Model, Home: CFrame, Down: boolean }
export type World = {
	Root: Folder,
	Pads: { Pad },
	Rings: { Ring },
	Sensors: { BasePart },
	Belts: { Belt },
	Snowmen: { [Model]: Snowman },
	Yeti: Model?,
	YetiSensor: BasePart?,
}

-- Building helpers WorldBuilder hands to ExpansionZones.
export type Kit = {
	-- Pivots a model to cf and parents it.
	Place: (model: Model, cf: CFrame, parent: Instance) -> Model,
	-- Registers an invisible part as a scoring target (kind, bonus coins, zone index).
	Sensor: (world: World, p: BasePart, kind: string, bonus: number, zone: number) -> (),
	-- Invisible, non-colliding box for Sensor.
	SensorBox: (parent: Instance, size: Vector3, cf: CFrame) -> Part,
	-- Flying combo ring (cf's LookVector is the ring normal; mult is 2, 3 or 5).
	AddRing: (world: World, parent: Instance, zone: number, cf: CFrame, radius: number, mult: number, palette: { Color3 }?) -> (),
	-- Launch pad; cf must be rotated 180° about Y so LookVector points down +Z.
	AddPad: (world: World, parent: Instance, zone: number, cf: CFrame) -> (),
	-- Tiled ground slab whose top is at origin.Y + y, from z = startZ for `length` studs.
	Ground: (parent: Instance, origin: Vector3, y: number, width: number, startZ: number, length: number, color: Color3?, material: Enum.Material?) -> (),
	AddPrompt: (parent: BasePart, action: string, object: string, name: string, distance: number?) -> ProximityPrompt,
	-- Santa (quests), Elf + stall (shop) and the zone's egg pedestal around `origin`
	-- (origin rotated 180° about Y, like the pad).
	AddNPCs: (parent: Instance, origin: CFrame, spread: number, zoneIndex: number) -> (),
	-- Portals to the previous and next zone in the back corners of `origin`.
	AddPortals: (parent: Instance, origin: CFrame, current: number, spread: number) -> (),
	ScatterTrees: (parent: Instance, origin: Vector3, y: number, xMin: number, xMax: number, zMin: number, zMax: number, count: number, rng: Random) -> (),
	ScatterGifts: (parent: Instance, origin: Vector3, y: number, around: Vector3, count: number, rng: Random) -> (),
	-- Sphere-meshed part (visual; set collide false unless it is a simple floor).
	Ellipsoid: (parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean) -> Part,
	-- Snow drifts plus a ring of snow-capped mountains out to zMax.
	AddScenery: (parent: Instance, origin: Vector3, y: number, rng: Random, snow: Color3, rock: Color3, zMax: number) -> (),
	CrystalCluster: (parent: Instance, pos: Vector3, scale: number, rng: Random) -> (),
}

return nil
