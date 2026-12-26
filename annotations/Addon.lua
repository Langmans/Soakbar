---@meta
-- The addon's own types, for the language server only: not in the .toc.

---@class Addon: AceAddon, AceConsole-3.0, AceEvent-3.0
---@field L table<string, string> the texts in the client's language
---@field NAME string the folder's name
---@field SLASH_ALIAS string the slash command's short name
---@field isEra boolean Classic Era rather than WoW: Forever
---@field db AddonDB
---@field Log fun(category: string, text: string, problem: string?)
---@field DEFAULTS { profile: AddonProfile, global: AddonGlobal }
---@field SHIELDS AddonShield[]
---@field SLIDERS table<string, AddonSlider> by the profile's field
---@field DefaultMedium fun(kind: string): string what is used when nothing is chosen, by LibSharedMedia's name
---@field OUTLINES table<string, string>
---@field ShieldName fun(shield: AddonShield): string
---@field partyMarks table<Frame, AddonPartyMark>
---@field MakeIcon fun(button: Frame): AddonIcon
---@field MakeContainer fun(parent: Frame): AddonAuraContainer
---@field Watch fun(container: AddonAuraContainer, unit: string)
---@field AddShields fun(container: AddonAuraContainer, options: table)
---@field DropContainer fun(container: AddonAuraContainer?)
---@field ShownSpells fun(): table<number, boolean>
---@field place LibPutItTherePlace
---@field HasAuraBars fun(): boolean
---@field ARC_INSET { x: number, y: number }
---@field ArcSize fun(radius: number): number, number
---@field ArcOffset fun(radius: number): number
---@field MakeRim fun(parent: Frame): AddonArcRim
---@field MakeArc fun(parent: Frame): AddonArc
---@field DrawBox fun(frame: Frame)
---@field MOTIONS table<string, string>
---@field NO_ANIMATION string
---@field MakeFill fun(parent: Frame, along: boolean, cut: MaskTexture?): AddonFill
---@field tracker AddonTracker
---@field DevOptions? fun(self: Addon): table only in a copy straight from the repository

---@class AddonDB: AceDBObject-3.0
---@field profile AddonProfile
---@field global AddonGlobal

---@class AddonShield
---@field key string
---@field class? string whose it is
---@field name? string the text that names it, for a kind of several spells
---@field spells number[]

---@class AddonSlider
---@field name string
---@field min number
---@field max number
---@field step number

---@class AddonTracker
---@field frame Frame what Edit Mode moves
---@field gate StatusBar full once the shields take enough to show
---@field clip Frame as large as the gate's fill
---@field box Frame
---@field bar StatusBar
---@field amount FontString
---@field fill AddonFill the bar's
---@field arc AddonArc
---@field levels StatusBar[] the fills of both, one of which shows
---@field container? AddonAuraContainer the rows
---@field rim? AddonAuraContainer the line along the half circle
---@field examples AddonIcon[]

---What hangs on a party frame.
---@class AddonPartyMark
---@field holder Frame as large as the icon
---@field gate StatusBar full once there is a shield
---@field clip Frame as large as the gate's fill
---@field amount FontString
---@field container? AddonAuraContainer the icon
---@field unit? string whose shields it shows

---The game's own party frame, with MemberFrame1 and so on.
---@type table<string, Frame>?
PartyFrame = nil

---EllesmereUI's party header, its frames by number.
---@type table<number, Frame>?
ERFPartyHeader = nil

---What Forever's aura containers sort by.
---@type { Default: number, Expiration: number }
AuraContainerSortMethod = nil

---@class AddonArcRim
---@field line Texture
---@field mask MaskTexture
---@field bar StatusBar without a colour: how much of the line shows

---@class AddonArc
---@field frame Frame
---@field back Texture
---@field cut MaskTexture
---@field fill AddonFill
---@field example? AddonArcRim

---@class AddonLight
---@field art string a light of LibComeAlive
---@field seconds number in which it moves on by its own length
---@field rhythm string of LibComeAlive

---@class AddonFill
---@field bar StatusBar without a colour: how much shows
---@field mask MaskTexture as large as the bar
---@field paint Texture
---@field light Texture
---@field wild Texture the light in the flare
---@field flare LibComeAliveFlare
---@field flow LibComeAliveSlide the paint's
---@field slide LibComeAliveSlide the light's
---@field rush LibComeAliveSlide the wild one's
---@field beat? AnimationGroup
---@field beats table<string, AnimationGroup> by rhythm and speed
---@field plays table<AnimationGroup, boolean> which of them should

---@class AddonIcon
---@field button Frame
---@field icon Texture
---@field bar StatusBar the time left
---@field name FontString
---@field time FontString
---@field entrances table<string, AnimationGroup> of the example, by name

---Forever's aura container (CustomAuraContainerTemplate), as far as this addon uses it.
---@class AddonAuraContainer: Frame
---@field SetUnit fun(self: AddonAuraContainer, unit: string)
---@field SetFlowLayoutAnchorPoint fun(self: AddonAuraContainer, point: string)
---@field SetFlowLayoutGrowthDirection fun(self: AddonAuraContainer, across: number, down: number)
---@field SetFlowLayoutAxis fun(self: AddonAuraContainer, axis: number)
---@field SetEnabled fun(self: AddonAuraContainer, on: boolean)
---@field SetEditModePreviewEnabled fun(self: AddonAuraContainer, on: boolean)
---@field AddAuraGroup fun(self: AddonAuraContainer, key: string, filter: string, options: table)
---@field UpdateAllAuras fun(self: AddonAuraContainer)

---@class AddonAuraButton: Frame
---@field SetIcon fun(self: AddonAuraButton, icon: Texture)
---@field SetSpellName fun(self: AddonAuraButton, name: FontString)
---@field SetDurationText fun(self: AddonAuraButton, text: FontString)
---@field AddAuraAssignedAnimation fun(self: AddonAuraButton, group: AnimationGroup) plays each time it gets a shield
---@field SetDurationBar fun(self: AddonAuraButton, bar: StatusBar, options: { direction: number })

---@class AddonElvMedia
---@field normTex string
---@field normFont string

---@class AddonElvEngine
---@field media AddonElvMedia
---How many filter groups an aura bar has.
---@field filterMax? number
---@field GetModule fun(self: AddonElvEngine, name: string): AddonElvUnitFrames
---@field data { GetCurrentProfile: fun(self: table): string }
---@field public private { unitframe: { enable: boolean } }
---@field db { unitframe: { units: table<string, { aurabar: { friendlyFilter: { filterLists: table<string, AddonElvGroup> } } }> } }
---@field global { unitframe: { aurafilters: table<string, AddonElvFilter> } }

---@class AddonElvUnitFrames
---@field CreateAndUpdateUF fun(self: AddonElvUnitFrames, unit: string)

---@class AddonElvGroup
---@field enable boolean
---@field useBlocklist boolean
---@field blockList string an aura filter's name

---@class AddonElvSpell
---@field enable boolean
---@field priority number

---@class AddonElvFilter
---@field type string
---@field spells table<number|string, AddonElvSpell>

---@class AddonAuraBarsBefore
---@field useBlocklist boolean
---@field blockList string

---ElvUI's global: its engine in [1]; nil when it is not loaded.
---@type AddonElvEngine[]?
ElvUI = nil

---@class AddonClassColor
---@field WrapTextInColorCode fun(self: AddonClassColor, text: string): string

---@class AddonElvFrame: Frame
---@field SetTemplate fun(self: AddonElvFrame, template: string, glossTex: boolean?, ignoreUpdates: boolean?)

---@class AddonProfile
---@field mover? LibPutItThereWay
---@field shape "bar"|"arcLeft"|"arcRight"
---@field motion "alive"|"flow"|"still"
---@field speed number
---@field smooth boolean
---@field appear string
---@field radius number
---@field width number
---@field height number
---@field full number
---@field from number
---@field texture? string
---@field color number[]
---@field amount boolean
---@field font? string
---@field fontSize number
---@field outline string
---@field icons boolean
---@field names boolean
---@field iconSize number
---@field times boolean
---@field party boolean
---@field partyPlace "left"|"right"|"center"
---@field partyGap number
---@field partySize number
---@field places table<string, LibPutItThereSpot>
---@field hidden table<string, boolean>

---@class AddonGlobal
---@field auraBars table<string, table<string, AddonAuraBarsBefore>> ElvUI profile -> filter group -> what it had
---@field dev? AddonDevData

---@class AddonDevData
---@field on boolean the dev screenshots are switched on
---@field shots table<string, string> when each kind was shot, which finds its screenshot

---@class AddonCommand
---@field args string what it takes, for the list
---@field help string what it does
---@field run fun(rest: string)
