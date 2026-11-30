# sound.rb ― 効果音と曲
#
# 未來が作った音のファイル。音の名前と長さを並べたデータ（MUSIC）と、それを鳴らすメソッドがある。
# 一つ一つの音を鳴らすのは、haruka.rb の play_tone（ブラウザの Web Audio につなぐ部品）。
#
# ■ 音の高さ
#   ラを 440 Hz とする。一オクターブ上は 2 倍（880 Hz）、一オクターブ下は半分（220 Hz）。
#   一オクターブを十二の半音に等しく分ける（十二平均律）。半音一つで 2 ** (1 / 12.0) 倍（およそ 1.0595 倍）。
#   十二回掛けると、ちょうど 2 倍になる。
#   ラから半音 n 個ぶん上は、440 * 2 ** (n / 12.0)。下なら n をマイナスにする。
#   1 / 12 は整数どうしの割り算で 0 になるので、12.0 で割る。
#   ピタゴラスの五度（振動数の比が 3:2）は 1.5 倍。平均律の五度（ドとソ）は 1.498 倍で、ほんの少し狭い。
#
# ■ 曲のデータ
#   notes は [音の名前, 何拍] の並び。"休" は休み。beat は一拍の秒数。wave は波の形:
#     sine（正弦波）… やわらかい音       square（矩形波）… ピコピコした、昔のゲーム機の音
#     triangle（三角波）… その中間の、少し丸い音
#
# ■ 効果音と BGM
#   効果音（play_se）は、"se" の通り道で一回だけ鳴らす。
#   BGM（play_bgm）は、"bgm" の通り道で、くり返し流す。曲が終わる 1 秒前に、次の一回を予約する。
#   @bgm_count は、曲を始めたり止めたりした回数。古いくり返しは、自分の count と違うと気づいて止まる。
#   （止めないと、戦いから戻るたびに、古い曲のくり返しが残って、曲が重なっていく）
#
# ■ 音を消しているとき
#   音のボタンを押すまでは、音の準備（start_sound）ができていない。
#   そのあいだ play_se と play_bgm は、何も鳴らさずに戻る。だから、音がなくても、同じように遊べる。

A4 = 440           # ラの音の高さ（Hz）。ピアノのまん中あたりのラ
SOUND_VOLUME = 0.6 # 音のボタンで鳴らすときの大きさ（0 から 1）

# 音の名前と、ラから数えた半音の数。高い音には「高」、低い音には「低」を付けた
# たとえば、ドはラの 9 半音下なので -9、高いドはラの 3 半音上なので 3
NOTES = {
  "低ミ" => -17, "低ファ" => -16, "低ソ" => -14, "低ラ" => -12, "低シ" => -10,
  "ド" => -9, "レ" => -7, "ミ" => -5, "ファ" => -4, "ソ" => -2, "ラ" => 0, "シ" => 2,
  "高ド" => 3, "高レ" => 5, "高ミ" => 7, "高ファ" => 8, "高ソ" => 10, "高ラ" => 12
}

# note の音の高さ（Hz）。半音一つで 2 の 12 分の 1 乗倍になる
# frequency("高ラ") は 440 * 2 ** (12 / 12.0) で 880.0
def frequency(note)
  A4 * 2 ** (NOTES[note] / 12.0)
end

# 効果音と曲。notes は [音の名前, 何拍] の並び。"休" は休み。beat は一拍の秒数
#   attack・magic・damage・heal・buy・treasure・escape … 効果音（短い）
#   victory … 勝利の旋律         lose … 負けたとき
#   ending … エンディングの曲     field … 地図の曲
#   battle … 戦いの曲             boss … 大魔王との戦いの曲
MUSIC = {
  attack: { wave: "square", beat: 0.05, notes: [["高ミ", 1], ["ミ", 2]] },
  magic: { wave: "triangle", beat: 0.05, notes: [["ソ", 1], ["高ド", 1], ["高ミ", 1], ["高ソ", 3]] },
  damage: { wave: "square", beat: 0.05, notes: [["低ソ", 1], ["低ミ", 2]] },
  heal: { wave: "sine", beat: 0.08, notes: [["ド", 1], ["ミ", 1], ["ソ", 1], ["高ド", 3]] },
  buy: { wave: "sine", beat: 0.06, notes: [["高ミ", 1], ["高ソ", 2]] },
  treasure: { wave: "triangle", beat: 0.1, notes: [["ソ", 1], ["高ド", 1], ["高ミ", 1], ["高ソ", 4]] },
  escape: { wave: "square", beat: 0.05, notes: [["高ソ", 1], ["高ミ", 1], ["高ド", 1], ["ソ", 2]] },
  victory: {
    wave: "square", beat: 0.15,
    notes: [["ド", 1], ["ミ", 1], ["ソ", 1], ["高ド", 3], ["休", 1], ["ソ", 1], ["高ド", 1], ["高ミ", 5]]
  },
  # エンディングの曲。勝利の旋律と同じ音を、やわらかい正弦波で、ゆっくり（一拍 0.4 秒）
  ending: {
    wave: "sine", beat: 0.4,
    notes: [["ド", 1], ["ミ", 1], ["ソ", 1], ["高ド", 3], ["休", 1], ["ソ", 1], ["高ド", 1], ["高ミ", 5], ["休", 2]]
  },
  lose: {
    wave: "triangle", beat: 0.3,
    notes: [["ソ", 1], ["ファ", 1], ["ミ", 1], ["レ", 1], ["ド", 4]]
  },
  field: {
    wave: "triangle", beat: 0.3,
    notes: [
      ["ド", 1], ["ミ", 1], ["ソ", 2], ["ミ", 1], ["ソ", 1], ["高ド", 2],
      ["ラ", 1], ["ソ", 1], ["ファ", 1], ["ミ", 1], ["レ", 4],
      ["レ", 1], ["ファ", 1], ["ラ", 2], ["ソ", 1], ["ファ", 1], ["ミ", 2],
      ["レ", 1], ["ミ", 1], ["レ", 1], ["シ", 1], ["ド", 4]
    ]
  },
  battle: {
    wave: "square", beat: 0.15,
    notes: [
      ["ラ", 1], ["ラ", 1], ["高ド", 1], ["ラ", 1], ["高レ", 1], ["高ド", 1], ["シ", 1], ["ソ", 1],
      ["ラ", 1], ["ラ", 1], ["高ド", 1], ["ラ", 1], ["高ミ", 2], ["高レ", 2],
      ["ファ", 1], ["ファ", 1], ["ラ", 1], ["ファ", 1], ["高ド", 1], ["シ", 1], ["ラ", 1], ["ソ", 1],
      ["ミ", 1], ["ソ", 1], ["シ", 1], ["高レ", 1], ["高ミ", 4]
    ]
  },
  boss: {
    wave: "square", beat: 0.2,
    notes: [
      ["低ラ", 1], ["ド", 1], ["低ラ", 1], ["ミ", 1], ["低ラ", 1], ["ファ", 1], ["ミ", 1], ["ド", 1],
      ["低ソ", 1], ["低シ", 1], ["低ソ", 1], ["レ", 1], ["低ソ", 1], ["ミ", 1], ["レ", 2],
      ["低ファ", 1], ["低ラ", 1], ["ド", 1], ["ファ", 1], ["ミ", 2], ["レ", 2],
      ["低ミ", 1], ["低ソ", 1], ["低シ", 1], ["レ", 1], ["ミ", 4]
    ]
  }
}

# オープニングの曲。地図の曲と同じ音を、やわらかい正弦波で、ゆっくり（一拍 0.45 秒。地図の曲は 0.3 秒）
# 音符の配列は、地図の曲のものをそのまま使う。MUSIC の { } の中では、まだ MUSIC ができていないので、あとから足す
MUSIC[:opening] = { wave: "sine", beat: 0.45, notes: MUSIC[:field][:notes] }

# music の音を、音の時計の start 秒から、channel に順に予約する。鳴り終わる時刻を返す
# 一つの音を予約するたびに、time をその音の長さだけ進める。休みは、鳴らさずに time だけ進める
def play_notes(channel, music, start)
  time = start
  music[:notes].each do |note, beats|
    length = beats * music[:beat]
    play_tone(channel, frequency(note), time, length, music[:wave]) if note != "休"
    time += length
  end
  time
end

# id の効果音を、今すぐ鳴らす
def play_se(id)
  return unless sound_ready?

  play_notes("se", MUSIC[id], sound_time)
end

@bgm_count = 0  # BGM を始めたり止めたりした回数。古いくり返しを見分ける

# いま流している BGM を止める
def stop_bgm
  @bgm_count += 1
  @song = nil
  stop_sound("bgm")
end

# song の曲を、くり返し流す。終わる 1 秒前に、次の一回を予約する
# 音を消しているあいだも、@song には流すはずの曲を覚えておく（音のボタンを押したら、その曲から流す）。
# count は、この曲を始めたときの @bgm_count。ほかの曲が始まると @bgm_count が変わるので、
# playing が false になり、every_frame のくり返しが止まる
def play_bgm(song)
  stop_bgm
  @song = song
  return unless sound_ready?

  count = @bgm_count
  music = MUSIC[song]
  next_start = play_notes("bgm", music, sound_time + 0.1)
  every_frame do
    playing = count == @bgm_count
    if playing && sound_time > next_start - 1
      next_start = play_notes("bgm", music, next_start)
    end
    playing
  end
end

# 音の大きさを変える（game.rb の音のボタンが呼ぶ）。
# はじめて音を出すときは、準備をしてから、流すはずの BGM を始める
def turn_on_sound(volume)
  first = !sound_ready?
  start_sound
  set_volume(volume)
  play_bgm(@song) if first && @song
end
