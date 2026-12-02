# haruka.rb ― ブラウザと Ruby をつなぐ部品
#
# このゲームは、ブラウザの中で動く Ruby（ruby.wasm）で書いてある。
# ブラウザの画面（ボタン・文字・絵・音）は、もともと JavaScript という言葉で動かすものなので、
# Ruby から直接さわるには、少し手間がかかる。その手間を、このファイルの部品がまとめて引き受ける。
# ほかのファイル（field.rb・battle.rb など）は、ここにある部品だけを使って画面を動かす。
# だから、ほかのファイルを読むときは、JavaScript のことを知らなくてもよい。
#
# このファイルを書いたのは、ゲームを作った未來の、近所に住む幼なじみのお姉さん、遙香。
# 未來が「こういうことがしたい」と言うたびに、一緒に一つずつ書き足していった。
#
# ■ 部品の一覧（使い方の例 … することの順）
#   画面の文字とボタン
#     show("slime-hp", "スライム HP 18")   … その id の場所に、文字を表示する
#     on_click("attack") do 〜 end         … ボタンが押されたら、do 〜 end を実行する
#     add_log("log", "文字")              … 箇条書きの最後に、一行足す
#     clear("log")                        … 中身を、空にする
#     enable("attack", false)             … ボタンを押せないようにする（true で押せるように戻す）
#     gauge("hero-hp-bar", 70, 100)       … ゲージを、100 のうち 70 まで伸ばす
#     set_class("hero-hp-bar", "green")   … その場所の class を変える（CSS で色などを変えるため）
#     show_image("enemy-image", "images/dragon.svg") … 画像を、ほかの絵に替える
#   選ぶ欄とキー
#     add_option("enemy", :dragon, "ドラゴン")       … 選ぶ欄に、選択肢を一つ足す
#     selected("enemy")                              … 選ぶ欄で、いま選ばれている値を、文字列で返す
#     on_change("enemy") do 〜 end                   … 選ぶものが変わったら、do 〜 end を実行する
#     on_key do |key| 〜 end                         … キーが押されたら、do 〜 end を実行する。key はキーの名前
#     visible("battle-screen", true)                 … その場所を見せる（false で隠す）
#   しまう・読む
#     save_text("adventure", text)                   … 文字列を、adventure という名前でブラウザにしまう
#     load_text("adventure")                         … しまった文字列を返す。まだなければ nil
#     read_text("monsters.yml")                      … ページと同じサーバーから、ファイルの中身を文字列で返す
#   キャンバスに描いて、動かす
#     paint("screen", x, y, width, height, color)    … キャンバスに、四角を一つ塗る
#     load_images(paths) do 〜 end                   … 絵のファイルを全部読み込み、終わったら do 〜 end を実行する
#     draw_image("stage", src, x, y, width, height)  … キャンバスに、読み込んだ絵を描く
#     every_frame do 〜 end                          … 一コマごとに do 〜 end を実行する。最後の値が true のあいだ続く
#   音
#     start_sound                                    … 音を鳴らす準備をする。人がボタンなどを操作したあとに呼ぶ
#     sound_ready?                                   … 準備ができていれば true
#     sound_time                                     … 音の時計。準備をしてから何秒たったか
#     set_volume(0.6)                                … 音の大きさを、0（消す）から 1 で決める
#     play_tone("se", 440, at, 0.5, "sine")          … 音の時計の at 秒から 0.5 秒、440 Hz の正弦波を鳴らす
#     stop_sound("bgm")                              … bgm の通り道の音を、予約したものもまとめて止める
#
# ■ id とは
#   index.html の <button id="attack"> のように、HTML の要素に付けた名前のこと。
#   部品は、この id を手がかりに、ページの中のどの場所を動かすかを決める。
#
# ■ JS.global とは
#   Ruby から見た、ブラウザの JavaScript の世界の入り口。
#   JS.global[:document] は、いま開いているページ全体を表す。
#   getElementById(id) で、その id の要素を一つ取り出せる。
#   要素[:textContent] のように [:名前] と書くと、JavaScript の「プロパティ（要素の持つ値）」を読み書きできる。

# ブラウザの機能（JavaScript の世界）を、Ruby から使えるようにする
require "js"

# ---------------------------------------------------------------
# 画面の文字とボタン
# ---------------------------------------------------------------

# id の場所に、文字を表示する。数を渡しても、to_s で文字列にしてから出す
def show(id, text)
  JS.global[:document].getElementById(id)[:textContent] = text.to_s
end

# id のボタンが押されたら、do から end までを実行する
# &action は、呼ぶ側が書いた do 〜 end を、そのまま受け取る書き方。
# addEventListener は、「click（押された）という出来事が起きたら、これを呼んで」とブラウザに頼む JavaScript の機能
def on_click(id, &action)
  JS.global[:document].getElementById(id).addEventListener("click") do
    action.call
  end
end

# id の箇条書き（<ul>）の最後に、一行（<li>）足す。戦いの記録を並べるのに使う
def add_log(id, text)
  item = JS.global[:document].createElement("li")
  item[:textContent] = text.to_s
  JS.global[:document].getElementById(id).appendChild(item)
end

# id の場所の最後に、一マス（<span>）足す。地図のマスを並べるのに使う。何列で折り返すかは、CSS の grid（style.css の .map）で決める
def add_cell(id, text)
  cell = JS.global[:document].createElement("span")
  cell[:textContent] = text.to_s
  JS.global[:document].getElementById(id).appendChild(cell)
end

# id の中身を、空にする
def clear(id)
  JS.global[:document].getElementById(id)[:textContent] = ""
end

# id のボタンを、押せる（true）か、押せない（false）にする
# HTML のボタンには disabled（押せない）という値があるので、on の反対（!on）を入れる
def enable(id, on)
  JS.global[:document].getElementById(id)[:disabled] = !on
end

# id のゲージ（<progress>）を、最大 max のうち value まで伸ばす。HP・MP・経験値のゲージに使う
def gauge(id, value, max)
  # progress 要素の max（最大）と value（今の値）を書き換える。
  # 最大を先に決めておかないと、value が最大を超えたときに、正しく伸びない
  bar = JS.global[:document].getElementById(id)
  bar[:max] = max
  bar[:value] = value
end

# id の場所の class を、name にする。CSS で、class ごとに見た目を変えられる。
# HP のゲージの色（green・yellow・orange・red）や、音のボタンの白黒の反転に使う。
# className は、HTML の class="…" のこと（Ruby の class と区別するため、JavaScript ではこの名前になっている）
def set_class(id, name)
  JS.global[:document].getElementById(id)[:className] = name
end

# id の画像を、src の絵に替える。戦う魔物が変わったときに使う
def show_image(id, src)
  # img 要素の src（どの画像ファイルを出すか）を書き換える
  JS.global[:document].getElementById(id)[:src] = src
end

# ---------------------------------------------------------------
# 選ぶ欄とキー
# ---------------------------------------------------------------

# id の選択欄（<select>）に、選択肢を一つ足す。value は選ばれたときの値、text は画面に出る見出し
def add_option(id, value, text)
  # option 要素を一つ作って、選ぶ欄（select）の最後に入れる。
  # value は、選ばれたときに selected で受け取る値。シンボルを渡しても、文字列にしてしまう
  option = JS.global[:document].createElement("option")
  option[:value] = value.to_s
  option[:textContent] = text.to_s
  JS.global[:document].getElementById(id).appendChild(option)
end

# id の選択欄で、いま選ばれている値を、文字列で返す
def selected(id)
  # 画面から来る値は文字列。図鑑のキー（シンボル）と比べるときは、to_sym で変えてから使う
  JS.global[:document].getElementById(id)[:value].to_s
end

# id の選択欄で、選ぶものが変わったら、do から end までを実行する
def on_change(id, &action)
  JS.global[:document].getElementById(id).addEventListener("change") do
    action.call
  end
end

# キーが押されたら、do から end までを実行する。押されたキーの名前を受け取る
# 矢印キーの名前は "ArrowUp"・"ArrowDown"・"ArrowLeft"・"ArrowRight"
def on_key(&action)
  JS.global[:document].addEventListener("keydown") do |event|
    key = event[:key].to_s
    # 矢印キーで、ページが上下に動かない（スクロールしない）ようにする
    event.preventDefault if key.start_with?("Arrow")
    action.call(key)
  end
end

# すばやく二回触っても、画面を大きくしない。二本の指で広げる拡大は、そのままできる
# iPhone の Safari は、CSS の touch-action だけでは、地図や文の上の二回目で拡大してしまう。
# そこで、前に指を離してから 0.35 秒たたないうちに、また指を離したら、ブラウザの決まった動き（拡大）を止める。
# 止めると、ボタンの「押された」も起きなくなるので、押せるボタンの上なら、代わりに押す（click）。
# event[:timeStamp] は、ページを開いてからの時間（ミリ秒）。closest("button") は、触った場所を囲むボタン（なければ JS::Null）
def stop_double_tap_zoom
  last = -1000
  JS.global[:document].addEventListener("touchend") do |event|
    now = event[:timeStamp].to_f
    if now - last <= 350
      event.preventDefault
      button = event[:target].closest("button")
      button.click if button != JS::Null && button[:disabled] == JS::False
    end
    last = now
  end
end

# id の場所を、見せる（true）か、隠す（false）
# HTML の hidden を付けたり外したりする。地図・村・戦いの画面の切り替えは、全部これで行う
def visible(id, on)
  JS.global[:document].getElementById(id)[:hidden] = !on
end

# ---------------------------------------------------------------
# キャンバスに四角を塗る
# ---------------------------------------------------------------

# id のキャンバスに、左上が (x, y)、幅 width・高さ height の四角を、color で塗る
# キャンバスの (0, 0) は左上の角。右へ行くほど x が、下へ行くほど y が増える。
# getContext("2d") は、キャンバスに描くための道具（筆と絵の具のようなもの）を取り出す
def paint(id, x, y, width, height, color)
  context = JS.global[:document].getElementById(id).getContext("2d")
  context[:fillStyle] = color
  context.fillRect(x, y, width, height)
end

# ---------------------------------------------------------------
# 文字列を、ブラウザにしまう・取り出す（冒険の書）
# ---------------------------------------------------------------
# ブラウザのローカルストレージ（local storage）に、文字列をしまう・取り出す。
# しまったものは、ページを閉じても、パソコンを切っても残る。
# ページの住所（https://… や http://localhost:8000 のような、ポートの番号まで）ごとに、別々にしまわれる。
# 中身は、ブラウザの開発者ツールで見られる（Firefox なら「ストレージ」タブ →「ローカルストレージ」）。

# key の名前で、text をブラウザにしまう。同じ名前でしまうと、前のものは上書きされる
def save_text(key, text)
  JS.global[:localStorage].setItem(key, text)
end

# key の名前でしまった文字列を返す。まだしまっていなければ nil
# （ブラウザの世界の「何もない」は JS::Null。Ruby の nil に置き換えて返す）
def load_text(key)
  text = JS.global[:localStorage].getItem(key)
  return nil if text == JS::Null

  text.to_s
end

# ---------------------------------------------------------------
# サーバーのファイルを読む
# ---------------------------------------------------------------

# path のファイルを読んで、中身の文字列を返す（ページと同じサーバーから。monsters.yml・items.yml を読むのに使う）
# ブラウザの中の Ruby は、パソコンのファイルを直接は開けないので、サーバーに「このファイルをください」と頼む。
#   XMLHttpRequest  … ブラウザの、サーバーに頼みごとをする道具
#   open の false   … 返事が来るまで待ってから、次の行へ進む（読み終わる前に MONSTERS を使わないように）
#   call(:send)     … 頼みを送る。send は Ruby にも同じ名前のメソッドがあるので、call で JavaScript のほうを呼ぶ
# ダブルクリック（file://）で開いたページでは読めない。手元で遊ぶときは、サーバーを起動して開く（README.md）。
# ターミナルで動かす check.rb では、同じ名前の read_text を terminal.rb が用意する（File.read で読む）
def read_text(path)
  request = JS.global[:XMLHttpRequest].new
  request.open("GET", path, false)
  request.call(:send)
  request[:responseText].to_s
end

# ---------------------------------------------------------------
# キャンバスに絵を描いて、動かす
# ---------------------------------------------------------------

# 読み込んだ絵を、ファイルの名前ごとにしまっておく（キーはファイルの名前、値はブラウザの Image）
IMAGES = {}

# paths の絵を、すべて読み込む。読み込み終わったら、do から end までを実行する
# 絵のファイルは、読み込むのに少し時間がかかる。読み込みが終わった合図（load）が来るたびに残りを一つ減らし、
# 0 になったら（全部そろったら）do 〜 end を呼ぶ。
# 読み込みを待たずに描くと、絵が描けなかったり、あとから読み込めた背景が、勇者や魔物の上に塗られたりする。
# 読み込めなかった絵からは、load の代わりに error の合図が来る。
#   error のときも残りを一つ減らすので、絵が一枚見つからなくても、冒険は始められる。
#   コンソールに絵の名前を出し、IMAGES には、読み込めた絵だけをしまう。
#   公開先のサーバーの多くは、ファイルの名前の大文字と小文字を区別する（Orc.png と orc.png は別のファイル）。
#   Mac のディスクは、ふつう区別しないので、手元では見つかっても、公開すると見つからないことがある
def load_images(paths, &done)
  rest = paths.length
  paths.each do |src|
    image = JS.global[:Image].new
    image.addEventListener("load") do
      IMAGES[src] = image
      rest -= 1
      done.call if rest == 0
    end
    image.addEventListener("error") do
      JS.global[:console].error("絵が 読み込めなかった: #{src}")
      rest -= 1
      done.call if rest == 0
    end
    image[:src] = src
  end
end

# id のキャンバスに、src の絵を、左上が (x, y)、幅 width・高さ height で描く。
# 描いた絵は、キャンバスに塗られた色として残る（絵として覚えているわけではない）。
# 動かすときは、背景から全部描き直して、前のコマの絵を上から塗りつぶす。
# 読み込めなかった絵（IMAGES にない絵）は、何も描かずに戻る
def draw_image(id, src, x, y, width, height)
  return unless IMAGES.key?(src)

  context = JS.global[:document].getElementById(id).getContext("2d")
  context.drawImage(IMAGES[src], x, y, width, height)
end

# 画面が描き変わるたびに（1 秒に 60 回ほど）、do から end までを実行する。true を返すあいだ続く
# ブラウザは、画面を一秒に六十回ほど描き直している。その一回一回が一コマ（パラパラ漫画の一枚）。
# requestAnimationFrame は、「次のコマを描く前に、これを呼んで」とブラウザに頼む JavaScript の機能。
# do 〜 end の最後の値が true なら、次のコマの分も頼む。false なら頼まないので、そこで止まる。
# while で回すと、Ruby が終わるまでブラウザは画面を描き直せない。だから、一コマずつ呼んでもらう
def every_frame(&action)
  JS.global.requestAnimationFrame do
    every_frame(&action) if action.call
  end
end

# ---------------------------------------------------------------
# 音（ブラウザの Web Audio につなぐ）
# ---------------------------------------------------------------
# Web Audio の仕組み:
#   AudioContext（音の世界）の中で、発振器（OscillatorNode）が決まった高さの波を作る。
#   波は、音量のつまみ（GainNode）を通って、スピーカー（destination）へ行く。
#   発振器 → 一音ごとのつまみ（fade）→ 通り道のつまみ（se・bgm）→ 全体の音量のつまみ（volume）→ スピーカー
#   se は効果音（sound effect）、bgm は曲（background music）の通り道。分けておくと、曲だけを止められる。
# ブラウザの自動再生の決まり:
#   人がまだ何も操作していないうちに作った AudioContext は、止まったまま（suspended）になる。
#   だから start_sound は、ボタンを人が押したときに呼ぶ（game.rb の音のボタン）。

# 音を鳴らす道具を、しまっておく
SOUND = {}

# 音を鳴らす準備をする。ブラウザは、ボタンを押すなど、人が操作したあとでないと音を出さない
def start_sound
  return if sound_ready?

  context = JS.global[:AudioContext].new
  SOUND[:context] = context
  SOUND[:volume] = context.createGain
  SOUND[:volume].connect(context[:destination])
end

# 音を鳴らす準備ができているか
def sound_ready?
  SOUND.key?(:context)
end

# 音の時計。準備をしてから、何秒たったか。
# 音は「この時刻から鳴らす」と予約して鳴らすので、曲の音符は、この時計を基準に並べる
def sound_time
  SOUND[:context][:currentTime].to_f
end

# 音の大きさを、0（消す）から 1（いちばん大きい）で決める
def set_volume(volume)
  SOUND[:volume][:gain][:value] = volume
end

# channel の音の通り道。"se" と "bgm" のように、名前ごとに分けておく。
# 初めて使う名前なら、つまみを一つ作って、全体の音量のつまみにつなぐ
def sound_channel(channel)
  if !SOUND.key?(channel)
    SOUND[channel] = SOUND[:context].createGain
    SOUND[channel].connect(SOUND[:volume])
  end
  SOUND[channel]
end

# channel に、frequency Hz の音を、音の時計の at 秒から length 秒だけ鳴らす
# wave は波の形。"sine"（正弦波）・"square"（矩形波）・"triangle"（三角波）
# Hz（ヘルツ）は、空気が一秒に何回ふるえるか。数が大きいほど高い音になる（ラの音は 440 Hz）
def play_tone(channel, frequency, at, length, wave)
  return unless sound_ready?

  context = SOUND[:context]
  tone = context.createOscillator
  tone[:type] = wave
  tone[:frequency][:value] = frequency
  fade = context.createGain # 鳴り始めと鳴り終わりに、ぷつっと音がしないように
  # 0.01 秒で 0 から 0.3 まで上げ、終わりの 0.03 秒で 0 まで下げる
  fade[:gain].setValueAtTime(0, at)
  fade[:gain].linearRampToValueAtTime(0.3, at + 0.01)
  fade[:gain].setValueAtTime(0.3, at + length - 0.03)
  fade[:gain].linearRampToValueAtTime(0, at + length)
  tone.connect(fade)
  fade.connect(sound_channel(channel))
  tone.start(at)
  tone.stop(at + length)
end

# channel の音を、予約したものもまとめて止める
# 通り道のつまみをスピーカーから外して、捨てる。次に鳴らすときは、sound_channel が新しいつまみを作る
def stop_sound(channel)
  return unless sound_ready? && SOUND.key?(channel)

  SOUND[channel].disconnect
  SOUND.delete(channel)
end
