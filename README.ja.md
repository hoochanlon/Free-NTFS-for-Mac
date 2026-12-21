<p align="center">
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/hwuchenglung.svg" width="80" height="44" />
    <img src="./assets/images/badges/hwuchenglung.svg" alt="作者・胡成龍の署名" width="112" height="62" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/icons/nigate.svg" width="108" height="108" />
    <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/madeintaiwan-2.svg" width="80" height="45" />
    <img src="./assets/images/badges/madeintaiwan-2.svg" alt="台湾製" width="112" height="63" align="middle" />
  </picture>
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">macOS 14 以降で NTFS ドライブを読み書きできる、無料のオープンソースアプリです。</p>

<p align="center">
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac"><img src="https://img.shields.io/github/stars/hoochanlon/Free-NTFS-for-Mac?logo=github&style=flat-square" alt="Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT ライセンス"></a>
  <a href="mailto:hoochanlon@outlook.com"><img src="https://img.shields.io/badge/Email-お問い合わせ-blue?style=flat-square&logo=gmail&logoColor=white" alt="作者にメールを送る"></a>
</p>

<div class="language-switcher" align="center" markdown="1">

[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文（台灣）](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=ja"><img src="./assets/images/downloads/download-macos.svg" alt="Nigate Full 通常版をダウンロード（macOS 用 DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=ja&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="Nigate Lite 軽量版をダウンロード（macOS 用 DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">通常版（Full）と軽量版（Lite）の NTFS 読み書き機能は共通です。内蔵ガイドと「サイバー義眼」によるスキン変更機能は通常版でのみ利用できます。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">リリースノート</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">過去のバージョン</a>
</p>

## クイックスタート

1. 上の「Full」または「Lite」から最新版の DMG をダウンロードします。DMG を開き、`Nigate.app`（通常版）または `Nigate-Lite.app`（軽量版）を「アプリケーション」にドラッグします。
2. Nigate の「システムの依存関係」で「依存関係を確認」をクリックします。標準の設定では macFUSE と `ntfs-3g` が必要です。不足している場合は「依存関係を一括インストール」をクリックし、macOS の案内に従って機能拡張を許可してから、もう一度確認します。
3. NTFS ドライブを接続します。「NTFS デバイス」で対象のボリュームの「読み書き」をクリックし、求められたら管理者として認証します。マウントが完了すると、Finder からファイルを書き込めます。

自動マウントや複数のボリュームの読み取り専用・読み書きの一括切り替えに対応し、ファイル転送中は Mac のスリープを防ぐこともできます。画面と[通常版の内蔵ガイド](macos/Sources/Nigate/Resources/Help/help.ja.md)は 11 言語に対応しています。初期設定ではシステムの言語を使用します。「設定 → 言語」で変更できます。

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
swift run nigate --lite          # ガイドと「サイバー義眼」のスキン変更機能がない軽量版を実行
swift test                       # テストを実行
./macos/Scripts/build.sh         # dist/Nigate.app を作成
./macos/Scripts/package-dmg.sh   # アプリをビルドして dist/Nigate-<バージョン>.dmg を作成
./macos/Scripts/package-dmg.sh lite   # 軽量版のみ
./macos/Scripts/package-dmg.sh all    # 通常版と軽量版を同時に作成
./macos/Scripts/package-dmg.sh release lite   # 従来の書き方：軽量版のみ
./macos/Scripts/package-dmg.sh release both   # 従来の書き方：両方を作成
```

`build.sh` と `package-dmg.sh` はどちらも `lite` または `all`（通常版と軽量版の両方）を直接指定できます。既定値は `release full` で、従来の `[release|debug] [full|lite|both]` 形式も使えます。通常版には全言語のガイドとすべての画像・動画が含まれ、「サイバー義眼」でスキンを変更できます。軽量版にはガイドもスキン変更機能も含まれず、ガイドへのメニューやタブも表示されません。出力先は `dist/Nigate-Lite.app` と `dist/Nigate-Lite-<バージョン>.dmg` です。

通常版の DMG には `Nigate.app`、軽量版の DMG には `Nigate-Lite.app` が含まれます。入れ替えても設定は引き継がれます。いずれか一方をインストールしてください。標準ではアドホック署名を使用し、公証には提出しません。

## ninja のコマンドラインスクリプト

`ninja/` 内の Bash スクリプトは Nigate アプリとは独立して実行できます。使い方は [Ninja ガイド（英語）](ninja/README.md) を参照してください。

| スクリプト | 用途 |
| --- | --- |
| [`nigate.sh`](ninja/nigate.sh) | 新たに接続された NTFS ボリュームを自動検出し、macFUSE と `ntfs-3g` で読み書き可能な状態に再マウントします。 |
| [`kamui.sh`](ninja/kamui.sh) | `anylinuxfs` を使って Linux パーティションのマウント、アンマウント、マウント状態の確認を行います。 |
| [`kunai.sh`](ninja/kunai.sh) | macFUSE や `ntfs-3g-mac` など、NTFS の読み書きに必要なソフトウェアをインストールします。 |
| [`ninpo.sh`](ninja/ninpo.sh) | NTFS 関連の依存ソフトウェアをアンインストールします。Homebrew は残すこともできます。 |
| [`shuriken.sh`](ninja/shuriken.sh) | Gatekeeper とシステム整合性保護（SIP）の状態を確認し、アプリの実行許可を管理します。 |

`kamui-lang.sh` と `shuriken-lang.sh` は、簡体字中国語と英語のメッセージを表示するための言語ファイルです。それぞれ対応するスクリプトと同じディレクトリに置いてください。個別に実行する必要はありません。

> [!WARNING]
> `nigate.sh` と `kunai.sh` はシステム全体で Gatekeeper の無効化を試みます。実行前にスクリプトの内容を確認してください。

## お問い合わせと支援

<div align="center" markdown="1">

| Telegram で作者に連絡 | Nigate への寄付 |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="作者の Telegram 連絡用 QR コード" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="Nigate への寄付用 QR コード" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center"><a href="ACKNOWLEDGMENTS.md">ご協力いただいた皆さま</a>に感謝します。</p>
