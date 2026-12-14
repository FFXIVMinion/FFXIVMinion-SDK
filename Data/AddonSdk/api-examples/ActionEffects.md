# ActionEffects

ActionEffects reads what already hit a character on the server but does not show yet: the effects
of actions whose animation has not landed (damage, heals, statuses). Add them to the HP you read to
know the HP a moment ahead. Its EffectType and HotDotTickType tables name the values of
Event.Combat.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Estimate your HP after pending hits

The effects still on their way to you and the HP they leave.

Read-only; needs a character in game. Uses `ActionEffects.GetPendingCount`, `ActionEffects.IteratePending`.

```lua
local player = Entities.GetPlayer()
local Type = ActionEffects.EffectType
local damage, healing, statuses = 0, 0, 0
for _, _, _, value, _, effectType, _, _, appliesToSource in ActionEffects.IteratePending(player) do
    if not appliesToSource then
        if effectType == Type.Damage or effectType == Type.BlockedDamage or effectType == Type.ParriedDamage then
            damage = damage + value
        elseif effectType == Type.Heal then
            healing = healing + value
        elseif effectType == Type.ApplyStatusTarget then
            statuses = statuses + 1 -- value is the Status row
        end
    end
end
local hp = math.max(0, math.min((player.Hp or 0) - damage + healing, player.MaxHp or 0))
log(string.format("Pending on you: %d effects, %d damage, %d healing, %d statuses; HP %d now, about %d after them",
    ActionEffects.GetPendingCount(player) or 0, damage, healing, statuses, player.Hp or 0, hp))
```

## Shown in recipes

- `ActionEffects.GetPendingCount(target)`: Number of effects still pending on a character: effects the game already received (and reported through Event.Combat) but has not applied to it yet. See recipe "Estimate your HP after pending hits".
- `ActionEffects.IteratePending(target)`: Use directly in a for loop to read the effects still pending on a character, for example to estimate HP after damage that is on its way. See recipe "Estimate your HP after pending hits".
