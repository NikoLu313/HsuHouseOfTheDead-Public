extends RefCounted

const WORLDS := ["末班車站", "古堡血月", "深海沉城", "紙城夜渡", "無字印刷所"]
const FINAL_STAGE := 12
const FINAL_FORMS := ["type_picker", "four_arm", "final_press"]

# 舊版首領保留五格步行圖，可混入屍潮。臉部座標以 176px 高的單格為基準。
const WALKING_BOSSES := {
	"midnight_walker": {"sheet": preload("res://assets/actors/boss.png"), "face_px": Vector2i(78, 53)},
	"semaphore_walker": {"sheet": preload("res://assets/actors/semaphore_chief.png"), "face_px": Vector2i(104, 77)}
}

const MOBS := {
	"paper_attendant": {"name": "紙紮侍從", "description": "侍從把名字寫在袖口裡。袖子一翻，就輪到你上船。", "face_px": Vector2i(100, 43), "sheet": preload("res://assets/actors/paper_attendant.png"),
		"threat": preload("res://assets/actors/threat/paper_attendant.png")},
	"lantern_fish": {"name": "魚燈鬼", "description": "魚尾撥動時，紙肚裡的火芯跟著呼吸。牠在石坪上游，從不碰水。", "face_px": Vector2i(134, 83), "sheet": preload("res://assets/actors/lantern_fish.png"),
		"threat": preload("res://assets/actors/threat/lantern_fish.png")},
	"straw_ghost": {"name": "蓑衣鬼", "description": "斗笠裡一直在下雨。蓑衣拖過乾燥的石板，留下一串水印。", "face_px": Vector2i(105, 66), "sheet": preload("res://assets/actors/straw_ghost.png"),
		"threat": preload("res://assets/actors/threat/straw_ghost.png")},
	"geta_boat": {"name": "木屐紙船", "description": "船艙裡一個人也沒有。岸邊卻響起兩隻木屐上岸的聲音。", "face_px": Vector2i(130, 115), "sheet": preload("res://assets/actors/geta_boat.png"),
		"threat": preload("res://assets/actors/threat/geta_boat.png")},
	"hopping_corpse": {"name": "跳屍", "description": "額頭的符紙隨著跳步掀起，兩手平伸，袖裡塞滿灰白的紙錢。", "face_px": Vector2i(92, 47), "sheet": preload("res://assets/actors/hopping_corpse.png"),
		"threat": preload("res://assets/actors/threat/hopping_corpse.png")},
	"string_doll": {"name": "吊線紙偶", "description": "一雙手腕先被吊起來，膝蓋才追上去。紅線的另一頭藏在屋脊後。", "face_px": Vector2i(98, 31), "sheet": preload("res://assets/actors/string_doll.png"),
		"threat": preload("res://assets/actors/threat/string_doll.png")},
	"bamboo_hound": {"name": "竹骨紙犬", "description": "竹篾紮成的細腿沿著水溝飛奔，尖耳一折就聽見紙張撕開的聲音。", "face_px": Vector2i(135, 79), "sheet": preload("res://assets/actors/bamboo_hound.png"),
		"threat": preload("res://assets/actors/threat/bamboo_hound.png")},
	"umbrella_granny": {"name": "收傘婆", "description": "她總朝著沒下雨的那一側撐傘。傘一收，底下就多了一個影子。", "face_px": Vector2i(130, 65), "sheet": preload("res://assets/actors/umbrella_granny.png"),
		"threat": preload("res://assets/actors/threat/umbrella_granny.png")},
	"red_sleeve": {"name": "垂袖紅偶", "description": "紙腳停住了，兩管紅袖還在往前走。袖口繡著一對反過來的喜字。", "face_px": Vector2i(96, 43), "sheet": preload("res://assets/actors/red_sleeve.png"),
		"threat": preload("res://assets/actors/threat/red_sleeve.png")},
	"ash_ghost": {"name": "香灰鬼", "description": "香腳熄滅，灰燼聚成兩肩。它循著磚縫，一步步走回香爐。", "face_px": Vector2i(110, 55), "sheet": preload("res://assets/actors/ash_ghost.png"),
		"threat": preload("res://assets/actors/threat/ash_ghost.png")},
	"drum_child": {"name": "空面鼓童", "description": "腰鼓上繃著一張沒有五官的臉。最後一聲鼓響，祠裡的轎子就動了。", "face_px": Vector2i(97, 45), "sheet": preload("res://assets/actors/drum_child.png"),
		"threat": preload("res://assets/actors/threat/drum_child.png")},
	"hollow_lion": {"name": "空心紙獅", "description": "紙獅探頭尋找舞獅的人。兩隻紙爪踏過門檻，獅頭底下空蕩蕩的。", "face_px": Vector2i(112, 99), "sheet": preload("res://assets/actors/hollow_lion.png"),
		"threat": preload("res://assets/actors/threat/hollow_lion.png")},
	"ticket_punch": {"name": "剪票員", "description": "鉗口剪出一排票孔，沿月臺追打逃票的人。", "face_px": Vector2i(96, 49), "sheet": preload("res://assets/actors/ticket_punch.png")},
	"guard": {"name": "巡月臺警衛", "description": "提起警棍巡過月臺黃線，身形從詞牌後逼近。", "face_px": Vector2i(101, 45), "sheet": preload("res://assets/actors/guard.png")},
	"porter": {"name": "拖箱搬運工", "description": "拖著沉箱橫越月臺，轉身時箱輪仍在打滑。", "face_px": Vector2i(42, 47), "sheet": preload("res://assets/actors/porter.png")},
	"signal": {"name": "搖燈號誌員", "description": "搖著信號燈，沿最後一節車廂靠近。", "face_px": Vector2i(91, 49), "sheet": preload("res://assets/actors/signal.png")},
	"door_puppet": {"name": "夾門傀儡", "description": "開闔的車門就是胸腔，折臂像兩扇夾門。", "face_px": Vector2i(92, 77), "sheet": preload("res://assets/actors/door_puppet.png")},
	"stoker": {"name": "爐火司機", "description": "制服裡透出爐火，煤鏟隨腳步擺動。", "face_px": Vector2i(92, 70), "sheet": preload("res://assets/actors/stoker.png")},
	"abacus": {"name": "算盤售票鬼", "description": "算珠在胸前來回撞擊，長指忙著補算票款。", "face_px": Vector2i(99, 64), "sheet": preload("res://assets/actors/abacus.png")},
	"flip_board": {"name": "翻牌報站鬼", "description": "方形身體的站名牌不斷翻動，側邊露出搖柄。", "face_px": Vector2i(107, 87), "sheet": preload("res://assets/actors/flip_board.png")},
	"lost_property": {"name": "長臂失物招領員", "description": "從招領櫃伸出的長臂掛滿失主的物件。", "face_px": Vector2i(110, 61), "sheet": preload("res://assets/actors/lost_property.png")},
	"hound": {"name": "枯瘦獵犬", "description": "皮包骨的灰犬貼地奔跑，破項圈拖著短鏈。", "face_px": Vector2i(139, 119), "sheet": preload("res://assets/actors/hound.png")},
	"trapper": {"name": "捕獸夾僕役", "description": "垂下的兜帽遮住雙眼，手腕拎著張開的捕獸夾。", "face_px": Vector2i(98, 87), "sheet": preload("res://assets/actors/trapper.png")},
	"archer": {"name": "披狼皮的弩手", "description": "狼皮兜帽裡藏著弩手，披毛隨步伐擺動。", "face_px": Vector2i(112, 73), "sheet": preload("res://assets/actors/archer.png")},
	"footman": {"name": "銀盤侍僕", "description": "瘦高的侍僕托著銀製餐罩，另一手收攏白巾。", "face_px": Vector2i(105, 61), "sheet": preload("res://assets/actors/footman.png")},
	"candle_dancer": {"name": "燭首舞者", "description": "燭芯是她的頭，舞鞋轉過時火焰也跟著傾斜。", "face_px": Vector2i(96, 41), "sheet": preload("res://assets/actors/candle_dancer.png")},
	"hoop_spider": {"name": "裙撐蜘蛛", "description": "緞帶和蕾絲底下只有尖足，紅眼藏在裙撐下緣。", "face_px": Vector2i(99, 132), "sheet": preload("res://assets/actors/hoop_spider.png")},
	"bat_monk": {"name": "倒掛蝠僧", "description": "披著修道袍倒掛移動，翅膀間垂下一串念珠。", "face_px": Vector2i(98, 111), "sheet": preload("res://assets/actors/bat_monk.png")},
	"bell_bearer": {"name": "扛鐘苦役", "description": "背架吊著沉鐘，苦役每踏一步，鐘口便偏向一側。", "face_px": Vector2i(127, 88), "sheet": preload("res://assets/actors/bell_bearer.png")},
	"gargoyle": {"name": "石翼滴水獸", "description": "石雕從基座甦醒，展開石翼後向前躍進。", "face_px": Vector2i(131, 73), "sheet": preload("res://assets/actors/gargoyle.png")},
	"crab_sailor": {"name": "蟹鉗水手", "description": "硬殼鉗取代雙手，制服肩頭長滿藤壺。", "face_px": Vector2i(110, 60), "sheet": preload("res://assets/actors/crab_sailor.png")},
	"buoy_watch": {"name": "浮標頭巡夜人", "description": "生鏽的浮標代替了頭，巡夜時只看得見籠燈。", "face_px": Vector2i(101, 76), "sheet": preload("res://assets/actors/buoy_watch.png")},
	"net_vendor": {"name": "披網魚販", "description": "拖網蓋住肩背，魚簍隨腳步晃動。", "face_px": Vector2i(98, 76), "sheet": preload("res://assets/actors/net_vendor.png")},
	"shell_fiddler": {"name": "貝殼提琴手", "description": "扇貝殼帽罩住半張臉，弓弦奏著沉船的曲子。", "face_px": Vector2i(97, 54), "sheet": preload("res://assets/actors/shell_fiddler.png")},
	"jelly_puppet": {"name": "水母吊偶", "description": "水母傘下懸著細長偶肢，動作受頭頂吊線牽引。", "face_px": Vector2i(99, 70), "sheet": preload("res://assets/actors/jelly_puppet.png")},
	"hollow_diver": {"name": "空盔潛水員", "description": "銅盔的玻璃窗裡一片漆黑，靴子卻仍在踏步。", "face_px": Vector2i(103, 52), "sheet": preload("res://assets/actors/hollow_diver.png")},
	"angler": {"name": "提燈鮟鱇", "description": "魚鰭支起身子，發亮的誘餌勾著一盞提燈。", "face_px": Vector2i(92, 80), "sheet": preload("res://assets/actors/angler.png")},
	"shell_guard": {"name": "螺旋殼守衛", "description": "身後的螺旋殼幾乎蓋過整副盔甲，長矛探在前方。", "face_px": Vector2i(87, 101), "sheet": preload("res://assets/actors/shell_guard.png")},
	"glass_crawler": {"name": "玻璃眼攀牆怪", "description": "兩枚玻璃眼反射塔光，細長四肢沿著石壁攀行。", "face_px": Vector2i(122, 119), "sheet": preload("res://assets/actors/glass_crawler.png")}
}

const BOSSES := {
	"ticket_maw": {
		"name": "吞票獸", "intro": "首領現身　吞票獸", "recoil": "吞票獸受傷",
		"finish": "吞票獸倒下", "attack_name": "遭到撲咬", "timer": "撲咬倒數",
		"description": "帶齒的閘口咬著末班車票。搶在牠合嘴前打完票根上的一句話。",
		"stance": preload("res://assets/boss/ticket_maw.jpg"), "hit": preload("res://assets/boss/ticket_maw_hurt.jpg"),
		"attack": preload("res://assets/boss/ticket_maw_bite.jpg")
	},
	"signal_chief": {
		"name": "閉塞號誌官", "intro": "沿著臂木讀完隧道裡的電文", "recoil": "號誌官失衡",
		"finish": "閉塞解除", "attack_name": "臂木掃擊", "timer": "號令",
		"description": "紅白臂木連動轉轍桿。臂木每落下一次，隧道就送來下一句電文。",
		"stance": preload("res://assets/boss/signal_chief.png"), "hit": preload("res://assets/boss/signal_chief_hurt.png"),
		"attack": preload("res://assets/boss/signal_chief_attack.png")
	},
	"midnight_master": {
		"name": "午夜站長", "intro": "每句首字撥回時針", "recoil": "鐘面龜裂",
		"finish": "禁用出口已開啟", "attack_name": "午夜鐘響", "timer": "封站倒數",
		"description": "站長的臉是一座黃銅鐘。每句打完首字可撥回 1.5 秒，鍵盤隨鐘聲落下。",
		"stance": preload("res://assets/boss/midnight_master.png"), "hit": preload("res://assets/boss/midnight_master_hurt.png"),
		"attack": preload("res://assets/boss/midnight_master_attack.png")
	},
	"wolf_king": {
		"name": "斷鏈狼王", "intro": "斷鏈聲響起，讀出雪地裡的追獵記錄", "recoil": "鐵門脫手",
		"finish": "城門的鎖鏈斷開", "attack_name": "狼爪猛撲", "timer": "猛撲",
		"description": "狼王低伏在斷門下，鐵鏈響起時，追獵記錄浮現在雪地上。",
		"stance": preload("res://assets/boss/wolf_king.jpg"), "hit": preload("res://assets/boss/wolf_king_hurt.jpg"),
		"attack": preload("res://assets/boss/wolf_king_attack.jpg")
	},
	"countess": {
		"name": "白面伯爵夫人", "intro": "她請你讀出銀盤上的邀請函", "recoil": "銀器散落",
		"finish": "宴桌翻倒", "attack_name": "宴桌橫掃", "timer": "上菜",
		"description": "象牙面具下的寬裙藏著宴桌。銀盤下壓著一封宴會邀請函。",
		"stance": preload("res://assets/boss/countess.jpg"), "hit": preload("res://assets/boss/countess_hurt.jpg"),
		"attack": preload("res://assets/boss/countess_attack.jpg")
	},
	"blood_duke": {
		"name": "血月大公", "intro": "雙翼遮月，鐘樓上飄下一封密令", "recoil": "月翼破綻",
		"finish": "血月落下", "attack_name": "翼尖襲來", "timer": "合翼",
		"description": "大公翼尖如鐘針。他在鐘響前展翼，月光照出密令上的字。",
		"stance": preload("res://assets/boss/blood_duke.jpg"), "hit": preload("res://assets/boss/blood_duke_hurt.jpg"),
		"attack": preload("res://assets/boss/blood_duke_attack.jpg")
	},
	"anchor_captain": {
		"name": "沉錨船長", "intro": "打完首字拉緊錨鏈，爭取兩秒", "recoil": "錨鏈纏身",
		"finish": "沉錨墜海", "attack_name": "船錨橫掃", "timer": "落錨",
		"description": "一條手臂化為沉錨。每題完成第一字可讓錨鏈卡住兩秒。",
		"stance": preload("res://assets/boss/anchor_captain.jpg"), "hit": preload("res://assets/boss/anchor_captain_hurt.jpg"),
		"attack": preload("res://assets/boss/anchor_captain_attack.jpg")
	},
	"tide_diva": {
		"name": "溺潮歌后", "intro": "趁退潮讀完沉船劇院的四句潮歌", "recoil": "歌聲中斷",
		"finish": "海水退下舞臺", "attack_name": "潮聲反撲", "timer": "潮歌",
		"description": "水母裙下伸出潮汐觸鬚。潮歌分成四句，每唱完一句海水便退下一層。",
		"stance": preload("res://assets/boss/tide_diva.jpg"), "hit": preload("res://assets/boss/tide_diva_hurt.jpg"),
		"attack": preload("res://assets/boss/tide_diva_attack.jpg")
	},
	"lamp_keeper": {
		"name": "萬眼守燈人", "intro": "順著燈光讀完海底航誌", "recoil": "眼燈閉合",
		"finish": "霧裡有船來接我。", "attack_name": "眼燈直照", "timer": "熄燈",
		"description": "油衣底下閃著微光。手燈照亮最後一頁航誌，讀完才能讓船返航。",
		"stance": preload("res://assets/boss/lamp_keeper.jpg"), "hit": preload("res://assets/boss/lamp_keeper_hurt.jpg"),
		"attack": preload("res://assets/boss/lamp_keeper_attack.jpg")
	},
	"soul_lantern": {
		"name": "引魂魚燈", "intro": "順著魚腹的燈火，讀完渡船上的留言", "recoil": "竹骨折斷",
		"finish": "只剩這盞燈，還在等我。", "attack_name": "魚口合攏", "timer": "吞燈",
		"description": "倒扣的船身露出一排竹骨。魚嘴每吸一口氣，水上就少一盞燈。",
		"stance": preload("res://assets/boss/soul_lantern.jpg"), "hit": preload("res://assets/boss/soul_lantern.jpg"),
		"attack": preload("res://assets/boss/soul_lantern.jpg")
	},
	"shadow_cutter": {
		"name": "剪影匠", "intro": "讀完屏風上的四行字，找回自己的影子", "recoil": "紙縫透光",
		"finish": "老匠剪走了我的影子。", "attack_name": "影手合攏", "timer": "裁影",
		"description": "老匠坐在燈下，雙手一動也不動。屏風上的影子卻伸出五根手指。",
		"stance": preload("res://assets/boss/shadow_cutter.jpg"), "hit": preload("res://assets/boss/shadow_cutter.jpg"),
		"attack": preload("res://assets/boss/shadow_cutter.jpg")
	},
	"vermilion_palanquin": {
		"name": "朱轎娘", "intro": "每讀完一句，花轎就落下一角", "recoil": "轎腳落地",
		"finish": "轎裡沒有新娘，只有我的名字。", "attack_name": "轎簾撲面", "timer": "起轎",
		"description": "四把轎槓沒有一個人抬。紅簾撩開，裡頭擱著一張反寫名字的紙。",
		"stance": preload("res://assets/boss/vermilion_palanquin.jpg"), "hit": preload("res://assets/boss/vermilion_palanquin.jpg"),
		"attack": preload("res://assets/boss/vermilion_palanquin.jpg")
	},
	"type_picker": {
		"name": "揀字人", "intro": "「這個字，你還打得出來嗎？」", "recoil": "鉛字卡入印床",
		"finish": "字盤從老人背後展開", "attack_name": "壓桿落下", "timer": "壓桿",
		"description": "歪眼鏡下，老人捏起最後一枚鉛字。每打一字便有一枚鉛字落入字框。",
		"stance": preload("res://assets/boss/type_picker.jpg"), "hit": preload("res://assets/boss/type_picker_hurt.jpg"),
		"attack": preload("res://assets/boss/type_picker_attack.jpg")
	},
	"four_arm": {
		"name": "四臂排字偶", "intro": "兩臂展開排字尺，兩張詞牌自選先後", "recoil": "四臂纏結",
		"finish": "老人鑽進印床胸口", "attack_name": "字盤合攏", "timer": "壓印",
		"description": "兩條排字尺化作額外的手。兩牌分批亮起，用不同首鍵選擇順序，共用倒數。",
		"stance": preload("res://assets/boss/four_arm.jpg"), "hit": preload("res://assets/boss/four_arm_hurt.jpg"),
		"attack": preload("res://assets/boss/four_arm_attack.jpg")
	},
	"final_press": {
		"name": "終印機甲", "intro": "老人拉下雙桿，紅色飛輪起轉", "recoil": "傳動輪被字模卡住",
		"finish": "巨掌落下，出紙口吐出回程車票", "attack_name": "活字掌壓印", "timer": "飛輪",
		"description": "胸口黃燈照著駕駛，肩後是印床飛輪。把字模卡進傳動輪，最後輸入「回程」。",
		"stance": preload("res://assets/boss/final_press.jpg"), "hit": preload("res://assets/boss/final_press_hurt.jpg"),
		"attack": preload("res://assets/boss/final_press_attack.jpg")
	}
}

# ground_edge samples the far edge of walkable artwork from left to right
# at eighths of the image width. Values are fractions of image height from the top.
const STAGES := [
	{
		"id": "platform", "entrance": "train", "name": "候車月臺", "code": "1-1", "world": 0, "stop": 1,
		"landings": [0.13, 0.19, 0.26, 0.335, 0.40, 0.49, 0.555, 0.62, 0.705, 0.79, 0.86],
		# 車站三景依各自長椅、車門與售票窗校準後排身高，兩種玩法共用。
		"approach_seconds": 25.0, "rear_distance": 16.5, "rear_scale": 1.50, "entry_width": 0.40,
		"ground_edge": [0.48, 0.43, 0.42, 0.42, 0.4, 0.37, 0.38, 0.405, 0.43],
		"group_size": 2, "group_interval": 5.0, "long_words": 1, "boss_seconds_per_key": 0.96,
		"kinds": ["ticket_punch","guard","porter"], "boss_id": "ticket_maw",
		"boss": "吞票獸", "picture": preload("res://assets/station/platform.jpg"),
		"description": "末班車終點，雨棚下的雙扇門正要打開。"
	},
	{
		"id": "last-train", "name": "末班列車", "code": "1-2", "world": 0, "stop": 2,
		"landings": [0.14, 0.205, 0.25, 0.32, 0.37, 0.465, 0.52, 0.61, 0.68, 0.75, 0.86],
		"approach_seconds": 22.5, "rear_distance": 16.7, "rear_scale": 1.40, "entry_width": 0.37,
		"ground_edge": [0.43, 0.4, 0.37, 0.35, 0.32, 0.31, 0.3, 0.32, 0.34],
		"group_size": 2, "group_interval": 4.2, "long_words": 2, "boss_seconds_per_key": 0.88,
		"kinds": ["signal","door_puppet","stoker"], "boss_id": "signal_chief",
		"boss": "閉塞號誌官", "picture": preload("res://assets/station/last_train.jpg"),
		"description": "紅色臂木橫在鐵軌前，末班車等候放行令。"
	},
	{
		"id": "ticket-hall", "name": "售票大廳", "code": "1-3", "world": 0, "stop": 0,
		"landings": [0.13, 0.20, 0.27, 0.325, 0.39, 0.48, 0.55, 0.63, 0.705, 0.78, 0.85],
		"approach_seconds": 21.0, "rear_distance": 16.5, "rear_scale": 1.46, "entry_width": 0.37,
		"ground_edge": [0.4, 0.38, 0.37, 0.36, 0.34, 0.32, 0.32, 0.36, 0.39],
		"group_size": 2, "group_interval": 3.2, "long_words": 3, "boss_seconds_per_key": 0.5,
		"kinds": ["abacus","flip_board","lost_property"], "boss_id": "midnight_master",
		"boss": "午夜站長", "picture": preload("res://assets/station/ticket_hall.jpg"),
		"description": "時刻表翻到午夜，售票窗後亮起一盞燈。"
	},
	{
		"id": "gate", "entrance": "carriage", "name": "城門獵場", "code": "2-1", "world": 1, "stop": 3,
		"landings": [0.13, 0.195, 0.26, 0.34, 0.42, 0.51, 0.568, 0.636, 0.71, 0.785, 0.86],
		"approach_seconds": 20.9, "rear_distance": 8.95, "entry_width": 0.22,
		"ground_edge": [0.82, 0.74, 0.685, 0.655, 0.645, 0.655, 0.68, 0.735, 0.82],
		"group_size": 3, "group_interval": 4.4, "long_words": 3, "boss_seconds_per_key": 0.79,
		"kinds": ["hound","trapper","archer"], "boss_id": "wolf_king",
		"boss": "斷鏈狼王", "picture": preload("res://assets/worlds/gate.jpg"),
		"description": "冷霧貼著護城河，斷鏈在鐵門後刮過石板。"
	},
	{
		"id": "banquet", "name": "古堡宴廳", "code": "2-2", "world": 1, "stop": 4,
		"landings": [0.14, 0.20, 0.26, 0.32, 0.37, 0.47, 0.54, 0.615, 0.69, 0.77, 0.86],
		"approach_seconds": 20.8, "rear_distance": 9.75, "entry_width": 0.21,
		"ground_edge": [0.8, 0.66, 0.615, 0.585, 0.58, 0.585, 0.615, 0.66, 0.8],
		"group_size": 3, "group_interval": 3.8, "long_words": 4, "boss_seconds_per_key": 0.76,
		"kinds": ["footman","candle_dancer","hoop_spider"], "boss_id": "countess",
		"boss": "白面伯爵夫人", "picture": preload("res://assets/worlds/banquet.jpg"),
		"description": "長桌退到紅毯兩側，空著的主位傳來餐盤碰撞聲。"
	},
	{
		"id": "belfry", "name": "血月鐘樓", "code": "2-3", "world": 1, "stop": 5,
		"landings": [0.135, 0.20, 0.28, 0.34, 0.395, 0.48, 0.55, 0.64, 0.715, 0.79, 0.86],
		"approach_seconds": 20.6, "rear_distance": 8.95, "entry_width": 0.30,
		"ground_edge": [0.74, 0.695, 0.66, 0.65, 0.65, 0.65, 0.66, 0.695, 0.74],
		"group_size": 3, "group_interval": 3.3, "long_words": 4, "boss_seconds_per_key": 0.75,
		"kinds": ["bat_monk","bell_bearer","gargoyle"], "boss_id": "blood_duke",
		"boss": "血月大公", "picture": preload("res://assets/worlds/belfry.jpg"),
		"description": "銅鐘懸在露臺上，翼尖正好遮住血色月輪。"
	},
	{
		"id": "wharf", "entrance": "submarine", "name": "沉沒港灣", "code": "3-1", "world": 2, "stop": 6,
		"landings": [0.14, 0.215, 0.312, 0.4, 0.48, 0.54, 0.6, 0.688, 0.785, 0.86],
		"approach_seconds": 19.7,
		# 海底船塢的石板從港燈、貨箱和沉船下緣開始，兩翼也保留完整地面。
		"ground_edge": [0.574, 0.568, 0.566, 0.564, 0.555, 0.562, 0.566, 0.57, 0.572],
		# x 從各自側邊算起，y 是相對地面邊界的距離。前五對也供一般模式使用。
		"plaza_marks": [Vector2(0.14, 0.068), Vector2(0.34, 0.052), Vector2(0.226, 0.024),
			Vector2(0.428, 0.032), Vector2(0.094, 0.01), Vector2(0.287, 0.016)],
		"group_size": 4, "group_interval": 3.7, "long_words": 5, "boss_seconds_per_key": 0.7,
		"kinds": ["crab_sailor","buoy_watch","net_vendor"], "boss_id": "anchor_captain",
		"boss": "沉錨船長", "picture": preload("res://assets/worlds/wharf_plaza.png"),
		"description": "潛艇靠上海底船塢。青綠港燈次第亮起，沉船的錨鏈在石板上拖出一道白痕。"
	},
	{
		"id": "theater", "name": "沉船劇院", "code": "3-2", "world": 2, "stop": 7,
		"landings": [0.13, 0.195, 0.265, 0.34, 0.405, 0.50, 0.56, 0.63, 0.71, 0.78, 0.86],
		"approach_seconds": 19.6, "rear_distance": 9.15, "entry_width": 0.25,
		"ground_edge": [0.8, 0.7, 0.665, 0.65, 0.65, 0.65, 0.665, 0.7, 0.8],
		"group_size": 4, "group_interval": 3.1, "long_words": 5, "boss_seconds_per_key": 0.68,
		"kinds": ["shell_fiddler","jelly_puppet","hollow_diver"], "boss_id": "tide_diva",
		"boss": "溺潮歌后", "picture": preload("res://assets/worlds/theater.jpg"),
		"description": "海水漫過樂池，水母的光沿著舞臺布幕向上漂。"
	},
	{
		"id": "beacon", "name": "海底燈塔", "code": "3-3", "world": 2, "stop": 8,
		"landings": [0.14, 0.205, 0.25, 0.325, 0.38, 0.455, 0.515, 0.61, 0.68, 0.755, 0.85],
		"approach_seconds": 19.5, "rear_distance": 9.5, "entry_width": 0.24,
		"ground_edge": [0.72, 0.665, 0.635, 0.615, 0.605, 0.615, 0.635, 0.665, 0.72],
		"group_size": 4, "group_interval": 2.6, "long_words": 6, "boss_seconds_per_key": 0.65,
		"kinds": ["angler","shell_guard","glass_crawler"], "boss_id": "lamp_keeper",
		"boss": "萬眼守燈人", "picture": preload("res://assets/worlds/beacon.jpg"),
		"description": "塔燈在海溝裡熄滅，一盞手燈在腳邊睜開眼。"
	},
	{
		"id": "paper-ferry", "entrance": "ferry", "name": "紙燈渡口", "code": "4-1", "world": 3, "stop": 9,
		"landings": [0.14, 0.215, 0.312, 0.4, 0.48, 0.54, 0.6, 0.688, 0.785, 0.86],
		"approach_seconds": 19.5, "ground_edge": [0.56, 0.55, 0.54, 0.54, 0.54, 0.54, 0.54, 0.55, 0.56],
		"plaza_marks": [Vector2(0.14, 0.068), Vector2(0.34, 0.052), Vector2(0.226, 0.024),
			Vector2(0.428, 0.032), Vector2(0.094, 0.01), Vector2(0.287, 0.016)],
		"group_size": 4, "group_interval": 3.2, "long_words": 6,
		"kinds": ["paper_attendant","lantern_fish","straw_ghost","geta_boat"], "boss_id": "soul_lantern",
		"boss": "引魂魚燈", "picture": preload("res://assets/worlds/paper-ferry.jpg"),
		"description": "漆木船門打開，石坪上有一條游得比燈還快的魚影。"
	},
	{
		"id": "paper-alley", "name": "紙紮巷", "code": "4-2", "world": 3, "stop": 10,
		"landings": [0.14, 0.215, 0.312, 0.4, 0.48, 0.54, 0.6, 0.688, 0.785, 0.86],
		"approach_seconds": 19.5, "ground_edge": [0.60, 0.56, 0.54, 0.54, 0.54, 0.54, 0.54, 0.55, 0.57],
		"plaza_marks": [Vector2(0.18, 0.068), Vector2(0.34, 0.052), Vector2(0.226, 0.024),
			Vector2(0.428, 0.032), Vector2(0.125, 0.01), Vector2(0.287, 0.016)],
		"group_size": 4, "group_interval": 2.8, "long_words": 6,
		"kinds": ["hopping_corpse","string_doll","bamboo_hound","umbrella_granny"], "boss_id": "shadow_cutter",
		"boss": "剪影匠", "picture": preload("res://assets/worlds/paper-alley.jpg"),
		"description": "紅布下站滿了未完工的紙人。巷子裡只有我的影子在回頭。"
	},
	{
		"id": "paper-shrine", "name": "紅轎祠", "code": "4-3", "world": 3, "stop": 11,
		"landings": [0.14, 0.215, 0.312, 0.4, 0.48, 0.54, 0.6, 0.688, 0.785, 0.86],
		"approach_seconds": 19.5, "ground_edge": [0.58, 0.57, 0.57, 0.57, 0.57, 0.57, 0.57, 0.57, 0.58],
		"plaza_marks": [Vector2(0.14, 0.068), Vector2(0.34, 0.052), Vector2(0.226, 0.024),
			Vector2(0.428, 0.032), Vector2(0.094, 0.01), Vector2(0.287, 0.016)],
		"group_size": 4, "group_interval": 2.5, "long_words": 7,
		"kinds": ["red_sleeve","ash_ghost","drum_child","hollow_lion"], "boss_id": "vermilion_palanquin",
		"boss": "朱轎娘", "picture": preload("res://assets/worlds/paper-shrine.jpg"),
		"description": "鼓聲停在門外。香灰逆著風，沿著磚縫往祠裡走。"
	},
	{
		"id": "printshop", "name": "無字印刷所", "code": "終戰", "world": 4, "stop": 12,
		"boss_seconds_per_key": 0.66,
		"kinds": [], "boss_id": "type_picker",
		"boss": "末代鑄字師", "picture": preload("res://assets/worlds/printshop.jpg"),
		"description": "空白車票、請柬與船單掛在字櫃上。印床中央還留著最後一枚鉛字。"
	}
]


static func stage_for_id(id: String) -> int:
	for i in STAGES.size():
		if STAGES[i].id == id:
			return i
	return -1


static func forms(stage: int) -> Array:
	return FINAL_FORMS if stage == FINAL_STAGE else [STAGES[stage].boss_id]
