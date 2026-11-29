---------------------------
-- Engage, switch target and disengage, by AttackMode: "Command" types /attack, /target like a player would
-- (Windower takes a mob id as the target); "Packet" sends the action packets Trust always used.
-- @class module
-- @name attack_util

local attack_util = {}

-- true: use chat commands (AttackMode Command, the default)
function attack_util.use_commands()
    return state.AttackMode == nil or state.AttackMode.value ~= 'Packet'
end

-- Put the target cursor on a mob.
function attack_util.target(target)
    windower.chat.input('/target ' .. target.id)
end

-- Engage a mob, or switch to it when already engaged. /attack on the mob you're already fighting would disengage,
-- so that case does nothing.
function attack_util.attack(target)
    local player_mob = windower.ffxi.get_player()
    if player_mob and player_mob.status == 1 then
        local bt = windower.ffxi.get_mob_by_target('bt')
        if bt and bt.id == target.id then
            return
        end
    end
    windower.chat.input('/attack ' .. target.id)
end

function attack_util.disengage()
    windower.chat.input('/attack off')
end

return attack_util
