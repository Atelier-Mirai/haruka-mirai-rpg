# check.rb ― 決まりのとおりに動くかを確かめる、小さなテスト
#
# rules.rb・characters.rb・world.rb・sound.rb は、画面のことを書いていないので、
# ブラウザを開かなくても、ターミナルの ruby で動かして確かめられる。
# このファイルは、その決まりを一つずつ試して、答えがこうなるはずの値と同じかを調べる。
#
# 動かし方: このフォルダで ruby check.rb
# 全部 ○ なら、決まりのとおりに動いている（全部で 206）。× が出たら、その行の説明と、二つの値を見る。
#
# 運で決まるもの（ダメージの範囲、炎を吐く回数など）は、何百回もくり返して、だいたいの数に入るかで確かめる。
# 図鑑（monsters.yml・items.yml）の数を変えると、テストの値も直す必要がある。
# 数を調整したら、まずこのテストを動かして、どこが変わったかを見るとよい。

require_relative "terminal"
require_relative "rules"
require_relative "characters"
require_relative "world"
require_relative "sound"

# 答えが、こうなるはずの値と同じなら ○、違えば × を出す
def check(label, actual, expected)
  if actual == expected
    puts "○ #{label}"
  else
    puts "× #{label}（こうなるはず #{expected.inspect}、実際は #{actual.inspect}）"
  end
end

# 戦いの決まり（rules.rb）
check("ふつうに当たる", damage_for(60, 12, 12), 12)
check("残りの HP より多くは減らない", damage_for(5, 12, 12), 5)
check("ふつうに回復する", heal_amount(50, 100, 30), 30)
check("最大 HP は超えない", heal_amount(90, 100, 30), 10)
check("満タンなら回復しない", heal_amount(100, 100, 30), 0)
check("0% なら出会わない", encounter?(0), false)
check("100% なら必ず出会う", encounter?(100), true)

# 魔物
slime = Monster.new(:slime)
check("スライムの名前", slime.name, "スライム")
check("最初は HP が満タン", slime.hp, 30)
check("受けたダメージを返す", slime.take_damage(12..12), 12)
check("受けた分だけ HP が減る", slime.hp, 18)
check("残りの HP までしか受けない", slime.take_damage(99..99), 18)
check("HP は0で止まる", slime.hp, 0)
check("HP が0なら、倒れている", slime.alive?, false)

# 勇者
hero = Hero.new
check("勇者の MP", hero.mp, 20)
check("満タンなら、薬草は使えない", hero.can_use_medicine?(:herb), false)
hero.take_damage(72..72)
check("まもり 12（レベル 10 ＋ パーカー 2）のぶん、減る", hero.hp, 40)
check("減っていれば、薬草を使える", hero.can_use_medicine?(:herb), true)
check("薬草で、最大 HP 100 の 4 割、40 回復する", hero.use_medicine(:herb), 40)
check("薬草は、はじめは一つ", hero.can_use_medicine?(:herb), false)
check("ポーションは、はじめは持っていない", hero.can_use_medicine?(:potion), false)
check("薬草を拾う", hero.add_medicine(:herb), true)
hero.add_medicine(:herb)
hero.add_medicine(:herb)
check("三つまでは持てる", hero.medicines[:herb], 3)
check("四つめは持てない", hero.add_medicine(:herb), false)
hero.add_medicine(:potion)
check("ポーションで、7 割の 70 回復する（HP 80 なので、満タンまでの 20）", hero.use_medicine(:potion), 20)
hero.take_damage(99..99)
hero.add_medicine(:elixir)
check("エリクサーで、満タンまで回復する", [hero.use_medicine(:elixir), hero.hp], [87, 100])
check("弱いこうげきでも、1 は受ける", hero.take_damage(1..1), 1)

# ドラゴン
dragon = Monster.new(:dragon)
breaths = 0
300.times do |turn|
  breaths += 1 if dragon.act(Hero.new, turn).include?("ほのお")
end
check("ほのおは、だいたい 3 回に 1 回（300 回で 70 から 130 回）", breaths.between?(70, 130), true)

# 地図
map = [
  ["🍀", "🍀", "🌊"],
  ["🍀", "🗻", "🍀"]
]
check("草地は歩ける", walkable?(map, 0, 1), true)
check("海は歩けない", walkable?(map, 0, 2), false)
check("山は歩けない", walkable?(map, 1, 1), false)
check("上の端より外へは出ない", walkable?(map, -1, 0), false)
check("下の端より外へは出ない", walkable?(map, 2, 0), false)
check("左の端より外へは出ない", walkable?(map, 1, -1), false)
check("右の端より外へは出ない", walkable?(map, 0, 3), false)

# 世界の地図
world = new_world
check("地図は24行", world.length, 24)
check("いちばん上の行は24マス", world[0].length, 24)

# 休む
hero = Hero.new
hero.take_damage(50..50)
hero.use_skill(:light)
hero.rest
check("休むと HP が満タン", hero.hp, 100)
check("休むと MP が満タン", hero.mp, 20)

# 経験値とレベル
hero = Hero.new
check("最初はレベル 1", hero.level, 1)
check("経験値 9 では上がらない", hero.gain_exp(9), false)
check("経験値 10 でレベルが上がる", hero.gain_exp(1), true)
check("レベル 2 の最大 HP", hero.max_hp, 120)
check("もう一度勝っても、上がらない", hero.gain_exp(3), false)
check("最大 HP は 120 のまま", hero.max_hp, 120)
check("一度にたくさんもらうと、二つ上がる", hero.gain_exp(70), true)
check("経験値 83 で、レベル 4", hero.level, 4)
hero.gain_exp(1000)
check("レベルは 8 まで", hero.level, 8)

# 宝物
hero = Hero.new
check("書を手に入れる", hero.get_item(:code_book), true)
check("書で最大 MP が増える", hero.max_mp, 30)
check("二冊目は手に入らない", hero.get_item(:code_book), false)
check("最大 MP は 30 のまま", hero.max_mp, 30)
check("鎧を手に入れる", hero.get_item(:ruby_armor), true)
check("鎧では、最大 MP は増えない", hero.max_mp, 30)

# 峠
check("峠は、山でも歩ける", walkable?(world, 2, 9), true)
check("峠のとなりの山は歩けない", walkable?(world, 2, 8), false)

# 冒険の書から元に戻す
hero = Hero.new
hero.restore({ "hp" => 110, "mp" => 25, "medicines" => { herb: 0, potion: 2, elixir: 0 }, "exp" => 12, "level" => 2, "gold" => 45, "items" => [:parka, :star_note, :code_book, :ruby_armor], "reward_level" => 2 })
check("元に戻した最大 HP", hero.max_hp, 120)
check("元に戻した最大 MP", hero.max_mp, 34)
check("元に戻した HP", hero.hp, 110)
check("元に戻したゴールド", hero.gold, 45)
check("元に戻した道具", hero.has?(:ruby_armor), true)
check("元に戻した薬", hero.medicines[:potion], 2)
check("パーカーが二枚にならない", hero.items.count(:parka), 1)

# 新しく作った地図は、まっさら
world[12][10] = "🪵"
check("作り直すと、橋はない", new_world[12][10], "🌊")

# 歩数の表（紙に描いた小さな地図）
small = [
  ["🍀", "🍀", "🍀", "🌊", "🏰", "🍀", "🍀"],
  ["🍀", "🌊", "🍀", "🍀", "🍀", "🌊", "🍀"],
  ["🍀", "🌊", "🌊", "🌊", "🌊", "🌊", "🍀"],
  ["🍀", "🌊", "🍀", "🌊", "🍀", "🍀", "🍀"],
  ["🍀", "🌊", "🌊", "🌊", "🍀", "🌊", "🍀"],
  ["🚶", "🍀", "🍀", "🍀", "🍀", "🍀", "🍀"]
]
table = distances_from(small, 5, 0)
check("勇者は 0 歩", table[5][0], 0)
check("となりは 1 歩", table[4][0], 1)
check("右下の角は 6 歩", table[5][6], 6)
check("海のマスは nil", table[4][1], nil)
check("島へは行けないので nil", table[3][2], nil)
check("お城までは 11 歩", table[0][4], 11)
check("お城から数えても、勇者まで 11 歩", distances_from(small, 0, 4)[5][0], 11)

# 歩数の表（世界の地図）
world = new_world
check("火山の壁があるので、遙香姫へは行けない", distances_from(world, 1, 19)[20][7], nil)
check("橋の前は、東の村へ行けない", distances_from(world, 20, 7)[21][15], nil)
world[12][10] = "🪵"
check("橋が架かると、東の村まで 27 歩", distances_from(world, 20, 7)[21][15], 27)
check("鎧があると、東の村まで 25 歩", distances_from(world, 20, 7, BLOCKED - ["🌋"])[21][15], 25)

# 魔物の図鑑
check("図鑑のドラゴンの HP", MONSTERS[:dragon][:max_hp], 260)
check("図鑑の森スライムの HP", MONSTERS[:forest_slime][:max_hp], 90)
problems = []
MONSTERS.each do |id, data|
  problems.push("#{id} の絵") if !File.exist?(data[:image])
  problems.push("#{id} の落とす道具") if data[:drop] && !ITEMS.key?(data[:drop].to_sym)
end
check("図鑑の絵と、落とす道具がそろっている", problems, [])

# 見える範囲（12 × 12 マス）
check("勇者が真ん中なら、6 つ上から見せる", view_start(12, 24), 6)
check("上の端の近くでは、0 で止める", view_start(1, 24), 0)
check("下の端の近くでは、12 で止める", view_start(20, 24), 12)

# 魔物の出る地域
check("出発のお城は、西の世界", zone_at(ZONES, 20, 7)[:name], "西の世界")
check("西の村は、西の世界", zone_at(ZONES, 4, 4)[:name], "西の世界")
check("橋を渡ったすぐのマスは、まだ西の世界", zone_at(ZONES, 12, 11)[:name], "西の世界")
check("その東は、南東の野", zone_at(ZONES, 12, 12)[:name], "南東の野")
check("その一つ上は、北の火山", zone_at(ZONES, 11, 12)[:name], "北の火山")
check("西の世界は、スライム 7 とこうもり 3", zone_at(ZONES, 16, 7)[:monsters], { slime: 7, bat: 3 })
check("西の世界は、5 歩に一回くらい出会う", zone_at(ZONES, 16, 7)[:rate], 20)
check("北の火山は、4 歩に一回くらい出会う", zone_at(ZONES, 5, 16)[:rate], 25)
check("南東の野も、4 歩に一回くらい出会う", zone_at(ZONES, 20, 15)[:rate], 25)
check("一種類しかいなければ、その魔物", pick_monster({ slime: 1 }), :slime)
slimes = 0
1000.times do
  slimes += 1 if pick_monster({ slime: 7, bat: 3 }) == :slime
end
check("スライム 7・こうもり 3 なら、1000 回で 650 から 750 回はスライム", slimes.between?(650, 750), true)
wild_in_north = 0
new_world.each_with_index do |tiles, row|
  tiles.each_with_index do |tile, col|
    wild_in_north += 1 if tile == "🍀" && zone_at(ZONES, row, col)[:name] == "北の火山"
  end
end
check("北の火山には、ふつうの草地がない（荒れ地で見分けられる）", wild_in_north, 0)
missing = 0
new_world.each_with_index do |tiles, row|
  tiles.each_with_index do |tile, col|
    missing += 1 if zone_at(ZONES, row, col).nil?
  end
end
check("どの地域にも入っていないマスはない", missing, 0)

# つよさと、かしこさ
hero = Hero.new
check("はじめに覚えている技", hero.skills, [:attack, :light])
check("こうげきは、つよさから", hero.use_skill(:attack), 10..18)
check("こうげきでは、MP は減らない", hero.mp, 20)
check("ひかりの一撃は、かしこさから", hero.use_skill(:light), 10..18)
check("ひかりの一撃で、MP が 10 減る", hero.mp, 10)
check("MP 10 なら、まだ撃てる", hero.can_use?(:light), true)
hero.use_skill(:light)
check("MP 0 では、撃てない", hero.can_use?(:light), false)
hero = Hero.new
hero.gain_exp(10)
check("レベル 2 で、つよさが 5 増える", hero.strength, 15)

# 叡智の冠と、ルビーの剣
hero = Hero.new
hero.get_item(:wisdom_crown)
check("冠で、かしこさが 25", hero.wisdom, 25)
check("冠があると、魔法は 1.5 倍", hero.magic_rate, 1.5)
check("冠のひかりの一撃（小数は切り捨て）", hero.use_skill(:light), 37..49)
check("MP は 10 減る", hero.mp, 10)
hero.get_item(:ruby_sword)
check("剣で、つよさが 25", hero.strength, 25)
check("剣のこうげき", hero.use_skill(:attack), 25..33)
check("剣で、白い光を覚える", hero.skills.include?(:white_light), true)

# 装備は、持っている中でいちばん強いもの
hero = Hero.new
check("はじめの剣はない", hero.equipment("weapon"), nil)
check("剣がなければ、つよさはそのまま", hero.strength, 10)
hero.get_item(:bronze_sword)
hero.get_item(:wooden_sword)
check("銅の剣のほうが強い", hero.equipment("weapon"), :bronze_sword)
check("銅の剣で、つよさ +7", hero.strength, 17)
check("パーカーで、まもり +2", hero.defense, 12)
hero.get_item(:leather_armor)
check("革の胸当てで、まもり +7", hero.defense, 17)
hero.get_item(:star_bandana)
check("バンダナで、かしこさ +3", hero.wisdom, 13)

# 店とゴールド
hero = Hero.new
check("はじめは 50 ゴールド", hero.gold, 50)
check("30 ゴールドの木の剣を買う", hero.buy(:wooden_sword), true)
check("のこりは 20 ゴールド", hero.gold, 20)
check("同じものは二つ買わない", hero.buy(:wooden_sword), false)
check("ゴールドは減らない", hero.gold, 20)
check("40 ゴールドの旅人の服は、まだ買えない", hero.buy(:travel_clothes), false)
hero.gain_gold(1)
check("薬草を買う", hero.buy_medicine(:herb), true)
check("薬草は 10 ゴールド", hero.gold, 11)
hero.lose_gold
check("負けると、ゴールドは半分", hero.gold, 5)
hero.lose_gold
check("割り切れないときは、切り捨て", hero.gold, 2)
check("10 ゴールドの薬草は、もう買えない", hero.buy_medicine(:herb), false)
hero.gain_gold(18)
check("20 ゴールドのポーションを買う", [hero.buy_medicine(:potion), hero.gold], [true, 0])

# 宿代
hero = Hero.new
check("レベル 1 の宿代は、3 ゴールド", hero.inn_price, 3)
check("宿代を払う", hero.pay(hero.inn_price), true)
check("のこりは 47 ゴールド", hero.gold, 47)
check("足りなければ、払えない", hero.pay(48), false)
check("払えなければ、ゴールドは減らない", hero.gold, 47)

# 王さまの旅費
hero = Hero.new
check("レベル 2 まで、あと 10 の経験値", hero.exp_to_next, 10)
check("レベル 3 まで、あと 30 の経験値", hero.exp_to_level(3), 30)
check("今のレベルまでは、あと 0", hero.exp_to_level(1), 0)
check("出発のときに、もうもらっている", hero.travel_money, 0)
hero.gain_exp(12)
check("レベル 3 まで、あと 18 の経験値", hero.exp_to_next, 18)
check("レベル 2 に上がったら、100 ゴールド", [hero.travel_money, hero.gold], [100, 150])
check("同じレベルのうちは、二度はもらえない", hero.travel_money, 0)
hero.gain_exp(268)
check("レベル 8 は、いちばん上", hero.exp_to_next, nil)
check("レベルを飛ばしても、今のレベルのぶんだけ", hero.travel_money, 400)

# はじめの一冊の本は、半額
hero = Hero.new
check("星のノートだけなら、まだ本を買っていない", hero.bought_book?, false)
check("はじめの一冊は、半額", hero.buy_price(:adventurer_notebook), 62)
check("剣は、半額にならない", hero.buy_price(:wooden_sword), 30)
hero.gain_gold(12)
check("62 ゴールドで、冒険者の手帳を買う", [hero.buy(:adventurer_notebook), hero.gold], [true, 0])
check("二冊めからは、元の値段", hero.buy_price(:grimoire_copy), 300)
hero = Hero.new
hero.get_item(:code_book)
check("コードの書は、買った本ではない", hero.bought_book?, false)

# 売る
hero = Hero.new
hero.get_item(:wooden_sword)
check("身に着けている剣も、売れる", hero.sellable?(:wooden_sword), true)
check("木の剣は、半分の 15 ゴールド", hero.sell_price(:wooden_sword), 15)
check("木の剣を売る", hero.sell(:wooden_sword), true)
check("ゴールドが 15 増える", hero.gold, 65)
check("売った剣は、もう持っていない", hero.has?(:wooden_sword), false)
check("剣がなくなると、つよさはレベルの数だけ", hero.strength, 10)
check("持っていないものは、売れない", hero.sell(:wooden_sword), false)
check("パーカーも、1 ゴールドで売れる（3 の半分を切り捨て）", hero.sell_price(:parka), 1)
hero.get_item(:red_copper_armor)
check("魔物が落とした赤銅の鎧は、75 ゴールド", hero.sell_price(:red_copper_armor), 75)
hero.get_item(:adventurer_notebook)
check("本は、呪文を忘れるので売れない", hero.sellable?(:adventurer_notebook), false)
hero.get_item(:ruby_armor)
check("伝説の装備は、売れない", hero.sellable?(:ruby_armor), false)
check("売れないものを売ろうとしても、持ったまま", [hero.sell(:ruby_armor), hero.has?(:ruby_armor)], [false, true])

# 本は、手に持つと、かしこさが上がる
hero = Hero.new
check("星のノートでは、かしこさはそのまま", hero.wisdom, 10)
hero.get_item(:grimoire_copy)
check("魔導書の写本で、かしこさ +14", hero.wisdom, 24)
hero.get_item(:adventurer_notebook)
check("本は、いちばん強い一冊だけを手に持つ", hero.wisdom, 24)
hero.get_item(:ancient_book)
check("古代の書で、かしこさ +22", hero.wisdom, 32)
hero.get_item(:code_book)
check("レベル 1 のコードの書は、+4", hero.item_power(:code_book), 4)
check("レベル 1 では、古代の書のほうが強い", hero.equipment("book"), :ancient_book)
hero.gain_exp(280)
check("レベル 8 のコードの書は、+32", hero.item_power(:code_book), 32)
check("レベル 8 では、コードの書がいちばん強い", hero.equipment("book"), :code_book)
check("レベル 8 のかしこさは、45 ＋ コードの書 32", hero.wisdom, 77)

# レベルの守り
hero = Hero.new
check("レベル 1 の守りは、10 とパーカーの 2", hero.defense, 12)
hero.gain_exp(29)
check("経験値 29 では、まだレベル 2", hero.level, 2)
hero.gain_exp(1)
check("経験値 30 で、レベル 3", hero.level, 3)
check("レベル 3 で、守りが 10 増える", hero.defense, 22)

# 呪文は、書を手に入れると覚える
hero = Hero.new
hero.get_item(:ancient_book)
check("古代の書で、二つ覚える", hero.skills, [:attack, :light, :lightning, :astral_restore])
check("ライトニングの MP", hero.mp_cost(:lightning), 15)
hero.get_item(:code_book)
check("コードの書で、MP は半分", hero.mp_cost(:light), 5)
check("15 の半分は、切り捨てて 7", hero.mp_cost(:lightning), 7)
hero.take_damage(92..92)
check("聖女の癒やしで、最大 HP 100 の 7 割、70 回復", hero.cast_heal(:astral_restore), 70)
check("聖女の癒やしの MP は、半分の 4", hero.mp, 16)

# 逃げる
check("すばやさが同じなら、半分", agi_chance(10, 10), 0.5)
check("2 速ければ、3 分の 2", agi_chance(12, 10).round(3), 0.667)
check("2 遅ければ、3 分の 1", agi_chance(10, 12).round(3), 0.333)
check("うんと速くても、1 にはならない", agi_chance(40, 10) < 1, true)
check("うんと遅くても、0 にはならない", agi_chance(10, 40) > 0, true)

# HP のゲージの色
check("8 割以上は、緑", hp_color(80, 100), "green")
check("半分以上は、黄", hp_color(50, 100), "yellow")
check("2 割以上は、橙", hp_color(20, 100), "orange")
check("それより少ないと、赤", hp_color(19, 100), "red")
check("割り切れなくても、割合で比べる", hp_color(191, 240), "yellow")

# 会心の一撃
check("会心の一撃は、小さいほうを 1.618 倍、大きいほうを 2.618 倍", critical_range(10..18), 16..47)
hero = Hero.new
check("レベル 1 の会心の一撃は、32 回に 1 回", hero.critical_chance, 0.03125)
hero.gain_exp(280)
check("レベル 8 の会心の一撃は、4 回に 1 回", hero.critical_chance, 0.25)
criticals = 0
1000.times do
  criticals += 1 if hero.critical?
end
check("レベル 8 なら、1000 回で 200 から 300 回くらい", criticals.between?(200, 300), true)

# 紅玉の鎧
hero = Hero.new
hero.take_damage(50..50)
hero.use_skill(:light)
hp = hero.hp
hero.walk
check("鎧がなければ、歩いても回復しない", hero.hp, hp)
hero.get_item(:ruby_armor)
hero.walk
check("鎧があれば、一歩で HP が 1 回復する", hero.hp, hp + 1)
hero.walk
hero.walk
check("4 歩ごとに、MP が 1 回復する", hero.mp, 11)
check("スライムは、何も落とさない", Monster.new(:slime).drop_item, nil)

# 音の高さ
check("ラは 440 Hz", frequency("ラ"), 440.0)
check("一オクターブ上のラは 2 倍", frequency("高ラ"), 880.0)
check("ドは 261.63 Hz", frequency("ド").round(2), 261.63)
check("ソとドは約 3 対 2", (frequency("ソ") / frequency("ド")).round(3), 1.498)
missing = []
MUSIC.each do |id, music|
  music[:notes].each do |note, beats|
    missing.push("#{id} の #{note}") if note != "休" && !NOTES.key?(note)
  end
end
check("曲の音の名前は、すべて NOTES にある", missing, [])

# 大魔王の城の門
world = new_world
world[12][10] = "🪵"
world[1][19] = "👸"
check("鎧だけでは、城に入れない", distances_from(world, 20, 7, BLOCKED - ["🌋"])[1][19], nil)
check("冠と剣がそろうと、城まで届く", distances_from(world, 20, 7, BLOCKED - ["🌋", "👸"])[1][19].nil?, false)
check("神殿には、鎧がなくても行ける", distances_from(world, 20, 7)[0][23].nil?, false)
check("北の火山の荒れ地へも、橋から歩いて行ける", distances_from(world, 12, 11)[11][12], 2)
