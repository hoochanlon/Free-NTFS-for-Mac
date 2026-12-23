<p align="center">
  <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">macOS 14 以降で NTFS ドライブを読み書きできる、無料のオープンソースアプリです。</p>

<div class="language-switcher" align="center" markdown="1">

**国／言語：** [<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.zh-CN.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=ja"><img src="./assets/images/downloads/download-macos.svg" alt="Nigate Full 通常版をダウンロード（macOS 用 DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=ja&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="Nigate Lite 軽量版をダウンロード（macOS 用 DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">通常版（Full）と軽量版（Lite）はどちらも NTFS の読み書きとスキン変更に対応しています。内蔵ガイドは通常版のみです。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">リリースノート</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">過去のバージョン</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./assets/images/license/mit-license.svg" alt="MIT ライセンス" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./assets/images/badges/hwuchenglung.svg" alt="作者・胡成龍の署名（クリックして作者にメールを送る）" width="88" align="middle" /></a>
  &emsp;
  <img src="./assets/images/badges/madewithlove-2.svg" alt="愛を込めて制作" width="100" align="middle" />
</p>

<p class="special-thanks" align="center">講義のページに台湾語の歌「海海人生」を載せてくださった国立台中教育大学の方に、<strong>心より感謝します。</strong></p>

## クイックスタート

1. 上の「Full」または「Lite」から最新版の DMG をダウンロードします。DMG を開き、`Nigate.app`（通常版）または `Nigate-Lite.app`（軽量版）を「アプリケーション」にドラッグします。
2. Nigate の「システムの依存関係」で「依存関係を確認」をクリックします。標準の設定では macFUSE と `ntfs-3g` が必要です。不足している場合は「依存関係を一括インストール」をクリックし、macOS の案内に従って機能拡張を許可してから、もう一度確認します。
3. NTFS ドライブを接続します。「NTFS デバイス」で対象のボリュームの「読み書き」をクリックし、求められたら管理者として認証します。マウントが完了すると、Finder からファイルを書き込めます。

自動マウントや複数のボリュームの読み取り専用・読み書きの一括切り替えに対応し、ファイル転送中は Mac のスリープを防ぐこともできます。画面と[通常版の内蔵ガイド](macos/Sources/Nigate/Resources/Help/help.ja.md)は 11 言語に対応しています。初期設定ではシステムの言語を使用します。「設定 → 言語」で変更できます。

<details>
<summary><strong>Lite の隠しスキンコマンド：最終決戦奥義・無式</strong></summary>

<p>Lite では初期状態でスキン変更アイコンが隠れています。メインウインドウの「NTFS デバイス」に「NTFS デバイスが検出されませんでした」と表示されたら、次のどちらかのキーで<strong>下・前・下・前・パンチ</strong>を素早く入力してください。</p>

<p><kbd>↓</kbd> <kbd>→</kbd> <kbd>↓</kbd> <kbd>→</kbd> <kbd>A</kbd> または <kbd>S</kbd> <kbd>D</kbd> <kbd>S</kbd> <kbd>D</kbd> <kbd>J</kbd>&emsp;参考：<a href="https://occhi-games.com/2020/01/03/1290/#%E8%8D%89%E8%96%99%E4%BA%AC">草薙京のコマンド表</a></p>

<p>次のキーは 0.2 秒以内に押してください。間が空いたら最初からやり直しましょう。技が決まると、タイトルバーとメニューバーのポップオーバーに T シャツのアイコンが現れます。一度解放すれば、再起動後も表示されます。</p>


</details>

<p align="center">
  <img width="720" height="487" alt="demo" src="./assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>デモは旧バージョンの画面です。現在のボタン名や配置とは異なる場合があります。</em>
</p>

## マウントバックエンド

NTFS ディスクの読み書きには、「設定 → マウントバックエンド」で標準の **ntfs-3g（互換）** を選び、macFUSE と組み合わせてお使いください。

**FSKit（ネイティブ）がグレー表示になるのはなぜですか？**

Nigate は個人で保守している無料のオープンソースプロジェクトです。現在のプロジェクト予算では Apple Developer Program の年会費をまかなえないため、FSKit モジュールに必要な権限を付けて署名した機能拡張を配布版に含めることができません。ご理解いただければ幸いです。

FSKit を使ったアプリをほかの Mac ユーザーに配布する場合、開発者は Developer ID 証明書でアプリに署名する必要がありますか？ この質問に対し、xntfs の作者である kkHAIKE 氏は [Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8) で「理論上はそうです。FSKit には権限が必要です」と[回答しています](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)。

これは現在の配布版の制約で、Mac の設定に問題があるわけではありません。利用者が開発者プログラムに加入したり、機能拡張のオン・オフを繰り返したりする必要はありません。`ntfs-3g` での読み書きには影響しません。

Apple Developer Program に加入し、FSKit モジュールの権限を付与されている場合は、Nigate を自分で変更してビルドした後、ご自身の開発者証明書でアプリと機能拡張に署名できます。

必要な権限を付けて署名したビルドでは、macOS 15.4 以降で Nigate のファイルシステム機能拡張を有効にし、準備が整うと FSKit を選択できます。マウントに失敗しても `ntfs-3g` には自動で切り替わりません。

## よくある質問とデータの保護

### ドライブが表示されない場合

「ディスクユーティリティ」でボリュームのフォーマットを確認してください。Nigate が表示するのは NTFS ボリュームのみです。APFS と exFAT は macOS でそのまま読み書きできます。

### Windows で使ったドライブが読み取り専用のままの場合

休止状態や高速スタートアップの影響で書き込めないことがあります。Windows を完全にシャットダウンしてから、ドライブを Mac に接続し直してください。

### macOS によって起動がブロックされた場合

入手元が信頼できることを確認し、「システム設定 → プライバシーとセキュリティ」でこのアプリだけを許可してください。Gatekeeper をシステム全体で無効にしないでください。

> [!WARNING]
> 作業前に重要なデータをバックアップし、転送が終わってからドライブを取り出してください。**フォーマットすると、ディスク上のすべてのパーティションとデータが消去され、元に戻せません。** 対象は起動ディスク以外の外付け物理ディスクに限られます。
>
> 手動修復でもデータが失われることがあります。`ntfsfix` で修復できるのは一部の問題に限られ、Windows の `chkdsk` の代わりにはなりません。修復に成功すると、ボリュームは読み取り専用で再マウントされます。書き込むには、もう一度「読み書き」をクリックしてください。

## ソースからの実行とビルド

Swift 6 ツールチェーンを使い、リポジトリのルートで実行します。パッケージの作成には Xcode が必要です。FSKit 機能拡張のビルドには、`/opt/homebrew` 配下の `libntfs-3g.a` と `libintl.a`（gettext）を使用します。

```sh
swift run nigate                 # 通常版アプリを実行
swift run nigate --lite          # ガイドを含まない軽量版を実行
swift run nigate --fresh         # 初期設定で通常版を実行
swift run nigate --lite --fresh  # 初期設定で軽量版を実行
swift test                       # テストを実行
./macos/Scripts/build.sh         # dist/Nigate.app を作成
./macos/Scripts/package-dmg.sh   # アプリをビルドして dist/Nigate-<バージョン>.dmg を作成
./macos/Scripts/package-dmg.sh lite   # 軽量版のみ
./macos/Scripts/package-dmg.sh all    # 通常版と軽量版を同時に作成
```

`--fresh` を使う前に ⌘Q で Nigate を完全に終了してください。起動ごとに一時的な設定とカスタム背景を使用し、通常終了時に削除します。普段の設定やログイン項目は変更せず、NTFS ボリュームを自動で読み書き可能にしません。手動のディスク操作は実際のデバイスに反映されます。

`build.sh` と `package-dmg.sh` は既定で通常版をビルドします。`lite` を指定すると軽量版のみ、`all` を指定すると両方をビルドします。通常版には全言語のガイドが含まれ、「サイバー義眼」でスキンを変更できます。軽量版にはガイドはありませんが、隠しコマンドで解放した T シャツのアイコンからスキンを変更できます。軽量版の出力先は `dist/Nigate-Lite.app` と `dist/Nigate-Lite-<バージョン>.dmg` です。

通常版の DMG には `Nigate.app`、軽量版の DMG には `Nigate-Lite.app` が含まれます。入れ替えても設定は引き継がれます。いずれか一方をインストールしてください。標準ではアドホック署名を使用し、公証には提出しません。

## NTFS の読み書きの認証

「設定 → 操作と安全性」で認証方法を選びます。既定の**パスワード認証**では、Nigate がパスワードを受け取り、macOS に検証を依頼します。記憶する設定を有効にした場合のみ、Nigate のプロセスメモリ内で再利用します。設定をオフにするか、パスワードを消去するか、アプリを完全に終了すると消去されます。ウインドウを閉じてもメニューバーに常駐している間は消去されません。

**システム認証（試験的）**では macOS が本人確認を行い、Nigate はパスワードを受け取りません。「設定 → 詳細設定」で認証ヘルパーをインストールし、macOS で承認してからこの方式を選んでください。対象は識別子を検証できる外付け NTFS パーティションのみで、`ntfs-3g` による読み書き用のマウント、マウント解除、読み取り専用への復元に対応します。認証は完全終了、ヘルパーとの切断、手動での取り消しまで保持できますが、再認証が必要になることもあります。失敗しても自動でパスワード認証には切り替わりません。

`swift run` と既定のアドホック署名版ではシステム認証を利用できません。実験版のビルドには `DEVELOPER_ID_APPLICATION`、`DEVELOPMENT_TEAM`、`NIGATE_SIGNED_NTFS_DRIVER`（別途用意した監査済みの独立ドライバ。同じチームが `io.hoochanlon.github.NTFSDriver` として署名）が必要です。アプリと関連コンポーネントは root 所有で一般ユーザーが書き込めない状態で `/Applications` にインストールしてください。Homebrew の実行ファイルをヘルパーのドライバとして使用しないでください。

## `nigate` コマンドラインツール

**ソースから実行する場合**：プロジェクトのルートで `swift run nigate --help` を実行すると使い方を確認できます。設定を開くには `swift run nigate -s` を実行します。グローバルコマンドのインストールは不要です。ソース版では `--uninstall-cli` と `--uninstall` は使えませんが、`-i` と `-u` はシステムで共有する読み書き用の依存ソフトウェアを変更します。

Nigate を「アプリケーション」フォルダにドラッグして初めて起動すると、アプリは `/usr/local/bin/nigate` にシンボリックリンクの作成を試みます。ターミナルで `nigate` が見つからない場合は、Nigate の「設定」→「詳細設定」→「コマンドラインツール」で「インストール」をクリックしてください。

ターミナルで `nigate -d` を実行すると、「NTFS デバイス」が開きます。書き込みを有効にするには、対象のボリュームの「読み書き」をクリックしてください。コマンドラインツールからボリュームを直接マウントすることはできません。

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

依存ソフトウェアをインストールまたは削除するときは、**`sudo` を付けないでください**。削除する前に、すべての FUSE ボリュームを取り出してください。

`nigate --uninstall` で最後の Nigate をアンインストールすると、現在のユーザの Nigate の設定、カスタム背景、キャッシュ、ログイン項目も削除されます。NTFS の読み書きに必要な依存ソフトウェアも削除するかどうかは、ターミナルで別途確認を求められます。残す場合は、そのまま Return キーを押してください。

## お問い合わせと支援

<div align="center" markdown="1">

| Telegram で作者に連絡 | Nigate への寄付 |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="作者の Telegram 連絡用 QR コード" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="Nigate への寄付用 QR コード" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center"><a href="ACKNOWLEDGMENTS.md">ご協力いただいた皆さま</a>に感謝します。</p>
