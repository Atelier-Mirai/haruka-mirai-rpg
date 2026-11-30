# terminal.rb ― ターミナルで動かすときの部品
# check.rb が、いちばん上で読み込む。
#
# characters.rb は、read_text("monsters.yml") で魔物の図鑑を読む。
#   ブラウザでは … haruka.rb の read_text（サーバーにファイルを頼む）
#   ターミナルでは … ここの read_text（Ruby が自分でファイルを読む）
# 同じ名前・同じ使い方にしておけば、characters.rb は、どちらで動いても同じ一行で済む。
# index.html は、このファイルを読み込まない（ブラウザの中の Ruby は、File.read でパソコンのファイルを開けない）。

# path のファイルを読んで、中身の文字列を返す
# ruby check.rb を、このフォルダ（monsters.yml のあるフォルダ）で動かすこと
def read_text(path)
  File.read(path)
end
