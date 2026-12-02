# field.rb ― 地図を歩く
#
# 地図の画面を受け持つファイル。勇者を一マスずつ歩かせて、着いたマスで起こることを決める。
# 村の画面は village.rb に、オープニング・エンディング・冒険の書は game.rb にある。
# 画面がどう移り変わるかの図は、game.rb のいちばん上にある。
#
# ■ 一歩の流れ
#   矢印のボタンかキー → move（一マス動く。歩けないマスなら動かない）→ arrive（着いたマスで起こること）
#     ├ 村 ⛺・出発のお城 → enter_village（村の画面へ。village.rb）
#     ├ 黄色い花 🌼・神殿 🏛️ → find_treasure（伝説の装備）
#     ├ 大魔王のお城 👸 → to_battle（大魔王との戦い）
#     ├ 岸辺・大樹 → build_bridge（橋が架かる）・find_elixir（エリクサーが見つかる）
#     └ 草地・荒れ地 → 魔物に出会えば to_battle（戦いの画面。battle.rb）→「ちずに もどる」→ to_field
#                       出会わなければ look_around（ときどき薬草を拾う）
#
# ■ 冒険のあいだ覚えておくもの（インスタンス変数）
#   @map          … 世界の地図（world.rb の new_world で作った二次元配列）。橋を架けると書き換わる
#   @hero         … 勇者（characters.rb の Hero）。HP・レベル・ゴールド・持ち物を持っている
#   @row・@col    … 勇者がいるマス（行・列）
#   @home_row・@home_col … 最後に泊まった宿屋の場所。負けたら、ここで目を覚ます
#   @bridge       … 橋を架けたか
#   @rescued      … 遙香姫を救い出したか
#   @elixir_found … エリクサーを見つけたか（世界に一つだけ）
#   @record       … 旅の記録。エンディングで見せる
#   @to_princess  … 遙香姫のお城まで、それぞれのマスから何歩かの表（rules.rb の distances_from）
#   @village      … いま入っている村の表（village.rb の VILLAGES の一つか、CASTLE）
#   @screen       … いまの画面（:opening・:field・:village・:battle・:ending）
#   ファイルが分かれていても、いちばん外側に書いたメソッドは、どれも同じオブジェクト（main）の上で動く。
#   だから、village.rb や game.rb のメソッドも、同じ @hero や @map を使える。
#
# ■ 使う部品
#   画面を動かす部品（show・visible・on_click など）は haruka.rb、
#   歩けるか・魔物に出会うかの決まりは rules.rb、地図は world.rb、勇者と道具は characters.rb、
#   音は sound.rb（play_bgm・play_se）、戦いは battle.rb（start_battle）にある。

START_ROW = 20  # 出発のお城（20 行 7 列）
START_COL = 7
PRINCESS_ROW = 1  # 大魔王のお城（1 行 19 列）。遙香姫がとらわれている
PRINCESS_COL = 19
HERB_FIND = 4     # 魔物に出会わなかった一歩で、薬草を拾う確率（%）
SHORE = [12, 9]   # 橋を架ける岸辺。コードの書を持って、ここに立つと橋が架かる
BRIDGE = [12, 10] # 橋が架かるマス
ELIXIR_TREE = [3, 19]  # 大魔王の城の南の大樹。ルビーの剣を持って訪れると、エリクサーが見つかる

# 神殿でルビーの剣を手に入れたときに聞こえる、神さまの声（エリクサーのありかを教えてくれる）
TEMPLE_VOICE = "どこからか 声が 聞こえる……「勇者よ、ルビーの剣を そなたに 委ねよう。城の 南の 大樹を 訪れよ。きっと そなたを 助けて くれるであろう」"

# 宝物のある場所と、そこにある宝物（伝説の装備）。キーは [行, 列]、値は道具の図鑑 items.yml の名前
TREASURES = {
  [1, 9] => :code_book,       # コードの書。北の山の峠を越えた先の 🌼
  [23, 23] => :ruby_armor,    # 紅玉の鎧。南東の野の、いちばん右下の角の 🌼
  [10, 23] => :wisdom_crown,  # 叡智の冠。火の山の里の東、海の向こうの 🌼
  [0, 23] => :ruby_sword      # ルビーの剣。北の果ての神殿 🏛️
}

# キーボードのキーの名前と、動く向き（行, 列）。上へ動くと行が一つ減り、右へ動くと列が一つ増える
DIRECTIONS = {
  ArrowUp: [-1, 0],
  ArrowDown: [1, 0],
  ArrowLeft: [0, -1],
  ArrowRight: [0, 1]
}

# ---------------------------------------------------------------
# 冒険を始める・地図を描く
# ---------------------------------------------------------------

# 冒険を最初の状態にする。「はじめから」でも「つづきから」でも、まずここを通る
def start_adventure
  @map = new_world
  @map[PRINCESS_ROW][PRINCESS_COL] = "👸"  # 大魔王のお城は、遙香姫がとらわれているあいだ 👸 で描く
  @hero = Hero.new
  @bridge = false
  @rescued = false
  @elixir_found = false
  # 冒険の記録。歩いた歩数、戦った回数、こうげきと呪文の回数、倒れた回数、倒した魔物の数（魔物ごと）
  @record = { steps: 0, battles: 0, attacks: 0, spells: 0, losses: 0, defeated: {} }
  @row = START_ROW
  @col = START_COL
  @home_row = START_ROW
  @home_col = START_COL
  @screen = :field
  visible("opening-screen", false)
  visible("village-screen", false)
  visible("map-screen", true)
  play_bgm(:field)
  update_field_spells
  update_field_medicines
  update_distances
  update_field
end

# 今の勇者が通れない地形。伝説の装備をそろえると、通れるところが増える
#   紅玉の鎧 … 火山 🌋 の上を歩ける
#   叡智の冠とルビーの剣の両方 … 大魔王のお城 👸 の壁のすき間を切り開いて、中へ入れる
# 通れるようになった地形を passable に集めて、BLOCKED から引いた答えを返す（- は引き算なので、BLOCKED そのものは変わらない）
def blocked_tiles
  passable = []
  passable.push("🌋") if @hero.has?(:ruby_armor)
  passable.push("👸") if @hero.has?(:wisdom_crown) && @hero.has?(:ruby_sword)
  BLOCKED - passable
end

# 遙香姫までの歩数の表を作り直す。橋が架かったり、装備で通れる場所が変わったりしたら呼ぶ
def update_distances
  @to_princess = distances_from(@map, PRINCESS_ROW, PRINCESS_COL, blocked_tiles)
end

# 地図を描く。勇者のまわりの VIEW × VIEW マスだけ。勇者が歩くと、見える範囲もついてくる
# 一マスずつ、絵文字を <span> にして並べる。12 マスで次の行へ折り返すのは、CSS の grid（style.css の .map）。
# 勇者のいるマスには、地形のかわりに 🚶 を描く
def draw_map
  top = view_start(@row, @map.length)
  left = view_start(@col, @map[0].length)
  clear("map")
  (top..top + VIEW - 1).each do |row|
    (left..left + VIEW - 1).each do |col|
      if row == @row && col == @col
        add_cell("map", "🚶")
      else
        add_cell("map", @map[row][col])
      end
    end
  end
end

# 地図の画面に、今の状態を写す。歩いたり、何かを手に入れたりするたびに呼ぶ
def update_field
  draw_map
  show("place", "#{@row} 行 #{@col} 列 #{@map[@row][@col]}")
  # ステータスは二行に分ける。一行目は HP と MP、二行目は四つの力
  show("hero-status", "#{@hero.name} Lv #{@hero.level}　HP #{@hero.hp} / #{@hero.max_hp}　MP #{@hero.mp} / #{@hero.max_mp}")
  show("hero-power", "つよさ #{@hero.strength}　かしこさ #{@hero.wisdom}　まもり #{@hero.defense}　すばやさ #{@hero.agi}")
  show("hero-items", "けいけんち #{@hero.exp}　#{@hero.gold} ゴールド　くすり #{medicine_names}　そうび #{equipment_names}")
  # 回復の呪文の「となえる」は、呪文を選んでいて、MP が足りて、HP が減っているときだけ押せる
  spell = selected("field-spell")
  enable("field-cast", !spell.empty? && @hero.can_use?(spell.to_sym) && @hero.hp < @hero.max_hp)
  medicine = selected("field-medicine")
  enable("field-use", !medicine.empty? && @hero.can_use_medicine?(medicine.to_sym))
  # 遙香姫からの言葉。歩数の表で、今いるマスからお城まで何歩かを調べる（nil なら、まだ道がない）
  steps = @to_princess[@row][@col]
  if @rescued
    show("princess", "遙香姫「ありがとう、あたしの 勇者さま」")
  elsif steps.nil?
    show("princess", "遙香姫への 道は、まだ 見つからない")
  elsif @hero.has?(:wisdom_crown)
    show("princess", "遙香姫「お城まで あと #{steps} 歩です。早く 助けに来て、あたしの 勇者さま」")
  else
    show("princess", "遙香姫まで あと #{steps} 歩")
  end
end

# 身に着けている装備の名前を「・」でつなぐ。武器・防具・帽子・手に持つ本の順
def equipment_names
  names = []
  ["weapon", "armor", "head", "book"].each do |kind|
    id = @hero.equipment(kind)
    names.push(ITEMS[id][:name]) if id
  end
  names.join("・")
end

# 持っている薬の名前と数。一つも持っていなければ「なし」
def medicine_names
  names = []
  MEDICINES.each do |id, medicine|
    count = @hero.medicines[id]
    names.push("#{medicine[:name]} #{count}") if count > 0
  end
  return "なし" if names.empty?

  names.join("・")
end

# ---------------------------------------------------------------
# 地図の上で起こること
# ---------------------------------------------------------------

# 宝物を手に入れたときのお知らせ。伝説の装備の効き目と、覚えた呪文も添える
def treasure_news(id)
  item = ITEMS[id]
  text = "#{item[:name]}を 手に入れた！"
  text += " #{item[:effect]}" if item[:effect]
  text + learned_news(id)
end

# 黄色い花 🌼 や神殿 🏛️ を調べる。宝物は一つずつしかないので、二度目は「何も ない」
def find_treasure(id)
  if @hero.get_item(id)
    play_se(:treasure)
    update_field_spells
    update_distances  # 紅玉の鎧や叡智の冠で、通れるところが変わるかもしれないので、歩数の表を作り直す
    update_field
    text = treasure_news(id)
    text += " #{TEMPLE_VOICE}" if id == :ruby_sword
    show("event", text)
  else
    show("event", "ここには、もう 何も ない……")
  end
end

# 地図の上で使える呪文（回復の呪文）を、選択欄に入れ直す。覚えている呪文が変わったら呼ぶ
# 一つも覚えていなければ、呪文の欄ごと隠す
def update_field_spells
  clear("field-spell")
  count = 0
  @hero.skills.each do |skill|
    next unless SKILLS[skill][:heal]  # 攻める呪文は、地図の上では使わない

    add_option("field-spell", skill, "#{SKILLS[skill][:name]}（MP #{@hero.mp_cost(skill)}）")
    count += 1
  end
  visible("field-magic", count > 0)
end

# 地図の上で使える薬を、残りの数と一緒に、選択欄に入れ直す。薬の数が変わったら呼ぶ
def update_field_medicines
  clear("field-medicine")
  count = 0
  MEDICINES.each do |id, medicine|
    left = @hero.medicines[id]
    next if left == 0

    add_option("field-medicine", id, "#{medicine[:name]}（のこり #{left}）")
    count += 1
  end
  visible("field-medicines", count > 0)
end

# 地図の上で、選んだ薬を使う
def use_on_field
  id = selected("field-medicine").to_sym
  amount = @hero.use_medicine(id)
  play_se(:heal)
  update_field_medicines
  update_field
  show("event", "#{MEDICINES[id][:name]}を 使った！ HP が #{amount} 回復した！")
end

# 地図の上で、選んだ回復の呪文をとなえる
def cast_on_field
  spell = selected("field-spell").to_sym
  amount = @hero.cast_heal(spell)
  play_se(:heal)
  update_field
  show("event", "#{SKILLS[spell][:name]}を となえた！ HP が #{amount} 回復した！")
end

# 城の南の大樹で、エリクサーを見つける。世界に一つだけ
def find_elixir
  @elixir_found = true
  @hero.add_medicine(:elixir)
  update_field_medicines
  play_se(:treasure)
  update_field
  show("event", "大樹の 根もとで、エリクサーを 見つけた！ HP が すべて 回復する 薬だ！")
end

# 草地や荒れ地を歩いていて、魔物に出会わなかったとき。ときどき薬草を拾う
# 確率に当たらなければ、何もせずに戻る。薬草がもう三つあれば、add_medicine が false を返すので、拾わない
def look_around
  return unless encounter?(HERB_FIND)
  return unless @hero.add_medicine(:herb)

  update_field_medicines

  update_field
  show("event", "やくそうを ひろった！")
end

# 橋を架ける。地図のマスを、海 🌊 から丸太の橋 🪵 に書き換える
def build_bridge
  @bridge = true
  @map[BRIDGE[0]][BRIDGE[1]] = "🪵"
end

# 遙香姫を救い出す。大魔王の城は、元のお城に戻る
def rescue_princess
  @rescued = true
  @map[PRINCESS_ROW][PRINCESS_COL] = "🏰"
end

# 着いたマスで起こること。上から順に調べて、はじめに当てはまったことが一つだけ起こる
#   村か出発のお城 → 村の画面へ
#   宝物のマス → 宝物を調べる
#   大魔王のお城 👸 → 大魔王との戦い
#   岸辺（コードの書を持っていて、まだ橋がない）→ 橋が架かる
#   大樹（ルビーの剣を持っていて、まだエリクサーを見つけていない）→ エリクサー
#   草地・荒れ地 → 地域の確率で魔物に出会う。出会わなければ、ときどき薬草を拾う
def arrive
  tile = @map[@row][@col]
  if tile == "⛺" || [@row, @col] == [START_ROW, START_COL]
    enter_village
  elsif TREASURES.key?([@row, @col])
    find_treasure(TREASURES[[@row, @col]])
  elsif tile == "👸"
    to_battle(:demon_king)
  elsif [@row, @col] == SHORE && @hero.has?(:code_book) && !@bridge
    build_bridge
    update_distances
    update_field
    show("event", "コードの書が 光った！ 海に 橋が かかった！")
  elsif [@row, @col] == ELIXIR_TREE && @hero.has?(:ruby_sword) && !@elixir_found
    find_elixir
  elsif WILD.include?(tile)
    # 出会う確率と魔物の割合は、地域ごとに ZONES に書いてある（world.rb）
    zone = zone_at(ZONES, @row, @col)
    if encounter?(zone[:rate])
      to_battle(pick_monster(zone[:monsters]))
    else
      look_around
    end
  end
end

# 上下左右へ一マス動く。d_row・d_col は、行と列の増え方（DIRECTIONS の値）
# 地図の画面でなければ、何もしない（戦いや村の画面で、矢印キーを押しても歩かない）。
# 歩けないマス（海・山・地図の外など）へは、動かずに戻る
def move(d_row, d_col)
  return unless @screen == :field

  new_row = @row + d_row
  new_col = @col + d_col
  return unless walkable?(@map, new_row, new_col, blocked_tiles)

  @row = new_row
  @col = new_col
  @hero.walk   # 紅玉の鎧があれば、歩くたびに HP と MP が少しずつ回復する
  @record[:steps] += 1  # 旅の記録。歩いた歩数
  show("event", "")
  update_field
  arrive
end

# 戦いの画面へ。id は、戦う魔物の名前（monsters.yml の名前）。大魔王なら、曲も大魔王の曲にする
def to_battle(id)
  @screen = :battle
  @record[:battles] += 1
  visible("map-screen", false)
  visible("battle-screen", true)
  if id == :demon_king
    play_bgm(:boss)
  else
    play_bgm(:battle)
  end
  start_battle(id)
end

# 地図の画面へ。負けていたら、最後に休んだ場所で目を覚ます
# はじめに効果音を止める（勝利の旋律の途中で戻っても、地図の曲と重ならない）
def to_field
  stop_sound("se")
  if !@hero.alive?
    @row = @home_row
    @col = @home_col
    @hero.rest
    show("event", "勇者は 目を さました！")
  end
  @screen = :field
  visible("battle-screen", false)
  visible("map-screen", true)
  update_field_medicines
  play_bgm(:field)
  update_field
end

# ---------------------------------------------------------------
# ボタンとキー
# ---------------------------------------------------------------
# ここから下は、メソッドの定義ではなく、ファイルを読み込んだときにすぐ実行される。
# on_click は、ボタンが押されたときに do 〜 end を呼んでもらうよう、ブラウザに頼んでおくだけ。

# 十字に並べた矢印のボタン
on_click("up") do
  move(-1, 0)
end

on_click("down") do
  move(1, 0)
end

on_click("left") do
  move(0, -1)
end

on_click("right") do
  move(0, 1)
end

# キーボードの矢印キー。キーの名前を DIRECTIONS で向きに変える。矢印でないキーなら、direction は nil なので動かない
on_key do |key|
  direction = DIRECTIONS[key.to_sym]
  move(direction[0], direction[1]) if direction
end

# 戦いの画面の「ちずに もどる」
on_click("back") do
  to_field
end

# 地図の画面の「きろくする」
on_click("save") do
  save_adventure
end

# 地図の上の、回復の呪文と薬。選ぶものが変わったら、ボタンを押せるかどうかを決め直す
on_click("field-cast") do
  cast_on_field
end

on_change("field-spell") do
  update_field
end

on_click("field-use") do
  use_on_field
end

on_change("field-medicine") do
  update_field
end
