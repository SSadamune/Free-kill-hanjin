-- Reuse decisions for local FreeKill / 国战 / 应变 implementations.
--
-- status = "reused": a unique local implementation exists and is used by the
--                     HanJin independent card through the engine adapter.
-- status = "multiple": several local versions exist; the card remains a shell
--                     until the user chooses one.
-- status = "missing":  no local implementation was found; the card remains a
--                     shell until one is confirmed.
--
-- Summary: most base cards and implemented equipment reuse local code through
-- the engine adapter. Lord-equipment/special-trick entries without a confirmed
-- local implementation stay `missing` inert shells; no missing effect is invented.
--
-- kind = "skill"       install the named card skill at post-load; usually the
--                      upstream skill, but HanJin wrappers may add structured
--                      extra-target rules while delegating the effect
--        "equip"       copy the upstream equip card, equip skills and hooks
--        "ziqiao_skill" a HanJin skill in this package implements the effect
--        "ziqiao_equip" a HanJin equip skill in this package implements it
--        "thunder"     the existing HanJin adaptation-aware Thunder Slash
--
-- All `upstream` values are local card names; no upstream deck is imported.
local M = {}

M.cards = {
  -- Basic cards -----------------------------------------------------------
  ["ziqiao__slash"] = { status = "reused", kind = "skill", upstream = "slash", skill = "slash_skill" },
  ["ziqiao__jink"] = { status = "reused", kind = "skill", upstream = "jink", skill = "jink_skill" },
  ["ziqiao__peach"] = { status = "reused", kind = "skill", upstream = "peach", skill = "peach_skill" },
  ["ziqiao__analeptic"] = { status = "reused", kind = "skill", upstream = "analeptic", skill = "analeptic_skill" },
  ["ziqiao__fire__slash"] = { status = "reused", kind = "skill", upstream = "fire__slash", skill = "fire__slash_skill" },
  ["ziqiao__ice__slash"] = { status = "reused", kind = "ziqiao_skill", upstream = "ice__slash", skill = "ziqiao__ice_slash_skill" },
  -- All seven printed Thunder Slash positions share this identity and the HanJin
  -- adaptation-aware skill. 孤军 comes from the 势备 ♠9/♠10 slots' own metadata,
  -- not from the card type.
  ["ziqiao__thunder__slash"] = { status = "reused", kind = "thunder", upstream = "thunder__slash", skill = "ziqiao__thunder_slash_skill" },

  -- Tricks ----------------------------------------------------------------
  ["ziqiao__duel"] = { status = "reused", kind = "skill", upstream = "duel", skill = "duel_skill" },
  ["ziqiao__archery_attack"] = { status = "reused", kind = "skill", upstream = "archery_attack", skill = "archery_attack_skill", desc = false },
  ["ziqiao__amazing_grace"] = { status = "reused", kind = "skill", upstream = "amazing_grace", skill = "amazing_grace_skill" },
  ["ziqiao__god_salvation"] = { status = "reused", kind = "skill", upstream = "god_salvation", skill = "god_salvation_skill" },
  ["ziqiao__savage_assault"] = { status = "reused", kind = "skill", upstream = "savage_assault", skill = "savage_assault_skill", desc = false },
  ["ziqiao__nullification"] = { status = "reused", kind = "skill", upstream = "nullification", skill = "nullification_skill" },
  ["ziqiao__guozhan__nullification"] = { status = "reused", kind = "skill", upstream = "heg__nullification", skill = "ziqiao__guozhan__nullification_skill", desc = false },
  ["ziqiao__dismantlement"] = { status = "reused", kind = "skill", upstream = "dismantlement", skill = "dismantlement_skill" },
  ["ziqiao__snatch"] = { status = "reused", kind = "skill", upstream = "snatch", skill = "snatch_skill", desc = false },
  ["ziqiao__await_exhausted"] = { status = "reused", kind = "skill", upstream = "await_exhausted", skill = "await_exhausted_skill" },
  ["ziqiao__indulgence"] = { status = "reused", kind = "skill", upstream = "indulgence", skill = "indulgence_skill" },
  ["ziqiao__supply_shortage"] = { status = "reused", kind = "skill", upstream = "supply_shortage", skill = "supply_shortage_skill" },
  ["ziqiao__iron_chain"] = { status = "reused", kind = "skill", upstream = "iron_chain", skill = "ziqiao__iron_chain_skill", desc = false },
  ["ziqiao__foresight"] = { status = "reused", kind = "ziqiao_skill", upstream = "foresight", skill = "ziqiao__foresight_skill" },
  ["ziqiao__chasing_near"] = { status = "reused", kind = "ziqiao_skill", upstream = "chasing_near", skill = "ziqiao__chasing_near_skill", desc = false },
  ["ziqiao__unexpectation"] = { status = "reused", kind = "ziqiao_skill", upstream = "unexpectation", skill = "ziqiao__unexpectation_skill" },
  ["ziqiao__known_both"] = { status = "reused", kind = "skill", upstream = "known_both", skill = "known_both_skill", desc = false },
  ["ziqiao__befriend_attacking"] = { status = "reused", kind = "skill", upstream = "befriend_attacking", skill = "ziqiao__befriend_attacking_skill", desc = false },
  ["ziqiao__lure_tiger"] = { status = "reused", kind = "skill", upstream = "lure_tiger", skill = "ziqiao__lure_tiger_skill", desc = false },
  ["ziqiao__burning_camps"] = { status = "reused", kind = "skill", upstream = "burning_camps", skill = "burning_camps_skill" },
  ["ziqiao__alliance_feast"] = { status = "reused", kind = "skill", upstream = "alliance_feast", skill = "ziqiao__alliance_feast_skill", desc = false },
  ["ziqiao__threaten_emperor"] = { status = "reused", kind = "skill", upstream = "threaten_emperor", skill = "ziqiao__threaten_emperor_skill", desc = false },
  ["ziqiao__imperial_order"] = { status = "reused", kind = "ziqiao_skill", upstream = "imperial_order", skill = "ziqiao__imperial_order_skill", desc = false },
  ["ziqiao__fight_together"] = { status = "reused", kind = "skill", upstream = "fight_together", skill = "ziqiao__fight_together_skill", desc = false },
  ["ziqiao__collateral"] = { status = "reused", kind = "skill", upstream = "collateral", skill = "ziqiao__collateral_skill", desc = false },
  ["ziqiao__fire_attack"] = { status = "reused", kind = "skill", upstream = "fire_attack", skill = "fire_attack_skill" },
  ["ziqiao__lightning"] = { status = "reused", kind = "skill", upstream = "lightning", skill = "lightning_skill", desc = false },

  -- Lord equipment and unique special tricks without a local implementation.
  ["ziqiao__sihai_liuqian"] = { status = "reused", kind = "ziqiao_equip", upstream = "sihai_liuqian", skill = "ziqiao__sihai_liuqian_skill", desc = false },
  ["ziqiao__danggu_zhihuo"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__danggu_zhihuo_skill", desc = false },
  ["ziqiao__command_world"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__command_world_skill", desc = false },
  ["ziqiao__restore_heartland"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__restore_heartland_skill", desc = false },
  ["ziqiao__strengthen_state"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__strengthen_state_skill", desc = false },
  ["ziqiao__luanwu_chaos"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__luanwu_chaos_skill", desc = false },
  ["ziqiao__sihai_guiping"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__sihai_guiping_skill", desc = false },
  ["ziqiao__luoshui_zhishi"] = { status = "reused", kind = "ziqiao_skill",
    skill = "ziqiao__luoshui_zhishi_skill", desc = false },

  -- Weapons ---------------------------------------------------------------
  ["ziqiao__spear"] = { status = "reused", kind = "ziqiao_equip", upstream = "spear", skill = "ziqiao__spear_skill" },
  ["ziqiao__triblade"] = { status = "reused", kind = "ziqiao_equip", upstream = "triblade", skill = "ziqiao__triblade_skill", desc = false },
  ["ziqiao__five_elements_fan"] = { status = "reused", kind = "ziqiao_equip", upstream = "five_elements_fan", skill = "ziqiao__five_elements_fan_skill", desc = false },
  ["ziqiao__black_chain"] = { status = "reused", kind = "ziqiao_equip", upstream = "black_chain", skill = "ziqiao__black_chain_skill", desc = false },
  ["ziqiao__crossbow"] = { status = "reused", kind = "ziqiao_equip", upstream = "crossbow", skill = "ziqiao__crossbow_skill" },
  ["ziqiao__qinggang_sword"] = { status = "reused", kind = "equip", upstream = "qinggang_sword", desc = false },
  ["ziqiao__kylin_bow"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "kylin_bow", skill = "ziqiao__kylin_bow_skill" },
  ["ziqiao__axe"] = { status = "reused", kind = "ziqiao_equip", upstream = "axe", skill = "ziqiao__axe_skill", desc = false },
  ["ziqiao__chixiao_sword"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "chixiao_sword", skill = "ziqiao__chixiao_sword_skill", desc = false },
  ["ziqiao__shenshou_sizhao"] = { status = "reused", kind = "ziqiao_equip", upstream = "shenshou_sizhao", skill = "ziqiao__shenshou_sizhao_skill", desc = false },
  ["ziqiao__double_swords"] = { status = "reused", kind = "ziqiao_equip", upstream = "double_swords", skill = "ziqiao__double_swords_skill", desc = false },
  ["ziqiao__six_swords"] = { status = "reused", kind = "ziqiao_equip", upstream = "six_swords", skill = "ziqiao__six_swords_skill" },

  -- Armor -----------------------------------------------------------------
  ["ziqiao__vine"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "vine", skill = "ziqiao__vine_skill", desc = false },
  ["ziqiao__nioh_shield"] = { status = "reused", kind = "equip", upstream = "nioh_shield" },
  ["ziqiao__eight_diagram"] = { status = "reused", kind = "ziqiao_equip", upstream = "eight_diagram", skill = "ziqiao__eight_diagram_skill" },
  ["ziqiao__dark_armor"] = { status = "reused", kind = "ziqiao_equip", upstream = "dark_armor", skill = "ziqiao__dark_armor_skill" },
  ["ziqiao__zouyu_fan"] = { status = "reused", kind = "ziqiao_equip", upstream = "zouyu_fan", skill = "ziqiao__zouyu_fan_skill", desc = false },
  ["ziqiao__jinxiu_zhengpao"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "jinxiu_zhengpao", skill = "ziqiao__jinxiu_zhengpao_skill", desc = false },

  -- Mounts ----------------------------------------------------------------
  ["ziqiao__chitu"] = { status = "reused", kind = "equip", upstream = "chitu" },
  ["ziqiao__zixing"] = { status = "reused", kind = "equip", upstream = "zixing" },
  ["ziqiao__jingfan"] = { status = "reused", kind = "equip", upstream = "jingfan" },
  ["ziqiao__feiyun_gaihai"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "zixing", skill = "ziqiao__feiyun_gaihai_skill", desc = false },
  ["ziqiao__zhuahuangfeidian"] = { status = "reused", kind = "equip", upstream = "zhuahuangfeidian" },
  ["ziqiao__jueying"] = { status = "reused", kind = "equip", upstream = "jueying" },
  -- 双副类别坐骑：汉晋效果由本包技能实现，不套用上游单坐骑技能或安装钩子。
  ["ziqiao__linxiao_yuyu"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "jueying", skill = "ziqiao__linxiao_yuyu_skill", desc = false },

  -- Treasures -------------------------------------------------------------
  ["ziqiao__bronze_sparrow"] = { status = "reused", kind = "ziqiao_equip", upstream = "bronze_sparrow", skill = "ziqiao__bronze_sparrow_skill" },
  ["ziqiao__taigong_tactics"] = { status = "reused", kind = "ziqiao_equip", upstream = "taigong_tactics", skill = "ziqiao__taigong_tactics_skill" },
  ["ziqiao__wonder_map"] = { status = "reused", kind = "ziqiao_equip", upstream = "wonder_map", skill = "ziqiao__wonder_map_skill" },
  ["ziqiao__jade_seal"] = { status = "reused", kind = "ziqiao_equip", upstream = "jade_seal", skill = "ziqiao__jade_seal_skill", desc = false },
  ["ziqiao__wooden_ox"] = { status = "reused", kind = "ziqiao_equip", upstream = "wooden_ox", skill = "ziqiao__wooden_ox_skill" },
  ["ziqiao__zhoujun_lingbingyin"] = { status = "reused", kind = "ziqiao_equip", upstream = "zhoujun_lingbingyin", skill = "ziqiao__zhoujun_lingbingyin_skill", desc = false },
  ["ziqiao__xuehai_mowangzun"] = { status = "reused", kind = "ziqiao_equip", upstream = "xuehai_mowangzun", skill = "ziqiao__xuehai_mowangzun_skill", desc = false },
  ["ziqiao__xuwang_zhimian"] = { status = "reused", kind = "ziqiao_equip", upstream = "xuwang_zhimian", skill = "ziqiao__xuwang_zhimian_skill", desc = false },

  -- Multiple local versions: wait for the user's choice. -------------------
  ["ziqiao__drowning"] = { status = "reused", kind = "ziqiao_skill", upstream = "sa__drowning", skill = "ziqiao__drowning_skill", chosen = "A" },
  ["ziqiao__dragon_phoenix"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "dragon_phoenix", skill = "ziqiao__dragon_phoenix_skill", desc = false },
  ["ziqiao__halberd"] = { status = "reused", kind = "ziqiao_equip", upstream = "sa__halberd", skill = "ziqiao__halberd_skill", desc = false, chosen = "A" },
  ["ziqiao__blade"] = { status = "reused", kind = "ziqiao_equip", upstream = "sa__blade", skill = "ziqiao__blade_skill", desc = false, chosen = "A" },
  ["ziqiao__breastplate"] = { status = "reused", kind = "ziqiao_equip", upstream = "breastplate", skill = "ziqiao__breastplate_skill", desc = false, chosen = "B" },
  ["ziqiao__liulongcanjia"] = { status = "reused", kind = "ziqiao_equip",
    upstream = "liulongcanjia", skill = "ziqiao__liulongcanjia_skill", desc = false, chosen = "A" },
  ["ziqiao__luminous_pearl"] = { status = "reused", kind = "ziqiao_equip", upstream = "luminous_pearl", skill = "ziqiao__luminous_pearl_skill", desc = false, chosen = "A" },
  ["ziqiao__peace_spell"] = { status = "reused", kind = "ziqiao_equip", upstream = "peace_spell", skill = "ziqiao__peace_spell_skill", desc = false, chosen = "A" },
}

return M
