local suites = { __dofile("../../../tests/buchen.lua") }
table.insert(suites, __dofile("../../../tests/fa.lua"))
table.insert(suites, __dofile("../../../tests/fa_chunzhi.lua"))
table.insert(suites, __dofile("../../../tests/fa_lingduo.lua"))
for _, suite in ipairs({ "fa_ordinary", "fa_lords_hws", "fa_lords_wqj", "fa_wild_lord" }) do
  table.insert(suites, __dofile("../../../tests/" .. suite .. ".lua"))
end
table.insert(suites, __dofile("../../../tests/zongheng_duanwei.lua"))
table.insert(suites, __dofile("../../../tests/zongheng_generals.lua"))
table.insert(suites, __dofile("../../../tests/shi_vector.lua"))
table.insert(suites, __dofile("../../../tests/nu_generals.lua"))
table.insert(suites, __dofile("../../../tests/robot_ai.lua"))
table.insert(suites, __dofile("../../../tests/robot_limited_play.lua"))
table.insert(suites, __dofile("../../../tests/robot_limited_trigger.lua"))
table.insert(suites, __dofile("../../../tests/room_records.lua"))
table.insert(suites, __dofile("../../../tests/start_roster.lua"))
table.insert(suites, __dofile("../../../tests/array_summon.lua"))
table.insert(suites, __dofile("../../../tests/console_timeout.lua"))
table.insert(suites, __dofile("../../../tests/locked_factions.lua"))
for _, file in ipairs({ "general_card_skills", "faq_core_rules", "bian_han_wei_shu", "bian_wu_qun_jin", "quan_han_wei_shu", "quan_wu_qun_jin", "shu012_jiangwei", "zhen_shi_registration", "retinue_bazhenbing", "retinue_multi_instance_baima", "retinue_multi_instance_card_finish", "retinue_multi_instance_complex", "retinue_multi_instance_remaining", "qun011_yuji", "qun024_zhangren", "jin023_malong", "wei023_zangba", "em_shu001_liubei", "em_qun010_zhangjiao", "em_wu001_sunquan", "em_wei001_caocao", "em_jin001_simayan", "em_han001_liuxie", "qiao_dual_mounts", "qiao_lord_equipment", "qiao_axe", "qiao_removed_cards", "translation_completeness", "client_active_skills", "client_query_paths", "hegemony", "faction_ban", "qiao_rules", "qiao_scenarios", "han001_liuxie", "han_standard", "han_standard_pindian", "han004_zhangrang", "han005_hejin", "han007_wangrong", "han008_fuhuanghou", "han009_fuwan", "han011_tangji", "han012_caiyong", "han016_liuchong", "han017_liuyao", "han014_zhujun", "han015_luzhi", "han019_jiping", "han022_liuyu", "han_retinues", "jin001_simayan", "jin_basic", "jin_resources", "jin_deck", "jin_adaptation", "jin_information", "jin_chain", "jin_sources", "jin_reactive", "only_as", "battle_royal", "upstream_battle_royal", "card_deck", "qiao_faction_tricks", "card_reuse", "card_resolution", "adaptation", "adaptation_display", "ignore_times", "extra_targets", "card_use_targets", "general_exchange", "commander_retinue", "guest_allegiance", "second_lord", "wild_allegiance", "standard_generals", "mode_rules", "wei_damage", "wei_support", "wei_phases", "wei_pair_hp", "wei_active", "wei_retrial", "wei_retinues", "wei017_lidian", "wu_phases", "wu_damage", "wu_support", "wu010_sunce", "wu023_chenwu_dongxi", "wei018_caohong", "wu017_jiangqin", "jin006_duyu", "jin022b_qianhong", "jin017_wanghun", "wei032_guohuai", "retinue_instances", "retinue_instance_sources", "zhen_shi_retinues", "retinue_multi_instance_triggers", "shu021_mifuren", "wu020_xusheng", "shu_conversion", "shu_effects", "shu_phases", "shu_savage", "shu_tieqi", "shu_retinues", "shu018b_feiyi", "shu019_madai", "test_support", "qun_basic", "qun_retrial", "qun_cards", "qun_dying", "qun_judgement", "qun_control", "qun_duanchang", "qun081_xurong", "qun006_dongzhuo" }) do
  table.insert(suites, __dofile("../../../tests/" .. file .. ".lua"))
end
return table.unpack(suites)
