# village.rb ― 村の画面
#
# 村 ⛺ と出発のお城 🏰 の画面を受け持つファイル。地図で村のマスに着くと、field.rb の arrive が enter_village を呼ぶ。
# 村の画面には、家の形のボタンが並ぶ（index.html の <button class="house">）。
#
# ■ 村の画面の流れ
#   enter_village（地図の画面から、村の画面へ）
#     ├ 村長・長老 → meet_chief（村の話と、目指すレベル）
#     ├ 武器屋・本屋 → open_shop（品を選択欄に並べる）→「かう」→ buy_goods
#     ├ 買取屋 → update_sell_list（売れる道具を選択欄に並べる）→「うる」→ sell_goods
#     ├ 宿屋 → stay_at_inn（HP と MP が満タンになる。負けたら、最後に泊まった宿屋で目を覚ます）
#     ├ 王さま（出発のお城だけ）→ meet_king（次のレベルまでの経験値と、旅費）
#     └ でぐち → leave_village（地図の画面へ）
#
# ■ 使う部品
#   ゴールドと持ち物（pay・buy・sell・inn_price など）と薬の表 MEDICINES は characters.rb、
#   道具の図鑑は items.yml、画面を動かす部品は haruka.rb にある。

# 三つの村。キーは村の場所 [行, 列]。値の Hash に、村のことを書く:
#   name    … 村の名前
#   speaker … 話す人。西と南東の村は村長、東の里は長老
#   talk    … 話す人の言葉。次に行くところの手がかりになっている
#   goal    … 次へ進む前に、目指すとよいレベル（橋の向こうはレベル 3、北の荒れ地はレベル 5、大魔王はレベル 7）
#   shop    … 武器屋に並ぶ品（武器・防具・帽子と薬）。:herb と :potion は薬（characters.rb の MEDICINES）
#   books   … 本屋に並ぶ本。本を手に持つと、かしこさが上がり、呪文を覚える
# 村長の言葉と目指すレベルは、meet_chief で「。」でつないで見せる
VILLAGES = {
  [4, 4] => {
    name: "🌳 木漏れ日の村 🌳",
    speaker: "村長",
    talk: "北の 山には、一つだけ 越えられる 峠が あるそうじゃ。それから、橋の 向こうの 魔物は 手ごわい。この あたりで、力を つけなされ",
    goal: 3,
    shop: [:herb, :wooden_sword, :bronze_sword, :travel_clothes, :leather_armor, :star_bandana],
    books: [:adventurer_notebook]
  },
  [21, 15] => {
    name: "🌊 潮風の村 🌊",
    speaker: "村長",
    talk: "北の 果ての 神殿には、炎をも 断つ 剣が ねむって おる。北の 荒れ地の 魔物は、さらに 手ごわい",
    goal: 5,
    shop: [:herb, :potion, :red_copper_sword, :study_hat],
    books: [:grimoire_copy]
  },
  [10, 20] => {
    name: "🌋 火の山の里 🌋",
    speaker: "長老",
    talk: "火の山に かこまれた 城には、門が ない。むかしからの 言い伝えでは、叡智の冠を かぶる 者には 壁の すき間が 見え、ルビーの剣を 持つ 者は それを 切り開ける という。大魔王は、伝説の 装備が そろっても たやすくは 倒せぬ",
    goal: 7,
    shop: [:herb, :potion],
    books: [:ancient_book]
  }
}

# 出発のお城。村と同じ画面で、家は王さまと宿屋と出口だけ。宿屋は、ただで泊まれる
CASTLE = { name: "🏰 出発の お城 🏰" }

# ---------------------------------------------------------------
# 店（武器屋・本屋・買取屋）
# ---------------------------------------------------------------
# 店の品には、薬（characters.rb の MEDICINES）と、道具（items.yml の ITEMS）の二種類がある。
# どちらも :herb や :wooden_sword のようなシンボルで呼ぶので、MEDICINES.key?(id) で、どちらかを見分ける。

# id の品の名前
def goods_name(id)
  return MEDICINES[id][:name] if MEDICINES.key?(id)

  ITEMS[id][:name]
end

# id の品の、店に出す見出し。装備なら、足される数も添える（「銅の剣（つよさ +7） 75 ゴールド」のように）
def goods_label(id)
  if MEDICINES.key?(id)
    medicine = MEDICINES[id]
    return "#{medicine[:name]}（HP #{medicine[:heal]}% 回復） #{medicine[:price]} ゴールド"
  end

  item = ITEMS[id]
  # 装備の種類ごとに、どの力が上がるか
  power = { "weapon" => "つよさ", "armor" => "まもり", "head" => "かしこさ", "book" => "かしこさ" }[item[:kind]]
  label = item[:name]
  label += "（#{power} +#{item[:power]}）" if power
  "#{label} #{@hero.buy_price(id)} ゴールド"
end

# id の道具で覚えた呪文のお知らせ。呪文を教えない道具なら、空の文字列
# spells のない道具では ITEMS[id][:spells] は nil。|| [] で、そのときは空の配列を使う
def learned_news(id)
  text = ""
  spells = ITEMS[id][:spells] || []
  spells.each do |spell|
    text += " #{SKILLS[spell.to_sym][:name]}を おぼえた！"
  end
  text
end

# 店を開く。並ぶ品を、買う選択欄に入れる。武器屋と本屋で、並ぶ品を入れ替える。売る欄は隠す
def open_shop(goods)
  clear("goods")
  goods.each do |id|
    add_option("goods", id, goods_label(id))
  end
  visible("sell", false)
  visible("shop", true)
end

# 売れる道具を、売る選択欄に入れ直す。一つもなければ、売る欄を隠す
# 買取屋を押したときと、売ったあとに呼ぶ。売れる道具の数を返す
def update_sell_list
  clear("sell-goods")
  count = 0
  @hero.items.each do |id|
    next unless @hero.sellable?(id)  # 伝説の装備と本は売れない（characters.rb の sellable?）

    add_option("sell-goods", id, "#{ITEMS[id][:name]} #{@hero.sell_price(id)} ゴールド")
    count += 1
  end
  visible("shop", false)
  visible("sell", count > 0)
  count
end

# 選んだ道具を売る
def sell_goods
  id = selected("sell-goods").to_sym
  price = @hero.sell_price(id)
  if @hero.sell(id)
    play_se(:buy)
    show("village-message", "#{ITEMS[id][:name]}を うった！ #{price} ゴールドを うけとった")
  end
  update_sell_list
  update_village
end

# ---------------------------------------------------------------
# 村の画面
# ---------------------------------------------------------------

# 村の画面に、勇者の今の状態を写す
def update_village
  show("village-status", "#{@hero.name} Lv #{@hero.level}　HP #{@hero.hp} / #{@hero.max_hp}　MP #{@hero.mp} / #{@hero.max_mp}")
  show("village-items", "#{@hero.gold} ゴールド　くすり #{medicine_names}　そうび #{equipment_names}")
end

# 村に入る。地図の画面から、村の画面へ。@village に、今いる村の表を覚えておく
# 出発のお城も、同じ画面で見せる。家を王さまと宿屋と出口だけにして、class="castle" で一段に並べる
def enter_village
  @village = VILLAGES[[@row, @col]]
  @village = CASTLE if [@row, @col] == [START_ROW, START_COL]
  castle = @village == CASTLE
  @screen = :village
  visible("map-screen", false)
  visible("village-screen", true)
  visible("shop", false)
  visible("sell", false)
  # お城では、村長・武器屋・買取屋・本屋の家を隠し、王さまの家だけを見せる
  ["chief", "weapon-shop", "buyer", "book-shop"].each do |house|
    visible(house, !castle)
  end
  visible("king", castle)
  if castle
    set_class("houses", "village castle")
  else
    set_class("houses", "village")
  end
  show("village-name", @village[:name])
  show("village-message", "旅の かた、ようこそ！")
  update_village
end

# 村を出る。村の画面から、地図の画面へ
def leave_village
  @screen = :field
  update_field_medicines
  visible("village-screen", false)
  visible("map-screen", true)
  show("event", "")
  update_field
end

# 宿屋に泊まる。宿代を払うと、HP と MP が満タンになり、負けたときの戻り先も、この村になる
# 宿代は、レベル × 3 ゴールド（characters.rb の inn_price）。出発のお城の宿屋は、ただで泊まれる
def stay_at_inn
  price = @hero.inn_price
  price = 0 if @village == CASTLE
  visible("shop", false)
  visible("sell", false)
  if @hero.pay(price)
    @hero.rest
    @home_row = @row
    @home_col = @col
    play_se(:heal)
    if price == 0
      show("village-message", "宿屋「王さまの お客さまから、お代は いただけません。ゆっくり お休みください」 HP と MP が かいふくした！")
    else
      show("village-message", "宿屋「#{price} ゴールド いただきます。ゆっくり お休みください」 HP と MP が かいふくした！")
    end
  else
    show("village-message", "宿屋「お一人 #{price} ゴールドです」 ゴールドが たりない……")
  end
  update_village
end

# 村長に会う。村の話のあとに、目指すレベルまでの経験値を教えてくれる
# 言葉を配列 words に入れておき、最後に「。」でつないで一つの文にする
def meet_chief
  visible("shop", false)
  visible("sell", false)
  goal = @village[:goal]
  words = [@village[:talk]]
  rest = @hero.exp_to_level(goal)
  if rest > 0
    words.push("レベル #{goal} を 目指しなされ。あと #{rest} の 経験値じゃ")
  else
    words.push("そなたは もう、レベル #{goal} に なって おるな。先へ 進みなされ")
  end
  show("village-message", "#{@village[:speaker]}「#{words.join("。")}」")
end

# 王さまに会う。次のレベルまでの経験値を教えてくれる。レベルが上がっていれば、旅費もくれる
# 言葉を配列に入れておき、「。」でつなぐ。旅費をもらえないときは、最後の一文がない
def meet_king
  visible("shop", false)
  visible("sell", false)
  words = ["遙香姫を 早く 助け出して おくれ"]
  rest = @hero.exp_to_next
  if rest
    words.push("そなたが 次の レベルに なるには、あと #{rest} の 経験値が 必要じゃ")
  else
    words.push("そなたは もう、誰よりも 強い")  # いちばん上のレベルまで上がっていると、exp_to_next は nil
  end
  money = @hero.travel_money
  words.push("旅費に するが よい") if money > 0
  text = "王さま「#{words.join("。")}」"
  text += " #{money} ゴールドを もらった！" if money > 0
  show("village-message", text)
  update_village
end

# 選んだ品を買う。買えなかったときは、なぜ買えないかを知らせる
#   薬が、もう三つある … 「もう もてない」
#   装備を、もう持っている … 「それは もう もっている」
#   どちらでもない … ゴールドが足りない
# はじめの一冊の本は半額なので、買ったあとは本屋の品を並べ直して、元の値段に戻す
def buy_goods
  id = selected("goods").to_sym
  medicine = MEDICINES.key?(id)
  first_book = !medicine && ITEMS[id][:kind] == "book" && !@hero.bought_book?
  if medicine
    bought = @hero.buy_medicine(id)
  else
    bought = @hero.buy(id)
  end
  if bought && medicine
    play_se(:buy)
    show("village-message", "#{goods_name(id)}を かった！")
  elsif bought
    play_se(:buy)
    update_field_spells
    text = "#{goods_name(id)}を かった！#{learned_news(id)}"
    text = "本屋「がんばるんだよ」 #{text}" if first_book
    show("village-message", text)
    open_shop(@village[:books]) if first_book  # 本の値段を、元に戻して並べ直す
  elsif medicine && @hero.medicines[id] >= MEDICINE_MAX
    show("village-message", "#{goods_name(id)}は もう もてない")
  elsif !medicine && @hero.has?(id)
    show("village-message", "それは もう もっている")
  else
    show("village-message", "ゴールドが たりない……")
  end
  update_village
end

# ---------------------------------------------------------------
# ボタン
# ---------------------------------------------------------------
# ここから下は、ファイルを読み込んだときにすぐ実行される（field.rb の「ボタンとキー」と同じ）。

# 店の「かう」
on_click("buy") do
  buy_goods
end

# 村の家のボタン。どの家も、index.html の <button class="house">
on_click("chief") do
  meet_chief
end

on_click("weapon-shop") do
  open_shop(@village[:shop])
  show("village-message", "武器屋「いらっしゃい！ 何を 買って いくかね？」")
end

on_click("buyer") do
  if update_sell_list > 0
    show("village-message", "買取屋「何を 売って くれるのかね？」")
  else
    show("village-message", "買取屋「おや、売れる ものを 持って いないようだね」")
  end
end

on_click("inn") do
  stay_at_inn
end

# 本屋。まだ一冊も買っていなければ、はじめの一冊を半額にしてくれる
on_click("book-shop") do
  open_shop(@village[:books])
  if @hero.bought_book?
    show("village-message", "本屋「よい 本は、よい 友だよ」")
  else
    show("village-message", "勇者「お金は ないんですけれど、遙香姫を 助けに 行きたいんです」 本屋「その 心意気、気に入った！ はじめの 一冊は、半額に して おこう」")
  end
end

on_click("king") do
  meet_king
end

on_click("exit") do
  leave_village
end

# 買取屋の「うる」
on_click("sell-button") do
  sell_goods
end
