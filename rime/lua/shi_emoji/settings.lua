local M = {}
local skins = {default=true, light=true, medium_light=true, medium=true,
  medium_dark=true, dark=true}
local genders = {neutral=true, female=true, male=true}

local tiers = {strict=1, general=2, divergent=3}

function M.load(config)
  local skin = config:get_string('shi_emoji/skin') or 'default'
  local gender = config:get_string('shi_emoji/gender') or 'neutral'
  assert(skins[skin], 'Invalid shi_emoji/skin: ' .. skin)
  assert(genders[gender], 'Invalid shi_emoji/gender: ' .. gender)
  local adult = config:get_bool('shi_emoji/adult')
  if adult == nil then adult = true end
  local tier = config:get_string('shi_emoji/tier') or 'general'
  assert(tiers[tier], 'Invalid shi_emoji/tier: ' .. tier)
  return {skin=skin, gender=gender, adult=adult, tier=tiers[tier],
          emoji_only=config:get_bool('shi_emoji/emoji_only') == true}
end

return M
