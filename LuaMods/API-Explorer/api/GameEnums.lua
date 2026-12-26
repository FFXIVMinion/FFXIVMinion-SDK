-- Named values used by game APIs and queries.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function constants(tableName, values, names)
    local children = {}
    for name in names:gmatch("%S+") do
        local value = values[name]
        assert(type(value) == "number", tableName .. " is missing " .. name)
        children[#children + 1] = {
            id = tableName .. "." .. name,
            name = name,
            kind = "integer constant",
            signature = tableName .. "." .. name .. ": integer",
            displayValue = tostring(value),
        }
    end
    return children
end

local specs = {
    { "ObjectKind", ObjectKind, "None Pc BattleNpc EventNpc Treasure Aetheryte GatheringPoint EventObj Mount Companion Retainer AreaObject HousingEventObject Cutscene MjiObject Ornament CardStand FollowMount" },
    { "ActionType", ActionType, "None Action Item EventItem EventAction GeneralAction BuddyAction MainCommand Companion CraftAction Unk10 PetAction Unk12 Mount PvPAction FieldMarker ChocoboRaceAbility ChocoboRaceItem Unk18 BgcArmyAction Ornament" },
    { "AgentModule", AgentModule, "Lobby Map Repair Shop TradeMultiple QuestJournal NpcTrade Dawn DawnStory" },
    { "InventoryType", InventoryType, InventoryApiExplorer.EnumNames },
    { "InventoryGroup", InventoryGroup, type(InventoryGroup.PremiumSaddlebags) == "number" and
        "PlayerBags Armoury Saddlebags PremiumSaddlebags Equipped" or
        "PlayerBags Armoury Saddlebags Equipped" },
    { "InventoryValue", InventoryValue, "ItemId Quantity IsHQ IsCollectable Collectability Condition Spiritbond" },
    { "Loot.RollType", Loot.RollType, "Need Greed Pass" },
    { "Loot.RollState", Loot.RollState, "UpToNeed UpToGreed UpToPass Rolled Unavailable Unknown" },
    { "Loot.RollResult", Loot.RollResult, "UnAwarded Needed Greeded Passed Awarded Unknown" },
    { "Loot.Mode", Loot.Mode, "Normal GreedOnly Unavailable LootMasterGreedOnly Unknown" },
    { "ReviveState", ReviveState, "Alive Dying Revivable Reviving" },
    { "UnlockConditionType", UnlockConditionType, [[
QuestComplete UnlockLink InstanceContentUnlocked InstanceContentCompleted EmoteUnlocked CompanionUnlocked
MountUnlocked OrnamentUnlocked FramersKitUnlocked AlwaysTrue QuestAccepted
]] },
    { "TextureLanguage", TextureLanguage, "None HQ JA EN DE FR CHS CHT KO TC" },
    { "CompanionSkill", CompanionSkill, "Defender Attacker Healer" },
    { "CompanionBardingSlot", CompanionBardingSlot, "Head Body Legs" },
    { "HotbarSlotType", HotbarSlotType, [[
Empty Action Item EventItem Emote Macro Marker CraftAction GeneralAction BuddyAction MainCommand Companion GearSet PetAction Mount
FieldMarker Recipe ChocoboRaceAbility ChocoboRaceItem ExtraCommand PvPQuickChat PvPCombo SquadronOrder PerformanceInstrument
Collection Ornament LostFindsItem Glasses PhantomAction QuickPanel
]] },
    { "PartyFinderCategory", PartyFinderCategory, [[
None DutyRoulette Dungeons Guildhests Trials Raids HighEndDuty PvP GoldSaucer Fates TreasureHunt TheHunt GatheringForays
DeepDungeons FieldOperations VariantAndCriterionDungeons Other
]] },
    { "MovementState", MovementState, "Walking Flying Diving Spectating" },
    { "TargetType", TargetType, "NonPartyPc Party Alliance Pet Enemy Minion Object" },
    { "ObjectType", ObjectType, "None NpcPart Pet Companion Player Enemy RaceChocobo LovmMinion NpcPartyMember UnknownMinionType" },
    { "CharacterMode", CharacterMode, "None Normal Dead EmoteLoop Mounted Crafting Gathering MateriaAttach AnimLock Carrying RidingPillion InPositionLoop RaceChocobo TripleTriad Lovm CustomMatch Performance" },
    { "TargetCategory", TargetCategory, "Self Party Alliance Enemy Friendly OwnPet PartyPet UnkPVP" },
    { "StatusCategory", StatusCategory, "Beneficial Detrimental Special" },
    { "CastType", CastType, "Single AoE Ground Self" },
    { "ActionCategory", ActionCategory, "AutoAttack WeaponSkill Spell Ability Item KeyItem Limit Sprint PvP" },
    { "ActionCategoryType", ActionCategoryType, "AutoAttack Weaponskill Spell Ability Item GeneralAction BuddyAction MainCommand CompanionAction CraftAction FieldMarker Mount SpecialAction LimitBreak PvPAction" },
    { "ActionValue", ActionValue, "ActionId ActionType AdjustedId SpellId CooldownGroup CurrentCharges MaxCharges AdjustedCastTime AdjustedCooldown CooldownElapsed IsOnCooldown IsHighlighted IsGroundTargeted IsInRange UseStatus IsUsable" },
    { "EntityValue", EntityValue, [[
ObjectId EntityId ObjectKind ObjectType TargetType ObjectIndex BaseId OwnerId AccountId ContentId HomeWorldId LayoutId
Distance3D PositionX PositionY PositionZ Rotation IsMoving Hp HpPercent Mp MpPercent GatheringPoints GatheringPercent
CraftingPoints CraftingPercent IsHostile InCombat ShieldValue CombatTagType CombatTaggerId IsTargetable TargetId SoftTargetId
CharacterMode MovementState IsJumping Height HitboxRadius IconId MountId ClassJobId Level CurrentWorldId Battalion Role
TransformationId OnlineStatus ClaimedById FateId EventId EventState TargetCategory Enmity IsOnScreen IsCasting
CastActionId CastActionType CastTargetId CastProgress CastInterruptible HasStatus MissingStatus NameId
]] },
    { "ValueCompare", ValueCompare, "Equal NotEqual Less LessOrEqual Greater GreaterOrEqual" },
}

local group = {
    id = "GameEnums",
    icon = Icons.Cube,
    source = "FFXIVMinion.d.lua / LuaGameEnums, ActionValue and EntityQuery",
    summary = "Named values used by game APIs and queries.",
    members = {},
}

for _, spec in ipairs(specs) do
    group.members[#group.members + 1] = {
        id = spec[1],
        name = spec[1],
        kind = "read-only table",
        signature = spec[1] .. ": Api." .. spec[1],
        summary = spec[1] == "ActionValue" and "Fields for ActionQuery:Add." or
            (spec[1] == "EntityValue" and "Fields for EntityQuery:Add." or
            (spec[1] == "ValueCompare" and "Comparisons for EntityQuery:Add." or nil)),
        children = constants(spec[1], spec[2], spec[3]),
    }
end

ApiExplorerRegistry.Register(group)
end
