<p align="center">
  <img src="./web/assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">macOS 14 以降で NTFS ドライブを読み書きできる、無料のオープンソースアプリです。</p>

<div class="language-switcher" align="center" markdown="1">

**国／言語：** [<img src="./web/assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=ja"><img src="./web/assets/images/downloads/download-macos.svg" alt="Nigate Full 通常版をダウンロード（macOS 用 DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=ja&amp;edition=lite"><img src="./web/assets/images/downloads/download-macos-lite.svg" alt="Nigate Lite 軽量版をダウンロード（macOS 用 DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">通常版（Full）と軽量版（Lite）はどちらも NTFS の読み書きとスキン変更に対応しています。内蔵ガイドは通常版のみです。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">リリースノート</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">過去のバージョン</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./web/assets/images/license/mit-license.svg" alt="MIT ライセンス" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./web/assets/images/badges/hwuchenglung.svg" alt="作者・胡成龍の署名（クリックして作者にメールを送る）" width="88" align="middle" /></a>
  &emsp;
  <img src="./web/assets/images/badges/madewithlove-2.svg" alt="愛を込めて制作" width="100" align="middle" />
</p>

## クイックスタート

1. **Full** または **Lite** の DMG を開き、アプリを「アプリケーション」にドラッグします。
2. Nigate の「システムの依存関係」で「依存関係を一括インストール」をクリックします。
3. NTFS ドライブを接続し、「NTFS デバイス」で「読み書き」をクリックして認証します。

<p align="center">
  <img width="720" height="487" alt="demo" src="./web/assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>デモは旧バージョンの画面です。現在のボタン名や配置とは異なる場合があります。</em>
</p>

## 主な機能

- **Finder での読み書き**：NTFS ドライブを再フォーマットせずに、ファイルを作成・編集・削除できます。
- **自動マウントと一括操作**：接続時にドライブを自動でマウントできます。複数のボリュームをまとめて読み取り専用や読み書き可能な状態に切り替えられます。
- **メニューバーからの操作**：メインウインドウを開かずに、ディスクの読み書き状況を確認したり、ドライブを取り出したりできます。
- **スリープ防止**：ファイル転送中は Mac のスリープを防ぎ、転送が終わると通常のスリープ動作に戻ります。
- **パスワード管理**：今回だけ使用するほか、Nigate の終了までメモリ内で暗号化して保持するか、macOS のキーチェーンに保存できます。
- **カスタマイズ**：表示言語は 11 言語から選べます。背景にはお好みの画像や動画を使えます。

<details>
<summary><strong>Lite の隠しスキンコマンド：最終決戦奥義・無式</strong></summary>

<p>Lite では初期状態でスキン変更アイコンが隠れています。メインウインドウの「NTFS デバイス」に「NTFS デバイスが検出されませんでした」と表示されたら、次のどちらかのキーで<strong>下・前・下・前・パンチ</strong>を素早く入力してください。</p>

<p><kbd>↓</kbd> <kbd>→</kbd> <kbd>↓</kbd> <kbd>→</kbd> <kbd>A</kbd> または <kbd>S</kbd> <kbd>D</kbd> <kbd>S</kbd> <kbd>D</kbd> <kbd>J</kbd>&emsp;参考：<a href="https://occhi-games.com/2020/01/03/1290/#%E8%8D%89%E8%96%99%E4%BA%AC">草薙京のコマンド表</a></p>

<p>次のキーは 0.2 秒以内に押してください。間が空いたら最初からやり直しましょう。技が決まると、タイトルバーとメニューバーのポップオーバーに T シャツのアイコンが現れます。一度解放すれば、再起動後も表示されます。</p>


</details>

## NTFS のマウントと読み書き時の認証

Nigate は既定で `ntfs-3g` と macFUSE を使って NTFS を読み書きします。管理者パスワードは macOS が検証します。

- **今回のみ使用**：パスワード入力画面で「パスワードを記憶」のチェックを外します。
- **Nigate の終了までパスワードを記憶**（既定）：暗号化してメモリ内にのみ保持し、Nigate の終了時（⌘Q）に消去します。
- **パスワードを永続的に記憶**：macOS のキーチェーンに保存します（`--fresh` では使用不可）。

画面をロックしてもパスワードは消えません。「設定」→「操作と安全性」で保存方法を変更したり、「記憶したパスワードを消去」を選んだりできます。

**FSKit と「システム認証」がどちらも使えないのはなぜですか？**

この 2 つの試験的機能を配布版で提供するには、開発者が有料の Apple Developer Program に加入する必要があります。現在のプロジェクト予算では年会費をまかなえないため、どちらの機能も利用できません。

- **FSKit**：このプロジェクトはまだ FSKit モジュールに必要な権限を取得していません。[xntfs Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8) をご覧ください。
- **システム認証**：開発者が Developer ID 証明書でアプリと認証ヘルパーに署名する必要があります。この方式では macOS が直接本人確認を行い、Nigate はパスワードを受け取りません。

## ソースからの実行とビルド

Swift 6 ツールチェーンを使い、リポジトリのルートで実行します。パッケージの作成には Xcode が必要です。FSKit 機能拡張のビルドには、`/opt/homebrew` 配下の `libntfs-3g.a` と `libintl.a`（gettext）を使用します。

```sh
swift run nigate                 # 通常版アプリを実行
swift run nigate --lite          # ガイドを含まない軽量版を実行
swift run nigate --fresh         # 初期設定で通常版を実行
swift run nigate --lite --fresh  # 初期設定で軽量版を実行
swift run nigate --preview-alerts  # アラートのプレビューを開く
swift test                       # テストを実行
./macos/Scripts/build.sh         # dist/Nigate.app を作成
./macos/Scripts/package-dmg.sh   # アプリをビルドして dist/Nigate-<バージョン>.dmg を作成
./macos/Scripts/package-dmg.sh lite   # 軽量版のみ
./macos/Scripts/package-dmg.sh all    # 通常版と軽量版を同時に作成
```

- **`--fresh`**：先に Nigate を終了してください（⌘Q）。一時設定で起動し、NTFS ボリュームを自動で読み書き可能にしません。手動操作は実際のディスクに反映されます。
- **`--preview-alerts`**：サンプルデータでメインウインドウとメニューバーのアラートを確認したり、Dynamic Island の通知アニメーションを再生したりできます。言語、外観、背景を切り替えても、実際のディスクを操作したり設定を保存したりすることはありません。SwiftPM のデバッグビルド専用で、`--lite` や `--fresh` とは併用できません。
- **ビルドとパッケージ作成**：両スクリプトとも既定では通常版をビルドし、`lite` または `all` も指定できます。出力先は `dist/` です。パッケージ作成時は既定でアドホック署名を使用し、公証には提出しません。

## `nigate` コマンドラインツール

ターミナルで `nigate` が見つからない場合は、Nigate の「設定」→「操作と安全性」→「コマンドラインツール」で「インストール」をクリックしてください。

| コマンド | 機能 |
| --- | --- |
| `nigate` | メインウインドウを開きます。 |
| `nigate -d` または `nigate --devices` | 「NTFS デバイス」を開きます。 |
| `nigate -s` または `nigate --settings` | 「設定」を開きます。 |
| `nigate -i` または `nigate --install-deps` | 現在のターミナルで NTFS の読み書きに必要な依存ソフトウェアをインストールします。 |
| `nigate -u` または `nigate --uninstall-deps` | `ntfs-3g`、macFUSE、`fswatch` を削除します。既定では Homebrew と Xcode Command Line Tools は残ります。 |
| `nigate -h` または `nigate --help` | 使い方を表示します。 |
| `nigate -v` または `nigate --version` | バージョン番号を表示します。 |
| `nigate --uninstall-cli` | 現在のエディションへのシンボリックリンクだけを削除します。アプリ、設定、依存ソフトウェアは残ります。 |
| `nigate --uninstall` | Nigate を完全に終了してから実行してください。確認後、リンク先のアプリをゴミ箱に移し、シンボリックリンクを削除します。 |

- `-i` と `-u` には **`sudo` を付けないでください**。`-u` の実行前にすべての FUSE ボリュームを取り出してください。
- `--uninstall` で最後の Nigate を削除すると、設定、カスタム背景、キャッシュ、ログイン項目も削除されます。依存ソフトウェアを残すには、確認時に Return キーを押してください。

## 特別編の謝辞と著作権について

CD PROJEKT RED（CDPR）、TRIGGER、『サイバーパンク2077』と『サイバーパンク エッジランナーズ』の制作に携わった音楽家やスタッフの皆さま、そして日々の暮らしを映像や文章で記録し、ネットで発信している皆さまに感謝します。

ユーザーガイドの特別編『サイバーパンク 2027』は、両作品の映像や音楽の一部と世界観を借りた非公式の二次創作です。ナイトシティの物語を、私たちの日常へとつなげました。「サイバーパンク」から「デリバリーパンク」へ。ナイトシティの伝説から、街を駆ける「伝説の配達王」へ。描きたかったのは、アルゴリズムに急かされ、効率を求められながら、生活のために走り続けるごく普通の人々——現実の「エッジランナー」たちです。

特別編では、以下の映画3作品から場面写真や映像の一部を引用しています。各作品の制作に携わった皆さまに感謝します。

- 『モダン・タイムス』（1936年、チャーリー・チャップリン監督）：放浪者が機械の歯車に巻き込まれる場面の写真。
- 『ブレードランナー』（1982年、リドリー・スコット監督）：ロイ・バッティが最期に語る「雨の中の涙」の独白を収めた映像。
- 『ブレードランナー 2049』（2017年、ドゥニ・ヴィルヌーヴ監督）：Kがホログラム広告の中にジョイの顔を見つける場面と、雨の場面の静止画。

また、詩人の許立志に敬意を表します。特別編では、彼の詩「僕は鉄でできた月をひとつ呑み込んだ」を引用しています。

ここで述べる見解は作者個人のものであり、原作の制作陣や権利者の立場を代弁するものではありません。

ネット上の画像やアニメーション GIF には可能な限り出典を明記していますが、一部は出典を確認できていません。第三者の作品に関する著作権・商標権は各権利者に帰属し、本プロジェクトの [MIT ライセンス](./LICENSE) の対象外です。原作者や権利者の方、出典をご存じの方は、[メール](mailto:hoochanlon@outlook.com)でご連絡ください。速やかに確認し、クレジットの追記、出典の訂正、該当箇所の削除などに対応します。

『サイバーパンク 2027』の各言語版の本文と、特別編専用の画像・動画・音楽・歌詞などは、すべて次のディレクトリにあります。

`macos/Sources/Nigate/Resources/Help/cyberpunk2027/`

**このディレクトリを削除するだけで、次に作成するアプリのパッケージから特別編を完全に取り除けます。** ほかのソースファイルやビルド設定を変更する必要はありません。アプリのビルドとパッケージ作成は従来どおり行え、ガイドの第1章から第7章まではそのまま利用できます。

ソースファイルを残したまま配布パッケージから特別編を除外するには、[`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L7) の `IncludeCyberpunk2027` を既定の `<true/>` から `<false/>` に変更し、通常版のパッケージを作り直してください。

## お問い合わせと支援

<div align="center" markdown="1">

| Telegram で作者に連絡 | Nigate への寄付 |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="作者の Telegram 連絡用 QR コード" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="Nigate への寄付用 QR コード" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center"><a href="ACKNOWLEDGMENTS.md">ご協力いただいた皆さま</a>に感謝します。</p>
