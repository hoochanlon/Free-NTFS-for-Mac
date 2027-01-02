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

### アップデートを手動でインストールする

Nigate メニューまたは「Nigateについて」で「アップデートを確認」を選びます。新しいバージョンがある場合は、リリースノートを確認し、お使いのエディション（Full または Lite）に対応するディスクイメージをダウンロードできます。パネルを折りたたんでもダウンロードは続きます。タイトルバーの進捗表示をクリックするとパネルに戻れます。検証済みの DMG は既存のファイルを上書きせずに「ダウンロード」フォルダに保存されます。検証可能なパッケージがない場合は[リリースページ](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases)をご覧ください。

「DMG を開く」をクリックしても、ディスクイメージが開くだけです。ディスク操作が完了するまで待ち、旧版を終了してバックアップを残してから、新版を「アプリケーション」にドラッグしてください。パッケージの検証は Apple の公証とは異なります。アプリが破損している、または有害だという警告が表示された場合は、インストールを中止して入手元を確認してください。[アプリを安全に開く方法についての Apple の説明](https://support.apple.com/ja-jp/102445)もご覧ください。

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

### アプリ内アップデートの公開

`macos/BuildConfig.plist` の `UpdateMode` は既定で `download` です。`browser` に設定すると、従来どおりリリースページが開きます。正式版の公開には `CFBundleShortVersionString` と一致する数字のバージョン番号（例：タグ `v6.2.4`）を使い、`Nigate-6.2.4.dmg` と `Nigate-Lite-6.2.4.dmg` をファイル名を変えずにアップロードしてください。`UpdatePublicKey` が空の場合、Nigate は GitHub が提供する SHA-256 とファイルサイズのみを照合し、配布元の身元は確認しません。ダイジェストがない場合はアプリ内でダウンロードできません。

配布元を独立に検証するには、**アップデート機能に対応した最初のバージョンを配布する前に**、信頼できるリリース用 Mac で `swift macos/Scripts/sign-update.swift init` を実行し、出力された Base64 形式の**公開鍵**を `UpdatePublicKey` に設定してください。秘密鍵はその Mac のログインキーチェーンに保存され、再実行時には同じ鍵が使われます。秘密鍵は安全に保管し、リポジトリにはコミットしないでください。`macos/Scripts/package-dmg.sh all` を実行したら、両方の DMG とそれぞれの `.dmg.sig` を元のファイル名のままアップロードします。公開鍵を組み込んだアプリは、署名がない更新や署名が無効な更新を拒否します。秘密鍵を紛失した場合や公開鍵を変更した場合、ユーザーは新しい公開鍵を含むバージョンを手動でインストールする必要があります。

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

## 追加コンテンツ（DLC）｜サイバーパンク 2027

『サイバーパンク 2027』は、Nigate のユーザーガイドに追加できるダウンロードコンテンツ（DLC）です。Full 版ではガイドの末尾から必要に応じてダウンロードでき、インストール後はオフラインで読めます。特別編だけを更新・削除することもできます。Lite 版では利用できません。

### 制作のきっかけ

「サイバーパンク」から「デリバリーパンク」へ。ナイトシティの伝説から、街を駆ける「伝説の配達王」へ。

『サイバーパンク2077』と『サイバーパンク エッジランナーズ』を糸口に、ナイトシティの物語を私たちの日常へとつなげました。描きたかったのは、アルゴリズムに急かされ、効率を求められながら、生活のために走り続けるごく普通の人々——現実の「エッジランナー」たちです。

### 謝辞と著作権について

CD PROJEKT RED、TRIGGER、制作に携わった音楽家やスタッフの皆さま、そして『モダン・タイムス』『ブレードランナー』『ブレードランナー 2049』の制作陣に感謝します。詩人の許立志に敬意を表します。日々の暮らしを映像や文章で記録する皆さまにも感謝します。

『サイバーパンク 2027』は非公式の二次創作であり、CD PROJEKT RED の承認や推薦を受けたものではありません。ここで述べる見解は作者個人のものです。

Nigate のソースコードは [MIT ライセンス](./LICENSE) で公開しています。特別編で引用したゲーム、アニメ、映画、音楽、歌詞、詩、写真など、第三者の作品の著作権および関連する権利は、それぞれの権利者に帰属します。これらの作品は本プロジェクトの MIT ライセンスの対象外です。

一部の素材は転載が繰り返されており、原作者や最初の出典をまだ確認できていません。クレジットの追記、出典の訂正、該当箇所の削除については、[メール](mailto:hoochanlon@outlook.com)でご連絡ください。

関連情報：[CDPR ファンコンテンツガイドライン](https://www.cdprojektred.com/en/fan-content) · [ユーザー契約](https://www.cyberpunk.net/user-agreement/) · [特別編の謝辞](./macos/Sources/Nigate/Resources/Help/cyberpunk2027/special.ja.md#謝辞)

<details markdown="1">
<summary><strong>DLC のビルドと公開</strong></summary>

特別編の本文と専用素材は `macos/Sources/Nigate/Resources/Help/cyberpunk2027/` にあります。

[`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L11) で次の項目を設定します。

| 設定項目 | 説明 |
| --- | --- |
| `Cyberpunk2027Mode` | `download`（既定、必要に応じてダウンロード）、`bundled`（アプリに同梱）、`disabled`（無効） |
| `Cyberpunk2027Version` | アプリとは独立したバージョン番号（`X.Y.Z` 形式） |

Lite 版では常に無効です。パッケージ作成時に `CYBERPUNK_2027_MODE` と `CYBERPUNK_2027_VERSION` でその回だけ設定を上書きできます。

- **ビルド**：既定では、Full 版のパッケージ作成時に `dist/Nigate-Cyberpunk2027-<バージョン>.zip` も生成されます。
- **削除**：ソースツリーから `cyberpunk2027/` フォルダを削除しても、ビルドスクリプトが自動的に特別編をスキップするため、Nigate 本体のコンパイルやパッケージ作成には影響しません。
- **公開**：配布許諾を得た素材のみを公開してください。ZIP と対応する `.zip.sig`（`UpdatePublicKey` 設定時は必須）を `cyberpunk2027` タグの下書きではない GitHub Release にアップロードし、アプリの最新版には指定しないでください。
- **検証**：Nigate はバージョン番号が最も大きい ZIP を選び、GitHub が提供する SHA-256 と照合します。公開鍵が設定されている場合は署名も検証します。
- **インストール**：コンテンツパックを `~/Library/Application Support/Nigate/ContentPacks/cyberpunk2027/` に保存します。アプリ本体は変更しません。

</details>

## お問い合わせと支援

<div align="center" markdown="1">

| Telegram で作者に連絡 | Nigate への寄付 |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="作者の Telegram 連絡用 QR コード" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="Nigate への寄付用 QR コード" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center"><a href="ACKNOWLEDGMENTS.md">ご協力いただいた皆さま</a>に感謝します。</p>
