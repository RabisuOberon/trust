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

-- the last /attack sent: {id, time}. Trust retries engages every 0.5 s, and the client shows you engaged a moment
-- after the server does - a second /attack on the same mob in that gap would disengage you again.
local last_attack = {id = nil, time = 0}
local RESEND_SECONDS = 3

-- true when you're engaged and already fighting this mob
function attack_util.fighting(target)
    local player_mob = windower.ffxi.get_player()
    if player_mob and player_mob.status == 1 then
        local bt = windower.ffxi.get_mob_by_target('bt')
        return bt ~= nil and bt.id == target.id
    end
    return false
end

-- Engage a mob, or switch to it when already engaged. /attack on the mob you're already fighting would disengage,
-- so that case does nothing, and the same mob isn't sent /attack again within RESEND_SECONDS.
-- Returns true if a command went out.
function attack_util.attack(target)
    if attack_util.fighting(target) then
        return false
    end
    if last_attack.id == target.id and os.clock() - last_attack.time < RESEND_SECONDS then
        return false
    end
    last_attack.id, last_attack.time = target.id, os.clock()
    windower.chat.input('/attack ' .. target.id)
    return true
end

function attack_util.disengage()
    last_attack.id, last_attack.time = nil, 0
    windower.chat.input('/attack off')
end

return attack_util
