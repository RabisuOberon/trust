---------------------------
-- Engage, switch target and disengage, by AttackMode: "Command" uses the game's own commands the way a player
-- would; "Packet" sends the action packets Trust always used.
--
-- The game's /attack and /target don't take a mob id (it falls back to whatever you have targeted), so Command
-- mode first gets the mob under the cursor with a normal command:
--   * already your target           -> /attack <t>
--   * the party's battle target     -> /attack <bt> (only when Windower says <bt> IS this mob)
--   * a party member is targeting it -> /assist <them>, then /attack <t> once the cursor is on it
--   * anything else (nobody targets it - e.g. the leader has herself targeted -, a switch while engaged, a
--     slept group where several mobs are claimed): turn to face it, then the Tab key, like a player cycling
--     targets, until the cursor is on exactly that mob (at most CYCLE_TRIES presses, then a chat note: target it yourself, or use
--     AttackMode Packet). A blind /attack <bt> isn't used: with several claimed mobs it can't tell them apart.
-- @class module
-- @name attack_util

local attack_util = {}

-- true: use chat commands (AttackMode Command; the default is Packet since 2026-12-05)
function attack_util.use_commands()
    return state.AttackMode == nil or state.AttackMode.value ~= 'Packet'
end

-- the last /attack sent: {id, time}. Trust retries engages every 0.5 s, and the client shows you engaged a moment
-- after the server does - a second /attack on the same mob in that gap would disengage you again.
local last_attack = {id = nil, time = 0}
local RESEND_SECONDS = 3
local ASSIST_WAIT = 1.0      -- seconds between /assist and /attack <t>
local last_note = -1000
local CYCLE_TRIES = 12        -- Tab presses before giving up
local CYCLE_STEP = 0.2        -- seconds between presses (about a player tapping Tab; the cursor moves within a frame or two)
local FACE_WAIT = 0.3         -- after turning to face the mob, before the first press (the view swings round)
local cycling = false         -- a Tab cycle is running (retries wait for it)

local function mob_on(which)
    return windower.ffxi.get_mob_by_target(which)
end

-- true when you're engaged and already fighting this mob
function attack_util.fighting(target)
    local player_mob = windower.ffxi.get_player()
    if player_mob and player_mob.status == 1 then
        local bt = mob_on('bt')
        return bt ~= nil and bt.id == target.id
    end
    return false
end

-- the name of a party / alliance member (not you) whose target is this mob
local function member_targeting(target)
    local party = windower.ffxi.get_party()
    local me = windower.ffxi.get_player()
    if not party or not me then return nil end
    for _, member in pairs(party) do
        if type(member) == 'table' and member.mob and member.name and member.name ~= me.name
                and member.mob.target_index == target.index then
            return member.name
        end
    end
    return nil
end

local function note(text)
    if os.clock() - last_note > 10 then
        last_note = os.clock()
        windower.add_to_chat(123, 'Trust (AttackMode Command): ' .. text)
    end
end

-- Turn to face the mob, as a player turns toward it: Tab only cycles what's on screen, so a mob behind you
-- (or behind the camera) is never reached otherwise.
local function face(target)
    local me = windower.ffxi.get_mob_by_target('me')
    local mob = windower.ffxi.get_mob_by_id(target.id)
    if me and mob and me.x and mob.x then
        windower.ffxi.turn(-math.atan2(mob.y - me.y, mob.x - me.x))
    end
end

-- Press Tab (as a player cycling targets) until the cursor is on the mob, then run then_do('<t>').
local function cycle_to(target, then_do)
    local info = windower.ffxi.get_info()
    if info and info.chat_open then return false end        -- Tab would go to the chat line
    cycling = true
    local tries = 0
    local turned = false
    local function step()
        local t = mob_on('t')
        if t and t.id == target.id then
            cycling = false
            then_do('<t>')
            return
        end
        local mob = windower.ffxi.get_mob_by_id(target.id)
        local chat = windower.ffxi.get_info()
        if tries >= CYCLE_TRIES or not mob or (mob.hpp or 0) == 0 or (chat and chat.chat_open) then
            cycling = false
            note(('couldn\'t Tab to %s - target it yourself, or // trust cycle AttackMode for Packet.'):format(target.name or 'that mob'))
            return
        end
        if not turned then
            turned = true
            face(target)
            coroutine.schedule(step, FACE_WAIT)
            return
        end
        tries = tries + 1
        windower.send_command('setkey tab down; wait 0.05; setkey tab up')
        coroutine.schedule(step, CYCLE_STEP)
    end
    step()
    return true
end

-- Get the mob under your cursor, then run then_do() (now if it's already there, after /assist or Tab otherwise).
-- Returns false when there's no normal way to reach it.
local function with_cursor_on(target, then_do)
    local t = mob_on('t')
    if t and t.id == target.id then
        then_do('<t>')
        return true
    end
    local bt = mob_on('bt')
    if bt and bt.id == target.id then
        then_do('<bt>')
        return true
    end
    local who = member_targeting(target)
    if who then
        windower.chat.input('/assist ' .. who)
        coroutine.schedule(function()
            local t2 = mob_on('t')
            if t2 and t2.id == target.id then then_do('<t>') end
        end, ASSIST_WAIT)
        return true
    end
    return cycle_to(target, then_do)
end

-- Put the target cursor on a mob.
function attack_util.target(target)
    return with_cursor_on(target, function(where)
        if where == '<bt>' then windower.chat.input('/target <bt>') end
    end)
end

-- Engage a mob, or switch to it when already engaged. /attack on the mob you're already fighting would disengage,
-- so that case does nothing, and the same mob isn't sent /attack again within RESEND_SECONDS.
-- Returns true if a command went out.
function attack_util.attack(target)
    if attack_util.fighting(target) then
        return false
    end
    if cycling or (last_attack.id == target.id and os.clock() - last_attack.time < RESEND_SECONDS) then
        return false
    end
    local sent = with_cursor_on(target, function(where)
        if attack_util.fighting(target) then return end      -- engaged meanwhile (the /assist wait)
        windower.chat.input('/attack ' .. where)
    end)
    if sent then last_attack.id, last_attack.time = target.id, os.clock() end
    return sent
end

function attack_util.disengage()
    last_attack.id, last_attack.time = nil, 0
    windower.chat.input('/attack off')
end

return attack_util
