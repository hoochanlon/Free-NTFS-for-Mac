#!/bin/sh

# Terminal-only options must not launch the app. Use the terminal locale even
# when Nigate is not running, and keep the option names the same in every language.
usage() {
    case ${LC_ALL:-${LC_MESSAGES:-${LANG:-}}} in
        zh_TW*|zh_HK*|zh_Hant*) set -- '開啟主視窗' '開啟 NTFS 卷頁面' '開啟設定' '在目前的終端機安裝缺少的相依項目' '顯示命令列說明' '顯示應用程式版本' ;;
        zh*) set -- '打开主窗口' '打开 NTFS 卷页面' '打开设置' '在当前终端一键安装缺少的依赖' '查看命令行帮助' '查看应用版本' ;;
        de*) set -- 'Hauptfenster öffnen' 'NTFS-Volumes anzeigen' 'Einstellungen öffnen' 'Fehlende Abhängigkeiten im aktuellen Terminal installieren' 'Hilfe anzeigen' 'App-Version anzeigen' ;;
        fr*) set -- 'Ouvrir la fenêtre principale' 'Afficher les volumes NTFS' 'Ouvrir les réglages' 'Installer les dépendances manquantes dans ce terminal' 'Afficher cette aide' 'Afficher la version' ;;
        es*) set -- 'Abrir la ventana principal' 'Mostrar los volúmenes NTFS' 'Abrir la configuración' 'Instalar las dependencias faltantes en esta terminal' 'Mostrar esta ayuda' 'Mostrar la versión' ;;
        pt*) set -- 'Abrir a janela principal' 'Mostrar volumes NTFS' 'Abrir as configurações' 'Instalar as dependências ausentes neste terminal' 'Mostrar esta ajuda' 'Mostrar a versão' ;;
        ja*) set -- 'メインウインドウを開く' 'NTFS ボリュームを表示' '設定を開く' '現在のターミナルで不足している依存ソフトウェアをインストール' 'ヘルプを表示' 'アプリのバージョンを表示' ;;
        ko*) set -- '메인 윈도우 열기' 'NTFS 볼륨 보기' '설정 열기' '현재 터미널에서 누락된 종속 항목 설치' '도움말 보기' '앱 버전 보기' ;;
        ru*) set -- 'Открыть главное окно' 'Показать тома NTFS' 'Открыть настройки' 'Установить недостающие зависимости в текущем терминале' 'Показать справку' 'Показать версию приложения' ;;
        uk*) set -- 'Відкрити головне вікно' 'Показати томи NTFS' 'Відкрити налаштування' 'Установити відсутні залежності в поточному терміналі' 'Показати довідку' 'Показати версію програми' ;;
        *) set -- 'Open the main window' 'Show NTFS volumes' 'Open Settings' 'Install missing dependencies in this terminal' 'Show this help' 'Show the app version' ;;
    esac
    case ${LC_ALL:-${LC_MESSAGES:-${LANG:-}}} in
        zh_TW*|zh_HK*|zh_Hant*) set -- "$@" '移除' '另行確認移除' '僅移除 nigate 命令連結' '確認後將應用程式移至垃圾桶，另詢問是否移除相依項目' ;;
        zh*) set -- "$@" '一键卸载' '单独确认后卸载' '只移除 nigate 命令链接' '确认后将应用移入废纸篓，另行询问是否卸载依赖' ;;
        de*) set -- "$@" 'Entfernen:' 'Nach Bestätigung entfernen:' 'Nur den Link zum Befehl nigate entfernen' 'App nach Bestätigung in den Papierkorb legen, Abhängigkeiten optional entfernen' ;;
        fr*) set -- "$@" 'Désinstaller :' 'Désinstaller après confirmation :' 'Supprimer uniquement le lien de la commande nigate' 'Confirmer la mise à la corbeille de l’app, puis choisir si les dépendances sont à supprimer' ;;
        es*) set -- "$@" 'Desinstalar:' 'Desinstalar tras confirmar:' 'Quitar solo el enlace al comando nigate' 'Confirmar el traslado de la app a la Papelera y elegir si se quitan las dependencias' ;;
        pt*) set -- "$@" 'Desinstalar:' 'Desinstalar após confirmação:' 'Remover apenas o link do comando nigate' 'Confirmar o envio do app ao Lixo e escolher se deseja remover as dependências' ;;
        ja*) set -- "$@" '削除：' '個別に確認して削除：' 'nigate コマンドのリンクのみ削除' '確認後にアプリをゴミ箱に移し、依存ソフトウェアの削除は別途確認' ;;
        ko*) set -- "$@" '제거:' '별도 확인 후 제거:' 'nigate 명령 링크만 제거' '확인 후 앱을 휴지통으로 이동하고 종속 항목 제거 여부를 별도로 확인' ;;
        ru*) set -- "$@" 'Удалить:' 'Удалить после подтверждения:' 'Удалить только ссылку на команду nigate' 'Переместить приложение в Корзину после подтверждения, отдельно спросить об удалении зависимостей' ;;
        uk*) set -- "$@" 'Видалити:' 'Видалити після підтвердження:' 'Видалити лише посилання на команду nigate' 'Після підтвердження перемістити програму в Смітник, окремо запитати про залежності' ;;
        *) set -- "$@" 'Uninstall' 'Uninstall after confirmation:' 'Remove only the nigate command link' 'Confirm moving the app to Trash; optionally remove dependencies' ;;
    esac
    printf '  %-28s %s\n' 'nigate' "$1" 'nigate --devices, -d' "$2" 'nigate --settings, -s' "$3" \
        'nigate --install-deps, -i' "$4" 'nigate --uninstall-deps, -u' "$7 ntfs-3g, macFUSE, fswatch" \
        'nigate -u --with-homebrew' "$8 Homebrew" 'nigate -u --with-clt' "$8 Xcode Command Line Tools" \
        'nigate --uninstall-cli' "$9" 'nigate --uninstall' "${10}" \
        'nigate --help, -h' "$5" 'nigate --version, -v' "$6"
}

# Only uninstall accepts additional options. Never pass raw arguments to open.
case "$#:${1-}" in
    0:) ;;
    1:--devices|1:-d) set -- --devices ;;
    1:--settings|1:-s) set -- --settings ;;
    1:--install-deps|1:-i) set -- --install-deps ;;
    1:--uninstall-cli|1:--uninstall) ;;
    [123]:--uninstall-deps|[123]:-u)
        shift
        for option do
            case "$option" in
                --with-homebrew|--with-clt) ;;
                *) usage >&2; exit 64 ;;
            esac
        done
        if [ "$#" -eq 2 ] && [ "$1" = "$2" ]; then usage >&2; exit 64; fi
        set -- --uninstall-deps "$@"
        ;;
    1:--version|1:-v) set -- --version ;;
    1:--help|1:-h) usage; exit 0 ;;
    *) usage >&2; exit 64 ;;
esac

# Follow /usr/local/bin/nigate to the release that installed it, not another
# copy of Nigate registered with Launch Services.
script=$(/usr/bin/readlink -f "$0") || exit 1
app=Nigate
case "$script" in
    *.app/Contents/Resources/bin/nigate)
        app=${script%/Contents/Resources/bin/nigate}
        plist="$app/Contents/Info.plist"
        ;;
    */Scripts/nigate.sh) plist="${script%/Scripts/nigate.sh}/Info.plist" ;;
esac

case ${1-} in
    --version)
        if [ -z "${plist-}" ] || ! version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$plist") || [ -z "$version" ]; then
            printf '%s\n' 'nigate: cannot read CFBundleShortVersionString' >&2
            exit 1
        fi
        printf 'Nigate %s\n' "$version"
        ;;
    --install-deps|--uninstall-deps|--uninstall-cli|--uninstall)
        if [ "$app" = "Nigate" ]; then
            printf 'nigate: %s requires the launcher inside an installed app bundle\n' "$1" >&2
            exit 1
        fi
        # Run the signed bundled binary directly so this works in the current TTY,
        # including when another Nigate instance is already open.
        exec "$app/Contents/MacOS/Nigate" "$@"
        ;;
    --devices|--settings)
        # Unlike --args, an open-URL event also reaches an existing instance.
        exec /usr/bin/open -a "$app" "nigate://${1#--}"
        ;;
    *) exec /usr/bin/open -a "$app" ;;
esac
