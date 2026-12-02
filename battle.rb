# battle.rb ― 戦い
#
# 地図で魔物に出会うと、field.rb の to_battle が start_battle を呼び、ここでの戦いが始まる。
# 勇者は「こうげき」「呪文（となえる）」「薬（つかう）」「にげる」の四つから一つを選んで戦う。
# 勇者と魔物は、characters.rb の設計図（Hero と Monster）から作る。
#
# ■ 一ターンの流れ
#   ボタンを押す（いちばん下の on_click）
#     → next_turn … ターンを一つ進め、すばやさで、どちらが先に動くかを決める。魔物が先なら、ここで魔物が動く
#     → 勇者が動く … こうげき・呪文・薬・にげる
#     → finish_turn … 勇者が先だったなら、ここで魔物が動く。勝ち負けを調べて（check_end）、画面を写し直す
#   攻撃の呪文だけは、光が魔物まで飛んでいくのを待ってから当たる（shoot_light）。
#   光が飛んでいるあいだ（@moving が true のあいだ）は、ボタンを押せない。
#   戦いの始まりに、魔物が場面の左からすべり込んでくるあいだ（appear_enemy）も、同じようにボタンを押せない。
#
# ■ 勝ち負け
#   勝ったら win_battle（経験値・ゴールド・ときどき落とし物・勝利の旋律）、負けたら lose_battle（ゴールドを半分落とす）。
#   どちらのあとも「ちずに もどる」で、field.rb の to_field へ戻る。負けたときは、最後に泊まった宿屋で目を覚ます。
#
# ■ 大魔王との戦い
#   さいしゅうけっせん。「にげる」はなく、「ちずに もどる」も負けたときだけ出る。
#   勝ったら、勝利の旋律が鳴り終わるのを待って（wait_for_ending）、そのままエンディングへ進む。
#
# ■ 画面
#   キャンバス stage に、左に魔物、右に勇者を描く（勇者と魔物が向き合うように、絵の左右を反転してある）。
#   光は、右の勇者の剣から、左の魔物へ飛ぶ。
#   戦いの記録は、そのターンのぶんだけを、「！」のあとで行を分けて見せる（next_turn・battle_log）。
#   HP のゲージは、残りの割合で緑・黄・橙・赤に変わる（rules.rb の hp_color と、haruka.rb の set_class）。
#   効果音は play_se、曲は play_bgm と stop_bgm（sound.rb）。音を消していれば、鳴らさずに進む。

STAGE_WIDTH = 480  # 戦いの場面のキャンバスの大きさ（px。index.html の <canvas> と同じ）
STAGE_HEIGHT = 200
HERO_X = 330       # 勇者を描く場所（右）。キャンバスの左の端から何 px か
ENEMY_X = 30       # 魔物を描く場所（左）
LIGHT_Y = 96       # 光が飛ぶ高さ（剣の高さ）。キャンバスの上の端から何 px か
LIGHT_SPEED = 8    # 光が一コマで進む px
ENDING_WAIT = 180  # 大魔王を倒してから、エンディングまで待つコマの数（一秒に 60 コマくらいで、3 秒）
APPEAR_FRAMES = 45 # 魔物が出てくるのにかけるコマの数（0.75 秒くらい）。そのあいだは、ボタンを押せない

# 戦いの場面で使う絵。png は、未來がお絵描きソフトで描いた絵。svg は、遙香が描いた絵（形と色を文字で書いた絵なので、テキストエディタで開くと読める）
# game.rb のいちばん下の load_images が、ゲームを始める前に、全部読み込んでおく
STAGE_IMAGES = [
  "images/mirai.svg",
  "images/slime.svg",
  "images/bat.png",
  "images/forest-slime.svg",
  "images/orc.png",
  "images/wyvern.png",
  "images/dragon.svg",
  "images/demon-king.svg",
  "images/castle-hall.svg"
]

# id の魔物との戦いを始める
# 魔物を作り、覚えている呪文と持っている薬を、選択欄に入れる
#   @enemy    … 戦っている魔物
#   @turn     … 何ターン目か
#   @fighting … 戦いの途中か（勝ち負けが決まると false）
#   @moving   … 光が飛んでいる途中か、魔物が出てくる途中か（appear_enemy）
def start_battle(id)
  @enemy = Monster.new(id)
  @turn = 0
  @fighting = true
  clear("log")
  clear("spell")
  @hero.skills.each do |skill|
    next if skill == :attack  # 「こうげき」は、呪文の欄ではなく、自分のボタンを持っている

    add_option("spell", skill, "#{SKILLS[skill][:name]}（MP #{@hero.mp_cost(skill)}）")
  end
  update_medicine_list
  if id == :demon_king
    show("message", "さいしゅうけっせんだ！ あとには もどれない！")
  else
    show("message", "#{@enemy.name}が あらわれた！")
  end
  appear_enemy
end

# 魔物が、場面の左の外から、いつもの場所（ENEMY_X）まで、すべり込んでくる。
# 出てくるあいだ（APPEAR_FRAMES コマ）は、@moving を true にして、戦いのボタンを押せなくする。
# 地図で矢印のボタンを続けて押していても、その指で、ちょうど同じ場所の「にげる」を押してしまわないように。
# rest は、残りの割合（1.0 から 0.0 へ減る）。残りを二回かけて動かすと、はじめは速く、着く直前ほどゆっくりになる
def appear_enemy
  @moving = true
  @enemy_x = -112  # 絵の幅だけ、場面の左の外
  update_screen
  frames = 0
  every_frame do
    frames += 1
    rest = 1.0 - frames.to_f / APPEAR_FRAMES
    @enemy_x = ENEMY_X - (ENEMY_X + 112) * rest * rest
    if frames == APPEAR_FRAMES
      @moving = false
      update_screen
    else
      draw_stage
    end
    frames < APPEAR_FRAMES
  end
end

# 戦いの場面を、キャンバスに描く。背景 → 勇者 → 魔物の順に、上へ重ねて描く
# 背景の絵を持つ魔物（大魔王の城の広間）なら絵を、そうでなければ若草色で塗る。倒した魔物は描かない
def draw_stage
  if @enemy.background
    draw_image("stage", @enemy.background, 0, 0, STAGE_WIDTH, STAGE_HEIGHT)
  else
    paint("stage", 0, 0, STAGE_WIDTH, STAGE_HEIGHT, "#dff0c8")
  end
  draw_image("stage", "images/mirai.svg", HERO_X, 38, 112, 124)
  draw_image("stage", @enemy.image, @enemy_x, 38, 112, 124) if @enemy.alive?
end

# 呪文の選択欄で、いま選ばれている呪文。一つも覚えていなければ nil
def chosen_spell
  id = selected("spell")
  return nil if id.empty?

  id.to_sym
end

# 薬の選択欄に、持っている薬を、残りの数と一緒に入れ直す
def update_medicine_list
  clear("medicine")
  MEDICINES.each do |id, medicine|
    count = @hero.medicines[id]
    add_option("medicine", id, "#{medicine[:name]}（のこり #{count}）") if count > 0
  end
end

# 薬の選択欄で、いま選ばれている薬。一つも持っていなければ nil
def chosen_medicine
  id = selected("medicine")
  return nil if id.empty?

  id.to_sym
end

# 今の状態を、画面に写す。名前・HP・MP とゲージ、押せるボタン
def update_screen
  draw_stage
  show("enemy-name", @enemy.name)
  show("enemy-hp", "HP #{@enemy.hp} / #{@enemy.max_hp}")
  gauge("enemy-hp-bar", @enemy.hp, @enemy.max_hp)
  set_class("enemy-hp-bar", hp_color(@enemy.hp, @enemy.max_hp))   # HP の残りで、ゲージの色を変える
  show("hero-name", @hero.name)
  show("hero-hp", "HP #{@hero.hp} / #{@hero.max_hp}")
  gauge("hero-hp-bar", @hero.hp, @hero.max_hp)
  set_class("hero-hp-bar", hp_color(@hero.hp, @hero.max_hp))
  show("hero-mp", "MP #{@hero.mp} / #{@hero.max_mp}")
  gauge("hero-mp-bar", @hero.mp, @hero.max_mp)
  # 戦いの途中で、光が飛んでいないときだけ、ボタンを押せる（ready）。
  # 呪文は MP が足りるとき、薬は持っていて HP が減っているときだけ。spell や medicine が nil なら押せない
  ready = @fighting && !@moving
  spell = chosen_spell
  medicine = chosen_medicine
  enable("attack", ready)
  enable("cast", ready && spell && @hero.can_use?(spell))
  enable("use", ready && medicine && @hero.can_use_medicine?(medicine))
  enable("escape", ready)
  enable("back", !@fighting)
  # 大魔王との戦いは、さいしゅうけっせん。にげるボタンはなく、地図へ戻るボタンは、負けたときだけ出す
  final = @enemy.id == :demon_king
  visible("escape", !final)
  visible("back", !final || !@hero.alive?)
end

# 次のターンに進む。記録は、このターンのぶんだけを見せる（前のターンの記録を消す）
# すばやさで、どちらが先に動くかを決める（rules.rb の agi_chance）。魔物が先なら、ここで動く。
# 魔物に倒されたら、勇者は動けない（ボタンの側で next unless @hero.alive? と書いて、ブロックを抜ける）
def next_turn
  @turn += 1
  clear("log")
  show("message", "#{@turn}ターン目")
  @hero_first = chance?(agi_chance(@hero.agi, @enemy.agi))
  enemy_turn unless @hero_first
  check_end
  update_screen
end

# 戦いの記録を一つ足す。gsub は、文字列の中の "！ " を、全部 "！\n"（改行）に置きかえた文字列を返す。
# style.css の white-space: pre-line で、改行のところで行が分かれる
def battle_log(text)
  add_log("log", text.gsub("！ ", "！\n"))
end

# 勇者が、魔物に技をくり出す。critical が true なら、「かいしんの いちげき！」も出す
# critical = false は、呼ぶときに省いたら false になる、という書き方（呪文では省いている）
def hit_enemy(name, range, critical = false)
  damage = @enemy.take_damage(range)
  text = "勇者の #{name}！"
  text += " かいしんの いちげき！" if critical
  battle_log("#{text} #{@enemy.name}に #{damage} のダメージ！")
end

# 魔物が生きていたら、勇者を攻撃する
def enemy_turn
  return unless @enemy.alive?

  battle_log(@enemy.act(@hero, @turn))
  play_se(:damage)
end

# 勝ったとき。経験値とゴールドを受け取り、ときどき道具も拾う
def win_battle
  stop_bgm
  play_se(:victory)
  show("message", "#{@enemy.name}を たおした！")
  # 旅の記録に、倒した魔物を一匹足す。fetch(id, 0) は、まだ一匹も倒していなければ 0
  defeated = @record[:defeated]
  defeated[@enemy.id] = defeated.fetch(@enemy.id, 0) + 1
  battle_log("けいけんち #{@enemy.exp} と #{@enemy.gold} ゴールドを 手に入れた！")
  @hero.gain_gold(@enemy.gold)
  if @hero.gain_exp(@enemy.exp)
    battle_log("レベルが #{@hero.level} に 上がった！")
  end
  # 落とし物は、もう持っている道具なら拾わない（get_item が false を返す）
  drop = @enemy.drop_item
  if drop && @hero.get_item(drop)
    battle_log("#{@enemy.name}は #{ITEMS[drop][:name]}を おとしていった！")
  end
  if @enemy.id == :demon_king
    rescue_princess
    battle_log("遙香姫を 救い出した！")
    wait_for_ending
  end
end

# 勝利の旋律（2.1 秒）が鳴り終わるまで、ENDING_WAIT コマ待ってから、エンディングへ
# every_frame のブロックは、最後の値が true のあいだ、コマごとに呼ばれる。ENDING_WAIT コマ目で false になって止まる
def wait_for_ending
  frames = 0
  every_frame do
    frames += 1
    show_ending if frames == ENDING_WAIT
    frames < ENDING_WAIT
  end
end

# 負けたとき。ゴールドを半分落とす
def lose_battle
  stop_bgm
  play_se(:lose)
  show("message", "勇者は たおれてしまった……")
  @record[:losses] += 1
  @hero.lose_gold
  battle_log("ゴールドを 半分 おとしてしまった……")
end

# 勝ち負けが決まったかを調べる。決まったら @fighting を false にして、ボタンを押せなくする
def check_end
  if !@enemy.alive?
    @fighting = false
    win_battle
  elsif !@hero.alive?
    @fighting = false
    lose_battle
  end
end

# 勇者の行動のあとに、毎ターンすること。勇者が先なら、ここで魔物が動く
def finish_turn
  enemy_turn if @hero_first
  check_end
  update_screen
end

# 剣の先から、魔物まで光を飛ばす。当たったら、range のダメージを与えて、ターンを終える
# every_frame で、一コマごとに光を LIGHT_SPEED px ずつ左へ動かし、場面を描き直す。
# 光が魔物の絵の右の端（ENEMY_X + 80）に届いたら、flying が false になって止まる
def shoot_light(skill, range)
  @moving = true
  update_screen
  @light_x = HERO_X
  every_frame do
    @light_x -= LIGHT_SPEED
    draw_stage
    flying = @light_x > ENEMY_X + 80
    if flying
      paint("stage", @light_x, LIGHT_Y, 40, 8, SKILLS[skill][:color])
    else
      @moving = false
      play_se(:magic)
      hit_enemy(SKILLS[skill][:name], range)
      finish_turn
    end
    flying
  end
end

# ---------------------------------------------------------------
# 戦いのボタン
# ---------------------------------------------------------------
# どのボタンも、はじめに next_turn でターンを進める。
# 魔物が先に動いて勇者が倒れていたら、next でブロックを抜けて、勇者は何もしない

# 「こうげき」。ときどき会心の一撃になる（ダメージの範囲が、PHI 倍から PHI ** 2 倍に広がる。rules.rb）
on_click("attack") do
  next_turn
  next unless @hero.alive?
  play_se(:attack)
  @record[:attacks] += 1  # 旅の記録。こうげきの回数
  range = @hero.use_skill(:attack)
  critical = @hero.critical?
  range = critical_range(range) if critical
  hit_enemy(SKILLS[:attack][:name], range, critical)
  finish_turn
end

# 「となえる」。回復の呪文は、すぐに回復する。攻撃の呪文は、光を飛ばしてから当たる
on_click("cast") do
  next_turn
  next unless @hero.alive?
  spell = chosen_spell
  @record[:spells] += 1
  if SKILLS[spell][:heal]
    amount = @hero.cast_heal(spell)
    play_se(:heal)
    battle_log("勇者は #{SKILLS[spell][:name]}を となえた！ HP が #{amount} 回復した！")
    finish_turn
  else
    shoot_light(spell, @hero.use_skill(spell))
  end
end

# 「つかう」。選んだ薬を使う
on_click("use") do
  next_turn
  next unless @hero.alive?
  medicine = chosen_medicine
  amount = @hero.use_medicine(medicine)
  update_medicine_list
  play_se(:heal)
  battle_log("勇者は #{MEDICINES[medicine][:name]}を 使った！ HP が #{amount} 回復した！")
  finish_turn
end

# 「にげる」。すばやさの差で、逃げられる確率が決まる（先に動ける確率と同じ agi_chance）
on_click("escape") do
  next_turn
  next unless @hero.alive?
  if chance?(agi_chance(@hero.agi, @enemy.agi))
    @fighting = false
    stop_bgm
    play_se(:escape)
    show("message", "勇者は にげだした！")
    battle_log("勇者は うまく にげきれた！")
    update_screen
  else
    battle_log("勇者は にげだした！ しかし まわりこまれて しまった！")
    finish_turn
  end
end

# 呪文や薬を選び直したら、押せるボタンを決め直す
on_change("spell") do
  update_screen
end

on_change("medicine") do
  update_screen
end
