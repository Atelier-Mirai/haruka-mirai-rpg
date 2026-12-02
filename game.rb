# game.rb ― ゲームの始まりと終わり
#
# オープニング・エンディング・冒険の書・音のボタンを受け持つファイル。
# このファイルが、いちばん最後に読み込まれる（index.html の <script> の順）。
# そして、いちばん下の load_images が、絵を読み込み終わったところで、オープニングの画面を見せる。ゲームは、ここから始まる。
#
# ■ 画面の移り変わり
#   オープニング（show_opening）
#     ├「はじめから」→ start_adventure（field.rb）─┐
#     └「つづきから」→ continue_adventure ─────────┤
#                                                  ▼
#   地図（field.rb。move で一マスずつ歩く。arrive が、着いたマスで起こることを決める）
#     ├ 村 ⛺・出発のお城 → enter_village（村の画面。village.rb）→「でぐち」→ leave_village → 地図
#     ├ 草地・荒れ地で魔物に出会う → to_battle（戦いの画面。battle.rb）→「ちずに もどる」→ to_field → 地図
#     └ 大魔王に勝つ → battle.rb の wait_for_ending → show_ending（エンディング）→ end_ending → 地図
#   画面の切り替えは、visible で、index.html の <section> を見せたり隠したりするだけ。
#   いまどの画面にいるかは @screen に覚えておく（地図の画面のときだけ、矢印キーで歩ける）。
#
# ■ 使う部品
#   冒険の書をしまう save_text・load_text と、画面を動かす部品は haruka.rb、音は sound.rb（play_bgm・turn_on_sound）にある。

SAVE_KEY = "adventure2"  # 冒険の書をしまう名前（ブラウザのローカルストレージで使う名前）

# ---------------------------------------------------------------
# オープニング
# ---------------------------------------------------------------

# オープニングの画面を見せる。冒険の書があれば、「つづきから」も押せる
# load_text は、冒険の書がなければ nil を返す。nil? で調べて、! で反対にする
def show_opening
  @screen = :opening
  visible("map-screen", false)
  visible("opening-screen", true)
  play_bgm(:opening)  # 音のボタンを押すと、流れ始める
  show("opening-message", "")  # index.html に書いておいた「ぼうけんの じゅんびを しています……」を消す
  enable("start", true)
  enable("continue", !load_text(SAVE_KEY).nil?)
end

# オープニングの「はじめから」
on_click("start") do
  start_adventure
  show("event", "あたらしい ぼうけんを はじめた！")
end

# オープニングの「つづきから」
on_click("continue") do
  continue_adventure
end

# 地図の画面の「はじめから」（冒険の書を使わずに、最初から遊び直す）
on_click("new-game") do
  start_adventure
  show("event", "あたらしい ぼうけんを はじめた！")
end

# ---------------------------------------------------------------
# エンディング
# ---------------------------------------------------------------

# 旅の記録の文。最後の強さと装備、歩いた歩数、戦った回数、倒した魔物の数、倒れた回数
# 一行ずつ配列に入れて、改行でつなぐ
def record_text
  lines = [
    "#{@hero.name}　レベル #{@hero.level}",
    "HP #{@hero.max_hp}　MP #{@hero.max_mp}",
    "つよさ #{@hero.strength}　かしこさ #{@hero.wisdom}",
    "まもり #{@hero.defense}　すばやさ #{@hero.agi}",
    "そうび #{equipment_names}",
    "所持金 #{@hero.gold} ゴールド",
    "",
    "歩いた 歩数　#{@record[:steps]} 歩",
    "戦った 回数　#{@record[:battles]} 回",
    "　こうげき　#{@record[:attacks]} 回",
    "　呪文　#{@record[:spells]} 回",
    "倒した 魔物"
  ]
  MONSTERS.each do |id, monster|
    next if id == :demon_king  # 大魔王は、倒したから、ここにいる

    # fetch(id, 0) は、まだ一匹も倒していない魔物（キーがない）なら 0 を返す
    lines.push("　#{monster[:name]}　#{@record[:defeated].fetch(id, 0)} ひき")
  end
  lines.push("倒れた 回数　#{@record[:losses]} 回")
  lines.join("\n")
end

# エンディングを見せる。大魔王に勝つと、battle.rb の wait_for_ending から、ここへ来る
# 旅の記録は、join("\n") で行を改行でつないだ一つの文字列。
# 画面で改行のとおりに行を分けるのは、style.css の white-space: pre-line
def show_ending
  @screen = :ending
  visible("battle-screen", false)
  visible("ending-screen", true)
  show("ending-record", record_text)
  play_bgm(:ending)
end

# エンディングから、地図へ戻る。遙香姫を救い出したあとの世界を、続けて歩ける
def end_ending
  @screen = :field
  visible("ending-screen", false)
  visible("map-screen", true)
  play_bgm(:field)
  update_field
end

# エンディングの「ちずに もどる」
on_click("ending-back") do
  end_ending
end

# ---------------------------------------------------------------
# 冒険の書（遊んだ続きを、ブラウザにしまう）
# ---------------------------------------------------------------

# 冒険の書に記録する
# 覚えておきたい値を Hash にまとめ、to_yaml で YAML の文字列にして、ブラウザにしまう。
# 地図そのものはしまわない。橋を架けたか（bridge）などを覚えておき、続きから始めるときに地図を作り直す
def save_adventure
  data = {
    "row" => @row,
    "col" => @col,
    "home_row" => @home_row,
    "home_col" => @home_col,
    "hp" => @hero.hp,
    "mp" => @hero.mp,
    "medicines" => @hero.medicines,
    "exp" => @hero.exp,
    "level" => @hero.level,
    "gold" => @hero.gold,
    "items" => @hero.items,
    "reward_level" => @hero.reward_level,
    "bridge" => @bridge,
    "rescued" => @rescued,
    "elixir_found" => @elixir_found,
    "record" => @record
  }
  save_text(SAVE_KEY, data.to_yaml)
  show("event", "ぼうけんの しょに きろくした！")
end

# 冒険の書から、続きを始める。読めなかったら、オープニングの画面に戻して知らせる
# まず start_adventure で最初の状態にしてから、しまっておいた値で上書きする
def continue_adventure
  text = load_text(SAVE_KEY)
  data = YAML.load(text)
  start_adventure
  @hero.restore(data)
  update_field_spells
  build_bridge if data["bridge"]
  rescue_princess if data["rescued"]
  update_distances
  @row = data["row"]
  @col = data["col"]
  @home_row = data["home_row"]
  @home_col = data["home_col"]
  @elixir_found = data["elixir_found"]
  @record = data["record"]
  update_field_medicines
  update_field
  show("event", "ぼうけんの つづきから はじめよう！")
  # 村の中や、お城の中で記録していたら、村の画面から始める（休むのは、宿屋に泊まったときだけ）
  enter_village if VILLAGES.key?([@row, @col]) || [@row, @col] == [START_ROW, START_COL]
rescue
  # メソッドの中のどこかでエラーが起きると、ここへ飛ぶ（冒険の書が壊れていたときなど）。
  # 途中で地図の画面に切り替わっていても、オープニングの画面に戻す。冒険の書は読めないので「つづきから」は押せなくする
  show_opening
  show("opening-message", "ぼうけんの しょが よめなかった……")
  enable("continue", false)
end

# ---------------------------------------------------------------
# 音のボタン
# ---------------------------------------------------------------

# 音のボタン（題名の右）。押すたびに、鳴らすか消すかを切りかえる。大きさは、スマートフォンやパソコンの音量で変える。
# はじめて押したときは、turn_on_sound（sound.rb）が音の準備をして、流すはずの曲を始める。消すときは、大きさを 0 にする
@sound_on = false

on_click("sound") do
  @sound_on = !@sound_on
  if @sound_on
    turn_on_sound(SOUND_VOLUME)
    set_class("sound", "on")   # style.css の #sound.on で、ボタンの白と黒を反転する
    show("sound", "🔊")
  else
    turn_on_sound(0)
    set_class("sound", "")
    show("sound", "🔈")
  end
end

# ---------------------------------------------------------------
# ゲームを始める
# ---------------------------------------------------------------

# すばやく二回触っても、画面が大きくならないようにする（haruka.rb の stop_double_tap_zoom）
stop_double_tap_zoom

# ここから、ゲームが始まる。
# 絵を全部読み込んでから、オープニングの画面を見せ、ボタンを押せるようにする（STAGE_IMAGES は battle.rb）
load_images(STAGE_IMAGES) do
  show_opening
end
