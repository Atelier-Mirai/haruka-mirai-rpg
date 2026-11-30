# rules.rb ― 戦いと地図の決まり
#
# ダメージ・回復・確率・歩けるマス・道のりなど、ゲームの「決まり」だけを集めたファイル。
# 画面のことは書かない（ボタンも、文字の表示も出てこない）。
# だから、ブラウザがなくても、ターミナルの ruby で動かして確かめられる（check.rb がそうしている）。
#
# 使うところ:
#   battle.rb … ダメージ（damage_for）、回復（heal_amount）、先に動くほう（agi_chance）、会心の一撃（critical_range）
#   field.rb  … 歩けるか（walkable?）、魔物に出会うか（encounter?・pick_monster・zone_at）、見える範囲（view_start）
#
# ■ シグモイド関数（agi_chance で使う）
#   逃げられる確率と、先に動ける確率は、シグモイド関数（なめらかな S 字の坂）で決める:
#     1 / (1 + 2 ** -x)   x は、すばやさの差を AGI_SCALE で割った数
#   x が 0 なら 0.5。x が大きいほど 1 に、小さいほど 0 に近づくが、どちらにも届かない。
#   「0.5 + 差 * 0.1」のようなまっすぐな式だと、差が開いたときに 1 を超えたり 0 を下回ったりしてしまう。
#   2 ** -1 は 1/2、2 ** -2 は 1/4（マイナスの指数は、半分にする回数）。
#   整数の 2 をマイナスの指数で冪乗すると、Ruby は有理数 (1/2) で返す。x を小数にしておけば、小数で返る。
#   数学では、2 のかわりに e（2.718…）を使うことが多い（Ruby では Math.exp(-x)）。坂の形は同じ。

# ---------------------------------------------------------------
# 戦いの決まり
# ---------------------------------------------------------------

# 与えるダメージを決める。low から high までの数を、さいころのように一つ選ぶ。
# 残りの HP より多くは減らさない（HP がマイナスにならないように）
def damage_for(hp, low, high)
  damage = rand(low..high)
  damage = hp if damage > hp
  damage
end

# 回復する量を決める。最大 HP は超えない。
# room は、最大 HP まで、あとどれだけ空きがあるか
def heal_amount(hp, max_hp, amount)
  room = max_hp - hp
  amount = room if amount > room
  amount
end

# rate % の確率で true を返す。rate が 20 なら、1 から 100 のうち 20 以下が出たとき（5 回に 1 回）
def encounter?(rate)
  rand(1..100) <= rate
end

AGI_SCALE = 2.0  # すばやさの差を、この数で割ってから使う。大きくすると、差が開いても確率がゆっくり変わる

# すばやさが agi のほうが、other_agi のほうより先に動ける確率（0 から 1）。逃げられる確率にも使う
# すばやさの差が 0 なら半分。差が開くほど、0 か 1 に近づく（上の「シグモイド関数」を参照）
def agi_chance(agi, other_agi)
  x = (agi - other_agi) / AGI_SCALE
  1 / (1 + 2 ** -x)
end

PHI = (1 + Math.sqrt(5)) / 2  # 黄金比。1.618…。PHI ** 2 は 2.618…（PHI + 1 と同じ）

# 会心の一撃のダメージの範囲。range のいちばん小さい数を PHI 倍、いちばん大きい数を PHI ** 2 倍にする。
# 5..8 なら 8..20。倍率は、レベルによらない。
# フィボナッチ数列（1, 1, 2, 3, 5, 8, 13, …）の、となりどうしの比は、PHI に近づいていく（8 / 5 = 1.6、13 / 8 = 1.625）
def critical_range(range)
  (range.min * PHI).to_i..(range.max * PHI**2).to_i
end

# HP の残りの割合で、ゲージの色を決める。8 割以上は緑、半分以上は黄、2 割以上は橙、それより少ないと赤。
# to_f で小数にしてから割る（整数どうしだと、191 / 240 は 0 になってしまう）。色の名前は、style.css の class の名前
def hp_color(hp, max_hp)
  ratio = hp.to_f / max_hp
  return "green" if ratio >= 0.8
  return "yellow" if ratio >= 0.5
  return "orange" if ratio >= 0.2

  "red"
end

# chance の確率（0 から 1）で true を返す。rand は、0 以上 1 未満の小数を一つ返す
def chance?(chance)
  rand < chance
end

# ---------------------------------------------------------------
# 地図の決まり
# ---------------------------------------------------------------
# 地図は、絵文字の二次元配列（world.rb の WORLD）。map[row][col] で、row 行 col 列のマスの絵文字が取り出せる。
# 行は上から、列は左から、0 で数え始める。

# 通れない地形。🌊 は海、🗻 は山、🌋 は火山。👸 の城は、門が開くまで入れない
BLOCKED = ["🌊", "🗻", "🌋", "👸"]

# 魔物に出会う地面。🍀 は草地、🏜️ は火山の灰が積もった荒れ地
WILD = ["🍀", "🏜️"]

# row 行 col 列が、地図の中にあるか。端からはみ出したところへは歩けない
def inside?(map, row, col)
  row >= 0 && row < map.length && col >= 0 && col < map[row].length
end

# 見た目は山でも、通れる峠（行, 列）。伝説の装備「コードの書」へ続く、秘密の道
PASSES = [[2, 9]]

# row 行 col 列へ、歩いて入れるか。blocked を渡すと、通れない地形を変えられる（装備で歩けるところが増えるとき）
def walkable?(map, row, col, blocked = BLOCKED)
  return false unless inside?(map, row, col)
  return true if PASSES.include?([row, col])

  !blocked.include?(map[row][col])
end

# 上下左右に一マス動くときの、行と列の増え方（行, 列）。上・下・左・右の順
NEIGHBORS = [[-1, 0], [1, 0], [0, -1], [0, 1]]

# row 行 col 列から、それぞれのマスまで何歩かの表を作る。行けないマスは nil
# 幅優先探索という探し方。近いマスから順に、一歩ずつ外側へ広げていく:
#   queue（順番待ちの列）の先頭のマスを取り出し、その上下左右で、まだ歩数の決まっていないマスに「ここ ＋ 1 歩」を書く。
#   書いたマスは、queue の後ろに並べる。queue が空になったら、行けるマスは全部調べ終わっている
def distances_from(map, row, col, blocked = BLOCKED)
  table = []
  map.each do |tiles|
    table.push(Array.new(tiles.length))
  end
  table[row][col] = 0
  queue = [[row, col]]
  while !queue.empty?
    here = queue.shift
    NEIGHBORS.each do |d_row, d_col|
      next_row = here[0] + d_row
      next_col = here[1] + d_col
      if walkable?(map, next_row, next_col, blocked) && table[next_row][next_col].nil?
        table[next_row][next_col] = table[here[0]][here[1]] + 1
        queue.push([next_row, next_col])
      end
    end
  end
  table
end

# 地図の画面に見せるマスの数（縦と横）。24 × 24 の世界のうち、勇者のまわりの 12 × 12 マスだけを描く
VIEW = 12

# 見える範囲の、はじめの行（列）。勇者が真ん中に来るようにして、地図の端では止める
# pos は勇者の行（列）、size は地図の行（列）の数。clamp(0, 12) は、0 より小さければ 0、12 より大きければ 12 にする
def view_start(pos, size)
  (pos - VIEW / 2).clamp(0, size - VIEW)
end

# monsters の割合に合わせて、魔物を一匹選ぶ。{ slime: 7, bat: 3 } なら、10 回に 7 回はスライム
# スライムを 7 つ、こうもりを 3 つ並べた配列を作り、sample で一つ選ぶ
def pick_monster(monsters)
  list = []
  monsters.each do |id, count|
    count.times do
      list.push(id)
    end
  end
  list.sample
end

# row 行 col 列が入っている地域（world.rb の ZONES の一つ）を返す。どこにも入っていなければ nil
def zone_at(zones, row, col)
  zones.each do |zone|
    return zone if zone[:rows].include?(row) && zone[:cols].include?(col)
  end
  nil
end
