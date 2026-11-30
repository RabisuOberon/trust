---------------------------
-- Condition checking the target's own name against Lua patterns (any one matching is enough), e.g.
-- TargetNameMatchCondition.new(L{" Leader$", " Commander$", "^Volte "}).
-- Unlike TargetNameCondition (the enemy's target's name), this looks at the mob itself.
-- @class module
-- @name TargetNameMatchCondition

local serializer_util = require('cylibs/util/serializer_util')

local Condition = require('cylibs/conditions/condition')
local TargetNameMatchCondition = setmetatable({}, { __index = Condition })
TargetNameMatchCondition.__index = TargetNameMatchCondition
TargetNameMatchCondition.__class = "TargetNameMatchCondition"
TargetNameMatchCondition.__type = "TargetNameMatchCondition"

function TargetNameMatchCondition.new(patterns)
    local self = setmetatable(Condition.new(), TargetNameMatchCondition)
    self.patterns = patterns or L{}
    return self
end

function TargetNameMatchCondition:is_satisfied(target_index)
    local target = target_index and windower.ffxi.get_mob_by_index(target_index)
    if not target or not target.name then
        return false
    end
    for pattern in self.patterns:it() do
        if target.name:match(pattern) then
            return true
        end
    end
    return false
end

function TargetNameMatchCondition:tostring()
    return "Target name matches "..localization_util.commas(self.patterns, 'or')
end

function TargetNameMatchCondition.description()
    return "Target name matches a pattern."
end

function TargetNameMatchCondition.valid_targets()
    return S{ Condition.TargetType.Self, Condition.TargetType.Enemy, Condition.TargetType.Ally }
end

function TargetNameMatchCondition:serialize()
    return "TargetNameMatchCondition.new(" .. serializer_util.serialize_args(self.patterns) .. ")"
end

return TargetNameMatchCondition
