# characters.rb ― 勇者と魔物の設計図（クラス）と、図鑑
#
# 勇者（Hero）と魔物（Monster）が、どんな値を持ち、何ができるかを決めるファイル。
# 画面のことは書かない。だから、ブラウザを開かなくても、check.rb でターミナルから確かめられる。
#
# ■ クラスの親子
#   Character（勇者と魔物に共通すること：名前・HP・ダメージを受ける・回復する）
#     ├ Hero    … 勇者。MP・経験値・レベル・ゴールド・薬・道具を持つ
#     └ Monster … 魔物。図鑑 monsters.yml から、自分のデータを受け取る
#   class Hero < Character と書くと、Hero は Character の持つメソッドを、そのまま使える（継承）。
#
# ■ 勇者の強さの決まり方
#   勇者の値は「レベルの素の値 ＋ 身に着けている装備のぶん」で、聞かれるたびに計算する。
#     つよさ   = LEVELS のつよさ   ＋ 剣
#     かしこさ = LEVELS のかしこさ ＋ 頭の装備 ＋ 手に持つ本
#     まもり   = LEVELS のまもり   ＋ 服や鎧
#   装備を「持っている道具の中で、種類ごとにいちばん強い一つ」と決めておくので、
#   買ったり売ったりしても、値を足したり引いたりしなくてよい。
#   冒険の書から戻すときも、レベルと持ち物を戻すだけで、全部の値がそろう。
#
# ■ 図鑑
#   魔物の図鑑 monsters.yml と、道具の図鑑 items.yml は、YAML という書き方のファイルにしてある。
#   数を調整するときは、Ruby のコードではなく、図鑑の数を書き換えればよい。
#
# ■ 読み込む順番
#   rules.rb の damage_for と heal_amount を使うので、rules.rb の後に読み込む。
#   図鑑を読む read_text は、ブラウザでは haruka.rb、ターミナルでは terminal.rb にあるので、それより後に読み込む。

require "yaml"

MEDICINE_MAX = 3       # 薬は、一つの種類につき、三つまで持てる（薬の種類と効き目は、下の MEDICINES）
START_GOLD = 50        # 出発のときに、王さまがくれるゴールド（はじめての西の村で、木の剣か旅人の服を一つ買える）
KING_GOLD = 50         # レベルが上がってから王さまに会うと、レベル × この数の旅費をくれる（レベル 2 で 100、レベル 3 で 150 ゴールド。お城の近くで遊ぶころに、装備を一つ二つそろえられる）
SELL_RATE = 2          # 売るときは、値段をこの数で割る（2 なら半分。整数の割り算なので、25 の半分は 12）
INN_PRICE = 3          # 宿代は、レベル × この数（レベル 1 で 3 ゴールド、レベル 8 で 24 ゴールド）
DAMAGE_SPREAD = 8      # 技のダメージは、力から 力 + 8 まで
BOOK_MP = 10           # コードの書で、最大 MP が増える量
CROWN_MAGIC = 1.5      # 叡智の冠で、魔法のダメージが何倍になるか（冠はかしこさも +15 するので、倍率は控えめにしてある）
BREATH_RATE = 3        # 炎を吐く魔物は、だいたいこの回数に 1 回、炎を吐く
CRITICAL_RATE = 0.25   # いちばん上のレベルで、こうげきが会心の一撃になる確率。レベルが低いほど、少なくなる
ARMOR_HP_STEPS = 1     # 紅玉の鎧で、HP が 1 回復する歩数（1 なら、一歩ごと）
ARMOR_MP_STEPS = 4     # 紅玉の鎧で、MP が 1 回復する歩数

# レベルごとの数。一行が一つのレベルで、上から Lv 1、Lv 2、…、Lv 8
#   exp      … そのレベルになるのに要る経験値（合計）
#   max_hp   … 最大 HP。一つ上がるごとに +20
#   max_mp   … 最大 MP。一つ上がるごとに +4
#   strength・wisdom・defense・agi … つよさ・かしこさ・まもり・すばやさ。どれも一つ上がるごとに +5
# 四つの力をそろえてあるので、「剣の +10 はレベル 2 つ分」と、すぐ比べられる。
# 次のレベルまでの経験値は 10, 20, 30, … と 10 ずつ広がる。剣や鎧は、一つでレベル 1〜2 つ分くらい
LEVELS = [
  { exp: 0, max_hp: 100, max_mp: 20, strength: 10, wisdom: 10, defense: 10, agi: 10 },
  { exp: 10, max_hp: 120, max_mp: 24, strength: 15, wisdom: 15, defense: 15, agi: 15 },
  { exp: 30, max_hp: 140, max_mp: 28, strength: 20, wisdom: 20, defense: 20, agi: 20 },
  { exp: 60, max_hp: 160, max_mp: 32, strength: 25, wisdom: 25, defense: 25, agi: 25 },
  { exp: 100, max_hp: 180, max_mp: 36, strength: 30, wisdom: 30, defense: 30, agi: 30 },
  { exp: 150, max_hp: 200, max_mp: 40, strength: 35, wisdom: 35, defense: 35, agi: 35 },
  { exp: 210, max_hp: 220, max_mp: 44, strength: 40, wisdom: 40, defense: 40, agi: 40 },
  { exp: 280, max_hp: 240, max_mp: 48, strength: 45, wisdom: 45, defense: 45, agi: 45 }
]

# 勇者の技と呪文。キーはプログラムの中の名前、name は画面に出す名前
#   攻撃の技 … power の力（つよさ か かしこさ）に bonus を足した数が、ダメージの元になる。mp は使う MP
#              color は、戦いの画面で飛ばす光の色
#   回復の呪文 … 最大 HP の heal % を回復する
# 「こうげき」のほかの呪文は、持っている道具（本や剣）が教えてくれる（items.yml の spells）
SKILLS = {
  attack: { name: "こうげき", power: :strength, bonus: 0, mp: 0 },
  light: { name: "ひかりの一撃", power: :wisdom, bonus: 0, mp: 10, color: "#f5b800" },
  fire: { name: "ファイヤ", power: :wisdom, bonus: 12, mp: 10, color: "#e8541c" },
  lightning: { name: "ライトニング", power: :wisdom, bonus: 24, mp: 15, color: "#8a6cff" },
  white_light: { name: "白い光", power: :wisdom, bonus: 40, mp: 20, color: "#ffffff" },
  code_repair: { name: "精霊の微笑み", heal: 40, mp: 4 },     # 最大 HP の 4 割を回復する
  astral_restore: { name: "聖女の癒やし", heal: 70, mp: 8 },  # 7 割
  genesis_overdrive: { name: "女神の聖餐", heal: 100, mp: 24 }  # 全部
}

# 薬。回復の呪文と同じで、最大 HP の heal % を回復する。price は値段（エリクサーは、店では売っていない）
# 決まった数（たとえば 30）ではなく割合にしてあるので、レベルが上がって最大 HP が増えても、薬が弱くならない
MEDICINES = {
  herb: { name: "やくそう", heal: 40, price: 10 },
  potion: { name: "ポーション", heal: 70, price: 20 },  # 潮風の村と火の山の里の武器屋に並ぶ
  elixir: { name: "エリクサー", heal: 100 }            # 世界に一つだけ。大魔王の城の南の大樹（field.rb の ELIXIR_TREE）
}

# 魔物と道具の図鑑を、YAML のファイルから読む。
# symbolize_names: true で、キーを文字列ではなくシンボルにする（MONSTERS[:slime][:name] のように書ける）
MONSTERS = YAML.load(read_text("monsters.yml"), symbolize_names: true)
ITEMS = YAML.load(read_text("items.yml"), symbolize_names: true)

# 勇者と魔物に共通すること
class Character
  attr_reader :name, :hp, :max_hp  # 外から読めるようにする値（書き換えはできない）

  def initialize(name, max_hp)
    @name = name
    @max_hp = max_hp
    @hp = max_hp
  end

  # range のどれかのダメージを受ける。受けた量を返す
  def take_damage(range)
    damage = damage_for(@hp, range.min, range.max)
    @hp -= damage
    damage
  end

  # amount だけ回復する。回復した量を返す。最大 HP は超えない
  def heal(amount)
    amount = heal_amount(@hp, max_hp, amount)
    @hp += amount
    amount
  end

  # まだ戦えるか（HP が 0 より多いか）
  def alive?
    @hp > 0
  end
end

# 勇者は、MP と薬とゴールドも持つ。経験値で強くなり、道具を持てる
class Hero < Character
  attr_reader :mp, :medicines, :exp, :level, :gold, :items, :reward_level

  # 冒険を始めるときの勇者。super で、親の Character の initialize に名前と最大 HP を渡す
  def initialize
    super("勇者 未來", LEVELS[0][:max_hp])
    @mp = LEVELS[0][:max_mp]
    @medicines = { herb: 1, potion: 0, elixir: 0 }  # 持っている薬の数
    @exp = 0
    @level = 1
    @gold = START_GOLD
    @items = [:parka, :star_note]  # はじめの持ち物は、パーカーと星のノート（items.yml）
    @steps = 0   # 地図を歩いた歩数（紅玉の鎧の MP の回復に使う。冒険の書にはしまわない）
    @reward_level = 1  # 王さまから旅費をもらったレベル。出発のときの 50 ゴールドで、もうもらっている
  end

  # 今のレベルの数（LEVELS の一行）。配列は 0 から数えるので、レベル 1 は LEVELS[0]
  def stats
    LEVELS[@level - 1]
  end

  # 最大 HP。Character の max_hp を、レベルの表から引くように上書きする
  def max_hp
    stats[:max_hp]
  end

  # 最大 MP。レベルの MP に、コードの書のぶんを足す
  def max_mp
    mp = stats[:max_mp]
    mp += BOOK_MP if has?(:code_book)
    mp
  end

  # kind の道具のうち、いちばん強いもの（身に着ける装備）。一つもなければ nil
  # kind は "weapon"（剣）・"armor"（服や鎧）・"head"（頭）・"book"（本）のどれか（items.yml の kind と同じ文字列）。
  # best.nil? || … の || は、左が true なら右を調べないので、best が nil のときに ITEMS[best] を見ずにすむ。
  def equipment(kind)
    best = nil
    @items.each do |id|
      item = ITEMS[id]
      next if item[:kind] != kind

      best = id if best.nil? || item_power(id) > item_power(best)
    end
    best
  end

  # id の道具で足される数。grow のある道具（コードの書）は、持ち主と一緒に育つ（レベル × grow）
  # 峠で手に入れたばかりのレベル 1 では +4。レベル 8 では +32 になり、古代の書の +22 を追い越す
  def item_power(id)
    item = ITEMS[id]
    return @level * item[:grow] if item[:grow]

    item[:power]
  end

  # kind の装備で足される数。その種類の装備がなければ 0
  def equipment_power(kind)
    id = equipment(kind)
    return 0 if id.nil?

    item_power(id)
  end

  # つよさ。レベルのつよさに、剣のぶんを足す。「こうげき」の強さを決める
  def strength
    stats[:strength] + equipment_power("weapon")
  end

  # かしこさ。レベルのかしこさに、頭の装備と、手に持つ本のぶんを足す。
  # かしこさは呪文の強さを決めるので、高い本ほど呪文が強くなる（こうげきは、つよさで決まる）
  def wisdom
    stats[:wisdom] + equipment_power("head") + equipment_power("book")
  end

  # まもり。レベルのまもりに、服や鎧のぶんを足す
  def defense
    stats[:defense] + equipment_power("armor")
  end

  # すばやさ。先に動けるか、逃げられるかを決める（rules.rb の agi_chance）
  def agi
    stats[:agi]
  end

  # まもりのぶんだけ、受けるダメージを減らす。いちばん小さくても 1
  # super(low..high) は、親の Character の take_damage を、減らした範囲で呼ぶ。HP を減らす仕事は親と同じ。
  def take_damage(range)
    low = range.min - defense
    high = range.max - defense
    low = 1 if low < 1
    high = 1 if high < 1
    super(low..high)
  end

  # 魔法のダメージの倍率。叡智の冠があれば 1.5 倍
  def magic_rate
    rate = 1
    rate = CROWN_MAGIC if has?(:wisdom_crown)
    rate
  end

  # id の呪文を覚えているか。持っている道具のどれかが教えてくれる
  # items.yml の spells は、YAML から読むので "light" のような文字列。だから id.to_s と比べる。
  def learned?(id)
    @items.each do |item|
      spells = ITEMS[item][:spells]
      return true if spells && spells.include?(id.to_s)
    end
    false
  end

  # 覚えている技と呪文。SKILLS に書いた順に並べる。「こうげき」は、いつでも使える
  def skills
    list = []
    SKILLS.each_key do |id|
      list.push(id) if id == :attack || learned?(id)
    end
    list
  end

  # id の技で使う MP。コードの書があれば半分（整数どうしの割り算なので、15 の半分は 7）
  def mp_cost(id)
    cost = SKILLS[id][:mp]
    cost /= 2 if has?(:code_book)
    cost
  end

  # id の技を使えるか（MP が足りるか）
  def can_use?(id)
    @mp >= mp_cost(id)
  end

  # id の攻撃の技を使う。MP を減らして、ダメージの範囲を返す
  # 「こうげき」はつよさで、呪文はかしこさで決まる。呪文だけ、叡智の冠の倍率が掛かる
  def use_skill(id)
    @mp -= mp_cost(id)
    skill = SKILLS[id]
    if skill[:power] == :strength
      power = strength + skill[:bonus]
      rate = 1
    else
      power = wisdom + skill[:bonus]
      rate = magic_rate
    end
    # 1.5 を掛けると小数になることがある（61 * 1.5 は 91.5）。to_i で小数を切り捨てて、整数にする
    (power * rate).to_i..((power + DAMAGE_SPREAD) * rate).to_i
  end

  # 最大 HP の percent % を回復する。回復した量を返す
  # 掛けてから 100 で割る（先に割ると、整数の割り算で 0 になってしまう）
  def heal_percent(percent)
    heal(max_hp * percent / 100)
  end

  # id の回復の呪文を使う。回復した量を返す
  def cast_heal(id)
    @mp -= mp_cost(id)
    heal_percent(SKILLS[id][:heal])
  end

  # id の薬を使えるか。持っていて、HP が減っていれば使える
  def can_use_medicine?(id)
    @medicines[id] > 0 && @hp < max_hp
  end

  # id の薬を使う。回復した量を返す
  def use_medicine(id)
    @medicines[id] -= 1
    heal_percent(MEDICINES[id][:heal])
  end

  # id の薬を一つ足す。もう持てなければ false を返す
  def add_medicine(id)
    return false if @medicines[id] >= MEDICINE_MAX

    @medicines[id] += 1
    true
  end

  # こうげき（つよさの技）が、会心の一撃になる確率。レベル 8 で CRITICAL_RATE、レベル 1 でその 8 分の 1（約 3%）。
  # CRITICAL_RATE が小数なので、* @level / LEVELS.length も小数の計算になる（0.25 * 7 / 8 は 0.21875）
  def critical_chance
    CRITICAL_RATE * @level / LEVELS.length
  end

  # 今のこうげきが、会心の一撃になるか（rules.rb の chance? を使う）
  def critical?
    chance?(critical_chance)
  end

  # 地図を一歩歩く。紅玉の鎧を持っていれば、ARMOR_HP_STEPS 歩ごとに HP が 1、ARMOR_MP_STEPS 歩ごとに MP が 1 回復する。
  # HP は、Character の heal で、最大 HP を超えない。MP は、最大 MP より少ないときだけ増やす。
  # @steps % ARMOR_MP_STEPS は、歩数を 4 で割った余り。0 になるのは、4 歩・8 歩・12 歩……のとき。
  # どんな数も 1 で割った余りは 0 なので、ARMOR_HP_STEPS が 1 なら、HP は一歩ごとに回復する
  def walk
    @steps += 1
    return unless has?(:ruby_armor)

    heal(1) if @steps % ARMOR_HP_STEPS == 0
    @mp += 1 if @steps % ARMOR_MP_STEPS == 0 && @mp < max_mp
  end

  # 休む。HP と MP が満タンになる
  def rest
    @hp = max_hp
    @mp = max_mp
  end

  # レベル level になるまでに、あといくつ経験値が要るか。もうなっていれば、0 か、それより小さい数
  def exp_to_level(level)
    LEVELS[level - 1][:exp] - @exp
  end

  # 次のレベルまでに、あといくつ経験値が要るか。いちばん上のレベルなら nil
  def exp_to_next
    return nil if @level >= LEVELS.length

    exp_to_level(@level + 1)
  end

  # 王さまからもらう旅費。前にもらってからレベルが上がっていれば、レベル × KING_GOLD。上がっていなければ 0
  # 一つのレベルで一度だけもらえるように、もらったレベルを @reward_level に覚えておく
  def travel_money
    return 0 if @level <= @reward_level

    @reward_level = @level
    amount = @level * KING_GOLD
    @gold += amount
    amount
  end

  # 経験値を受け取る。レベルが上がったら true を返す
  # 一度にたくさんもらうと、二つ以上上がることもあるので、if ではなく while で、次のレベルに届くかぎり上げる
  def gain_exp(amount)
    @exp += amount
    up = false
    while @level < LEVELS.length && @exp >= LEVELS[@level][:exp]
      @level += 1
      up = true
    end
    up
  end

  # ゴールドを受け取る（魔物を倒したとき）
  def gain_gold(amount)
    @gold += amount
  end

  # 宿代。レベルが上がるほど高くなる
  def inn_price
    @level * INN_PRICE
  end

  # ゴールドを払う（宿代）。払えたら true、足りなければ false を返す
  def pay(amount)
    return false if @gold < amount

    @gold -= amount
    true
  end

  # 負けたら、ゴールドを半分落とす
  def lose_gold
    @gold /= 2
  end

  # id の道具を持っているか
  def has?(id)
    @items.include?(id)
  end

  # 道具を手に入れる。手に入れたら true、もう持っていたら false を返す（同じ道具は一つしか持たない）
  def get_item(id)
    return false if has?(id)

    @items.push(id)
    true
  end

  # 店で買った本を、もう持っているか。星のノートとコードの書には、値段がない（店で買えない）
  def bought_book?
    @items.each do |id|
      item = ITEMS[id]
      return true if item[:kind] == "book" && item[:price]
    end
    false
  end

  # id の道具を買う値段。はじめの一冊の本は、本屋がおまけして、半分にしてくれる
  def buy_price(id)
    item = ITEMS[id]
    return item[:price] / 2 if item[:kind] == "book" && !bought_book?

    item[:price]
  end

  # 道具を買う。買えたら true を返す。もう持っているか、ゴールドが足りなければ false
  def buy(id)
    price = buy_price(id)
    return false if has?(id) || @gold < price

    @gold -= price
    get_item(id)
  end

  # id の道具を売れるか。身に着けている装備も、パーカーも、魔物が落とした品も売れる
  # （どうしても本が欲しいときは、剣も鎧も売り払って買える）。売れないのは、次の二つだけ。
  #   伝説の装備（items.yml の legendary: true）：世界に一つしかない。売ると、火山を歩けなくなったり、
  #     城に入れなくなったりする（field.rb の blocked_tiles は has? で決めている）
  #   本：呪文は、持っている道具の spells から覚えるので、売ると忘れてしまう
  # legendary を書いていない道具では、item[:legendary] は nil。if の中では false と同じに扱われる
  def sellable?(id)
    return false unless has?(id)

    item = ITEMS[id]
    return false if item[:legendary]
    return false if item[:kind] == "book"

    true
  end

  # id の道具を売ったときに、もらえるゴールド（値段の半分）
  def sell_price(id)
    ITEMS[id][:price] / SELL_RATE
  end

  # 道具を売る。売れたら true を返す。@items.delete(id) は、配列からその値を取り除く
  # 身に着けていた剣を売ると、次に強い剣を身に着ける。一本もなければ equipment は nil で、つよさはレベルの数だけ
  def sell(id)
    return false unless sellable?(id)

    @gold += sell_price(id)
    @items.delete(id)
    true
  end

  # id の薬を買う。買えたら true を返す。ゴールドが足りないか、もう三つあれば false
  def buy_medicine(id)
    price = MEDICINES[id][:price]
    return false if @gold < price || @medicines[id] >= MEDICINE_MAX

    @gold -= price
    add_medicine(id)
  end

  # 冒険の書から、勇者を元に戻す。data は、game.rb の save_adventure がしまった Hash
  # 最大 HP やつよさは、レベルと持ち物から計算できるので、しまっていない
  def restore(data)
    data["items"].each do |id|
      get_item(id)
    end
    @level = data["level"]
    @hp = data["hp"]
    @mp = data["mp"]
    @medicines = data["medicines"]
    @exp = data["exp"]
    @gold = data["gold"]
    @reward_level = data["reward_level"]
  end
end

# 魔物は、図鑑から自分のデータを受け取る。Monster.new(:slime) で、スライムが一匹できる
class Monster < Character
  attr_reader :id, :image, :background, :exp, :gold, :agi

  def initialize(id)
    data = MONSTERS[id]
    super(data[:name], data[:max_hp])
    @id = id
    @attack = data[:attack]          # こうげきのダメージの範囲
    @breath = data[:breath]          # 炎のダメージの範囲。炎を吐かない魔物は nil
    @agi = data[:agi]                # すばやさ
    @image = data[:image]            # 戦いの画面に出す絵
    @background = data[:background]  # 戦いの画面の背景の絵。大魔王だけが持つ（ほかの魔物は nil）
    @exp = data[:exp]                # 倒すともらえる経験値
    @gold = data[:gold]              # 倒すともらえるゴールド
    @drop = data[:drop]              # 落とす道具。落とさない魔物は nil
    @drop_rate = data[:drop_rate]    # 何回に一回くらい落とすか
  end

  # 倒されたときに落とす道具。落とさなければ nil
  # rand(@drop_rate) は 0 から @drop_rate - 1 のどれか。0 が出たときだけ落とす（だいたい @drop_rate 回に 1 回）。
  # YAML の drop は文字列なので、to_sym で図鑑のキーと同じシンボルにする。
  def drop_item
    return nil if @drop.nil?
    return nil unless rand(@drop_rate) == 0

    @drop.to_sym
  end

  # turn ターン目に、target を攻撃する。記録に出す文を返す
  def act(target, turn)
    # 炎を吐ける魔物は、ときどき炎を吐く。rand(3) は 0・1・2 のどれか。0 になるのは、だいたい三回に一回
    if @breath && rand(BREATH_RATE) == 0
      damage = target.take_damage(@breath)
      "#{@name}は ほのおを はいた！ #{target.name}に #{damage} のダメージ！"
    else
      damage = target.take_damage(@attack)
      "#{@name}の こうげき！ #{target.name}に #{damage} のダメージ！"
    end
  end
end
