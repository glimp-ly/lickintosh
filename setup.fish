#!/usr/bin/env fish

set -g repo (realpath (status dirname))
set -g src $repo/src
set -g qs_root ~/.config/quickshell
set -g dev_mode 0
set -g lk lickintosh
if test "$LICKINTOSH_DEV" = 1
    set -g dev_mode 1
    set -g lk lickintosh-dev
end
set -g qs_name $lk
set -g qs_dst $qs_root/$qs_name

function _detect_lang
    for v in $LICKINTOSH_LANG $LC_ALL $LC_MESSAGES $LANG
        test -n "$v"; or continue
        switch (string lower -- $v)
            case 'fr*'
                echo fr
            case 'es*'
                echo es
            case '*'
                echo en
        end
        return
    end
    echo en
end

set -g lang (_detect_lang)
set -g tr_exact_src
set -g tr_exact_dst
set -g tr_frag_src
set -g tr_frag_dst

if test $lang != fr; and test -r $src/tools/setup-i18n.txt
    set -l col 3
    test $lang = es; and set col 4
    for line in (cat $src/tools/setup-i18n.txt)
        string match -qr '^[EF]\|\|' -- $line; or continue
        set -l f (string split '||' -- $line)
        if test $f[1] = E
            set -a tr_exact_src $f[2]
            set -a tr_exact_dst $f[$col]
        else
            set -a tr_frag_src $f[2]
            set -a tr_frag_dst $f[$col]
        end
    end
end

function t
    set -l s (string join ' ' -- $argv)
    if test $lang = fr; or test -z "$s"
        printf '%s' $s
        return
    end
    set -l lead (string match -r '^\s*' -- $s)
    set -l body (string sub -s (math (string length -- "$lead") + 1) -- $s)
    set -l idx (contains -i -- $body $tr_exact_src)
    if test -n "$idx"
        set body $tr_exact_dst[$idx]
    else
        set -l mark (printf '\x01')
        set -l stop (printf '\x02')
        for i in (seq (count $tr_frag_src))
            set body (string replace -a -- $tr_frag_src[$i] "$mark$i$stop" $body)
        end
        if string match -q "*$mark*" -- $body
            for i in (seq (count $tr_frag_src))
                set body (string replace -a -- "$mark$i$stop" $tr_frag_dst[$i] $body)
            end
        end
        set body (string replace -r ' \?$' '?' -- $body)
    end
    printf '%s%s' "$lead" $body
end

function msg
    printf '%s\n' (t (string join ' ' -- $argv))
end

function qs_pattern
    echo "(^|/)[^ ]*(qs|quickshell)[^ ]* (-c|--config) $qs_name( |\$)"
end

function qs_running
    pgrep -u (id -u) -f -- (qs_pattern) >/dev/null 2>&1
end

function shell_log_path
    echo ~/.local/state/lickintosh/shell.log
end

function shell_log_size
    set -l f (shell_log_path)
    if test -f $f
        wc -c < $f | string trim
    else
        echo 0
    end
end

function shell_log_since --argument-names offset
    set -l f (shell_log_path)
    test -f $f; or return
    set -l size (wc -c < $f | string trim)
    test "$size" -lt "$offset" 2>/dev/null; and set offset 0
    tail -c +(math $offset + 1) $f
end

function shell_log_last_session
    set -l f (shell_log_path)
    test -f $f; or return
    awk '/lickintosh-start: starting qs \(attempt 1\)/ { n = NR } { l[NR] = $0 } END { for (i = (n ? n : 1); i <= NR; i++) print l[i] }' $f
end

function shell_log_failed --argument-names text
    string match -qr 'Failed to load configuration|giving up|qs exited with code|Segmentation|terminate called' -- $text
end

set -g shell_backup_dir ""
set -g launch_verdict wait
set -g launch_before 0

function shell_stop
    set -l b quickshell
    command -q qs; and set b qs
    $b -c $qs_name kill >/dev/null 2>&1
    for n in 1 2 3 4 5 6
        qs_running; or break
        sleep 0.5
    end
    qs_running; and pkill -u (id -u) -f -- (qs_pattern)
    pkill -u (id -u) -f -- tools/lickintosh-start >/dev/null 2>&1
    sleep 0.5
end

function shell_start_and_wait
    set -g launch_before (shell_log_size)
    nohup sh $qs_dst/tools/lickintosh-start >/dev/null 2>&1 &
    disown
    set -g launch_verdict wait
    set -l stable 0
    for n in (seq 1 24)
        sleep 1
        set -l fresh (shell_log_since $launch_before)
        if shell_log_failed "$fresh"
            set -g launch_verdict failed
            break
        end
        if qs_running
            set stable (math $stable + 1)
        else
            set stable 0
        end
        if test $stable -ge 8
            set -g launch_verdict ok
            break
        end
    end
end

function shell_report_failure
    for l in (shell_log_since $launch_before | grep -E 'ERROR|FATAL|giving up|invalid object|Segmentation' | head -6)
        msg "         $l" >&2
    end
    msg "    journal complet : "(shell_log_path) >&2
end

function shell_latest_backup
    ls -dt ~/.local/share/lickintosh/backups/shell-* 2>/dev/null | head -1
end

function shell_restore_backup --argument-names dir
    test -d "$dir"; or return 1
    for e in (ls $dir)
        rm -rf $qs_dst/$e
        cp -a $dir/$e $qs_dst/$e
    end
end
set -g fonts_dst ~/.local/share/fonts/SF
set -g icons_dst ~/.icons
set -g wallpapers_dst ~/Pictures/wallpapers
set -g hypr_dst ~/.config/hypr
test $dev_mode -eq 1; and set -g hypr_dst ~/.config/hypr-dev

set -g setup_only_assets archives config
set -g unpacked ~/.cache/$lk/assets
set -g managed shell.qml settings.qml installer.qml components services ui tools
set -g required_tools 'magick|convert:imagemagick' brightnessctl:brightnessctl playerctl:playerctl wl-copy:wl-clipboard grim:grim slurp:slurp hyprpicker:hyprpicker jq:jq curl:curl python3:python fastfetch:fastfetch xdg-open:xdg-utils xdg-user-dir:xdg-user-dirs pw-dump:pipewire wpctl:wireplumber nmcli:networkmanager bluetoothctl:bluez upower:upower powerprofilesctl:power-profiles-daemon 'wpa_supplicant|iwctl:wpa_supplicant' hyprpolkitagent:hyprpolkitagent dconf:dconf qt6ct:qt6ct hyprpm:hyprpm

set -l orig_argv $argv
argparse skip-deps no-launch no-hypr reinstall doctor uninstall rollback y/yes deps-plan deps-only gui cli plugin-hyprpm plugin-local hyprbars no-hyprbars agent -- $argv; or exit 1
set -q _flag_yes; and set -g assume_yes 1
if set -q _flag_agent
    set -g assume_yes 1
    set -g _flag_cli 1
    set -g agent_mode 1
    if command -q pkexec
        set -gx LICKINTOSH_ROOT_CMD pkexec
        if not pgrep -u (id -u) -f 'polkit-gnome|hyprpolkitagent|polkit-kde|lxpolkit|mate-polkit|xfce-polkit' >/dev/null 2>&1
            for pa in /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 /usr/libexec/hyprpolkitagent /usr/lib/hyprpolkitagent /usr/lib/polkit-kde-authentication-agent-1
                if test -x $pa
                    nohup $pa >/dev/null 2>&1 &
                    disown
                    sleep 0.4
                    break
                end
            end
        end
    end
end

if test (id -u) -eq 0
    msg "Ne lance pas setup.fish en root : les fichiers seraient installes pour root. Il demande sudo lui-meme quand il en a besoin." >&2
    exit 1
end

set -l shell_replaced 0
set -l blocking
set -l warnings

function ask_strict --argument-names question
    set -l hint "o/N"
    test $lang = en; and set hint "y/N"
    test $lang = es; and set hint "s/N"
    while true
        read -l -P (t "$question")" [$hint] " reply; or return 1
        if string match -qri '^(o|oui|y|yes|s|si|sí)$' -- $reply
            return 0
        else if string match -qri '^(n|non|no)?$' -- $reply
            return 1
        end
        msg "    reponse non reconnue : '$reply'. Reponds par o (oui) ou n (non)." >&2
    end
end

function ask --argument-names question
    set -q assume_yes; and return 0
    ask_strict $question
end

set -g setup_t0 (date +%s)

function elapsed_fmt
    set -l n $argv[1]
    printf '%d:%02d' (math -s0 "$n / 60") (math -s0 "$n % 60")
end

set -g steps_file ~/.local/state/lickintosh/step-times-v2.tsv
set -g step_cur ""
set -g step_t0 $setup_t0

set -g step_log

function step_record
    test -n "$step_cur"; or return
    set -a step_log (printf '%s\t%d' $step_cur (math (date +%s) - $step_t0))
    set -g step_cur ""
end

function steps_commit
    test (count $step_log) -gt 0; or return
    mkdir -p (dirname $steps_file)
    touch $steps_file
    set -l merged
    for line in (cat $steps_file)
        set -l key (string split -m1 \t -- $line)[1]
        set -l replaced 0
        for n in $step_log
            test (string split -m1 \t -- $n)[1] = $key; and set replaced 1
        end
        test $replaced -eq 0; and set -a merged $line
    end
    printf '%s\n' $merged $step_log | string match -v '' >$steps_file
end

function step_est
    if test -f $steps_file
        set -l v (string replace -f -r -- "^"(string escape --style=regex -- $argv[1])"\t" '' <$steps_file | head -n 1)
        test -n "$v"; and echo $v; and return
    end
    switch $argv[1]
        case "Prerequis*"
            echo 30
        case "Plugin Hyprland*"
            echo 240
    end
end

function steps_total
    test -f $steps_file; or begin
        echo 600
        return
    end
    set -l sum 0
    for v in (string replace -r '^.*\t' '' <$steps_file)
        set sum (math $sum + $v)
    end
    echo $sum
end

function say
    set -l title (t "$argv")
    step_record
    set -g step_cur "$argv"
    set -g step_t0 (date +%s)
    echo "==> $title  ["(elapsed_fmt (math (date +%s) - $setup_t0))"]"
    if test "$LICKINTOSH_PROGRESS" = 1
        set -l est (step_est "$argv")
        echo "@@est "(test -n "$est"; and echo $est; or echo 0)" $est_total_snapshot"
    end
end

set -g est_total_snapshot (steps_total)

function on_exit_record --on-event fish_exit
    step_record
    test "$argv[1]" = 0; and steps_commit
end

function hpm_prepare
    set -l shim_dir ~/.local/share/lickintosh/hyprpm-bin
    mkdir -p $shim_dir
    printf '%s\n' '#!/bin/sh' 'case "$1" in -k|-K|-v|echo) exit 0 ;; esac' 'if [ "$1" = install ]; then' '  shift' '  n=$#' '  while [ $n -gt 0 ]; do' '    a=$1; shift; n=$((n-1))' '    case "$a" in -o|-g) shift; n=$((n-1)) ;; *) set -- "$@" "$a" ;; esac' '  done' '  exec /usr/bin/install "$@"' 'fi' 'exec "$@"' >$shim_dir/sudo
    printf '%s\n' '#!/bin/sh' 'if [ "$1" = -R ] && [ "$2" = 644 ] && [ $# -eq 3 ]; then' '  /usr/bin/find "$3" -type f -exec /usr/bin/chmod 644 {} +' '  exit $?' 'fi' 'exec /usr/bin/chmod "$@"' >$shim_dir/chmod
    chmod +x $shim_dir/sudo $shim_dir/chmod
    set -l me (id -un)
    set -l grp (id -gn)
    set -l store /var/cache/hyprpm/$me
    msg "    hyprpm : preparation du dossier d'etat $store"
    as_root sh -c 'mkdir -p -m 755 /var/cache/hyprpm "$1" "$1/headersRoot" && chown -R "$2" "$1" && chmod -R u+rwX,go+rX "$1"' sh $store $me:$grp
    mkdir -p ~/.local/share/hyprpm ~/.cache/hyprpm 2>/dev/null
    for d in ~/.local/share/hyprpm ~/.cache/hyprpm ~/.local/state/hyprpm
        test -e $d; and test (stat -c %U $d) != $me; and as_root chown -R $me:$grp $d
    end
    set -g hpm_path $shim_dir":"(string join : $PATH)
end

function hpm
    env PATH=$hpm_path hyprpm $argv
end

function hpm_source
    set -g hpm_url (git -C $repo_active remote get-url origin 2>/dev/null)
    set -g hpm_branch (git -C $repo_active rev-parse --abbrev-ref HEAD 2>/dev/null)
    set -l cfg_channel (jq -r '.updates.channel // empty' ~/.config/lickintosh/shell-config.json 2>/dev/null)
    test -n "$cfg_channel"; and set hpm_branch $cfg_channel
    set hpm_url (string replace -r '^git@github\.com:' 'https://github.com/' -- $hpm_url)
    test -d $repo_active/.git; and set hpm_url (path resolve $repo_active)
    if git -C $repo_active rev-parse --verify -q origin/$hpm_branch >/dev/null 2>&1
        set hpm_branch origin/$hpm_branch
    end
end

function run_logged_lines
    tr '\r' '\n' <$argv[1] 2>/dev/null | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' | string match -v -r '^\s*$'
end

function run_logged
    set -l label $argv[1]
    set -l cmd $argv[2..-1]
    set -l log (mktemp)
    set -l t0 (date +%s)
    set -l shown 0
    set -l quiet_since $t0
    set -l hb_gap 15
    msg "    $label : demarrage"
    sh -c '"$@" >"$0" 2>&1; echo $? >"$0.st"' $log $cmd &
    set -l pid $last_pid
    while kill -0 $pid 2>/dev/null
        sleep 1
        set -l lines (run_logged_lines $log)
        if test (count $lines) -gt $shown
            for line in $lines[(math $shown + 1)..-1]
                msg "    $line"
            end
            set shown (count $lines)
            set quiet_since (date +%s)
        else if test (math (date +%s) - $quiet_since) -ge $hb_gap
            msg "    $label : toujours en cours, "(elapsed_fmt (math (date +%s) - $t0))" ecoulees, aucune sortie depuis "(math (date +%s) - $quiet_since)" s"
            set quiet_since (date +%s)
            set hb_gap 60
        end
    end
    wait $pid
    set -l st (cat $log.st 2>/dev/null | string trim)
    test -n "$st"; or set st 1
    set -l lines (run_logged_lines $log)
    if test (count $lines) -gt $shown
        for line in $lines[(math $shown + 1)..-1]
            msg "    $line"
        end
    end
    mkdir -p ~/.local/state/lickintosh
    set -l keep ~/.local/state/lickintosh/(string replace -a -r '[^a-z0-9]+' - -- (string lower -- $label)).log
    cp $log $keep 2>/dev/null
    rm -f $log $log.st
    msg "    $label : termine en "(elapsed_fmt (math (date +%s) - $t0))" (code $st)"
    if test $st -ne 0
        msg "    journal complet : $keep"
    end
    return $st
end

function have_any
    for c in $argv
        command -q $c; and return 0
        switch $c
            case wpa_supplicant
                test -x /usr/sbin/wpa_supplicant; and return 0
                test -x /sbin/wpa_supplicant; and return 0
            case hyprpolkitagent
                systemctl --user cat hyprpolkitagent.service >/dev/null 2>&1; and return 0
                test -x /usr/lib/hyprpolkitagent/hyprpolkitagent; and return 0
        end
    end
    return 1
end

function net_conflict_units
    command -q systemctl; or return 0
    systemctl is-active --quiet NetworkManager.service; or return 0
    if systemctl is-active --quiet systemd-networkd.service
        if networkctl --no-legend list 2>/dev/null | string match -qr '\swlan\s+\S+\s+(configured|configuring)'
            echo systemd-networkd.service
        end
    end
    for u in dhcpcd connman netctl
        systemctl is-active --quiet $u.service; and echo $u.service
    end
end

function net_stop_units
    for u in $argv
        echo $u
        if test $u = systemd-networkd.service
            for extra in systemd-networkd.socket systemd-networkd-varlink.socket systemd-networkd-varlink-metrics.socket systemd-networkd-resolve-hook.socket systemd-networkd-wait-online.service
                systemctl cat $extra >/dev/null 2>&1; and echo $extra
            end
        end
    end
end

function xdg_icons_dir
    if set -q XDG_DATA_HOME; and test -n "$XDG_DATA_HOME"
        echo $XDG_DATA_HOME/icons
    else
        echo $HOME/.local/share/icons
    end
end

function link_xdg_icon --argument-names name
    set -l xdg (xdg_icons_dir)
    test -d $icons_dst/$name; or return 0
    test "$xdg" = "$icons_dst"; and return 0
    mkdir -p $xdg
    if test -L $xdg/$name; or not test -e $xdg/$name
        ln -sfn $icons_dst/$name $xdg/$name
        msg "    lien cree : $xdg/$name"
    else
        msg "    $xdg/$name existe deja, conserve"
    end
end

function same_tree --argument-names from to
    test -d $to; and not test -L $to; or return 1
    diff -rq --no-dereference -x icon-theme.cache $from $to >/dev/null 2>&1
end

function replace_tree --argument-names from to
    rm -rf $to.new
    if not cp -a $from $to.new
        rm -rf $to.new
        return 1
    end
    rm -rf $to
    mv $to.new $to
end

function in_group --argument-names grp
    id -nG 2>/dev/null | string split ' ' | contains -- $grp
end

function has_backlight
    test -d /sys/class/backlight; and test (count /sys/class/backlight/*) -gt 0 2>/dev/null
end

function version_ge --argument-names have want
    test -n "$have"; or return 1
    test (printf '%s\n%s\n' $want $have | sort -V | head -1) = $want
end

function as_root
    if set -q LICKINTOSH_ROOT_CMD
        $LICKINTOSH_ROOT_CMD $argv
    else if command -q sudo
        sudo $argv
    else if command -q doas
        doas $argv
    else
        msg "    ni sudo ni doas : lance cette commande en root : $argv" >&2
        return 1
    end
end

function os_field --argument-names file key
    test -r $file; or return 0
    sed -n "s/^$key=//p" $file | head -1 | string replace -ar '["\']' '' | string lower
end

function detect_family --argument-names os_id os_like
    if test -e /run/ostree-booted
        echo ostree
        return
    end
    for id in $os_id (string split ' ' -- $os_like)
        switch $id
            case nixos
                echo nixos
                return
            case arch archarm cachyos endeavouros manjaro garuda artix
                echo arch
                return
            case debian ubuntu linuxmint pop raspbian elementary zorin neon kali
                echo debian
                return
            case fedora rhel centos rocky almalinux nobara
                echo fedora
                return
            case opensuse opensuse-leap opensuse-tumbleweed opensuse-slowroll sles suse
                echo suse
                return
            case void
                echo void
                return
            case alpine
                echo alpine
                return
            case gentoo
                echo gentoo
                return
        end
    end
    for pair in pacman:arch apt-get:debian dnf:fedora zypper:suse xbps-install:void apk:alpine emerge:gentoo
        set -l parts (string split : $pair)
        if command -q $parts[1]
            echo $parts[2]
            return
        end
    end
    echo unknown
end

function pkg_for --argument-names family item
    switch $item
        case ocr
            switch $family
                case arch
                    printf '%s\n' tesseract tesseract-data-fra tesseract-data-eng slurp grim wl-clipboard
                case debian
                    printf '%s\n' tesseract-ocr tesseract-ocr-fra slurp grim wl-clipboard
                case fedora
                    printf '%s\n' tesseract tesseract-langpack-fra slurp grim wl-clipboard
            end
        case khal
            echo khal
        case localsend scrcpy keepassxc gnome-network-displays
            echo $item
        case malcontent
            switch $family
                case debian
                    echo malcontent-gui
                case '*'
                    echo malcontent
            end
        case mod_graphs
            switch $family
                case arch
                    echo qt6-graphs
                case debian
                    echo qml6-module-qtgraphs
                case fedora
                    echo qt6-qtgraphs
            end
        case mod_vectorimage
            switch $family
                case arch
                    echo qt6-svg
                case debian
                    echo qml6-module-qtquick-vectorimage
                case fedora
                    echo qt6-qtsvg
            end
        case mod_declarative
            switch $family
                case arch
                    echo qt6-declarative
                case debian
                    printf '%s\n' qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtquick-window qml6-module-qtquick-effects qml6-module-qtquick-shapes qml6-module-qtquick-templates qml6-module-qt-labs-folderlistmodel
                case fedora
                    echo qt6-qtdeclarative
            end
        case qt_wayland
            switch $family
                case fedora
                    echo qt6-qtwayland
                case '*'
                    echo qt6-wayland
            end
        case plugin_build
            switch $family
                case arch
                    printf '%s\n' cmake ninja pkgconf gcc hyprland glslang pixman libdrm libinput libxkbcommon wayland mesa libglvnd systemd-libs lua qt6-base qt6-declarative
                case debian
                    printf '%s\n' cmake ninja-build pkg-config g++ hyprland hyprland-dev glslang-dev libpixman-1-dev libdrm-dev libinput-dev libudev-dev libxkbcommon-dev libwayland-dev libegl-dev libgles-dev libgbm-dev liblua5.4-dev qt6-base-dev qt6-declarative-dev
                case fedora
                    printf '%s\n' cmake ninja-build pkgconf-pkg-config gcc-c++ hyprland-devel glslang-devel pixman-devel libdrm-devel libinput-devel systemd-devel libxkbcommon-devel wayland-devel mesa-libEGL-devel mesa-libGLES-devel mesa-libgbm-devel lua-devel qt6-qtbase-devel qt6-qtdeclarative-devel
            end
        case hymission_build
            switch $family
                case arch
                    printf '%s\n' hyprland git cmake ninja make pkgconf gcc lua glib2 gtk4 libadwaita gtk4-layer-shell
                case debian
                    printf '%s\n' hyprland hyprland-dev git cmake ninja-build make pkg-config g++ liblua5.4-dev libglib2.0-dev libgtk-4-dev libadwaita-1-dev libgtk4-layer-shell-dev
                case fedora
                    printf '%s\n' hyprland-devel git cmake ninja-build make pkgconf-pkg-config gcc-c++ lua-devel glib2-devel gtk4-devel libadwaita-devel gtk4-layer-shell-devel
            end
        case hyprpm hyprpm_build
            switch $family
                case arch
                    printf '%s\n' hyprland hyprpm git cmake meson ninja cpio pkgconf gcc
                case debian
                    printf '%s\n' hyprland git cmake meson ninja-build cpio pkg-config g++
                case fedora
                    printf '%s\n' hyprland hyprland-devel git cmake meson ninja-build cpio pkgconf-pkg-config gcc-c++
            end
        case imagemagick
            switch $family
                case fedora
                    echo ImageMagick
                case '*'
                    echo imagemagick
            end
        case pipewire
            switch $family
                case debian
                    echo pipewire-bin
                case fedora
                    echo pipewire-utils
                case '*'
                    echo pipewire
            end
        case dconf
            switch $family
                case debian
                    echo dconf-cli
                case '*'
                    echo dconf
            end
        case wpa_supplicant
            switch $family
                case debian
                    echo wpasupplicant
                case '*'
                    echo wpa_supplicant
            end
        case networkmanager
            switch $family
                case debian
                    echo network-manager
                case fedora
                    echo NetworkManager
                case '*'
                    echo networkmanager
            end
        case bluez
            switch $family
                case arch
                    printf '%s\n' bluez bluez-utils
                case '*'
                    echo bluez
            end
        case '*'
            echo $item
    end
end

function pkg_available --argument-names family pkg
    switch $family
        case arch
            pacman -Si $pkg >/dev/null 2>&1
        case debian
            set -l cand (apt-cache policy $pkg 2>/dev/null | string match -r 'Candidate: (\S+)')[2]
            test -n "$cand"; and test "$cand" != "(none)"
        case fedora
            dnf -q info $pkg >/dev/null 2>&1
        case '*'
            return 1
    end
end

function pkg_installed --argument-names family pkg
    switch $family
        case arch
            pacman -Qi $pkg >/dev/null 2>&1
        case debian
            dpkg-query -W -f='${Status}' $pkg 2>/dev/null | grep -q 'install ok installed'
        case fedora
            rpm -q $pkg >/dev/null 2>&1
        case '*'
            return 1
    end
end

function pkg_install --argument-names family
    set -l pkgs $argv[2..-1]
    switch $family
        case arch
            as_root pacman -S --needed --noconfirm $pkgs
        case debian
            as_root apt-get install -y $pkgs
        case fedora
            as_root dnf install -y $pkgs
        case '*'
            return 1
    end
end

function install_quickshell --argument-names family os_id os_like
    switch $family
        case arch
            as_root pacman -S --needed --noconfirm quickshell
        case debian
            if pkg_available debian quickshell
                as_root apt-get install -y quickshell
            else if contains -- ubuntu $os_id (string split ' ' -- $os_like)
                msg "    quickshell n'est pas dans les depots de cette version. Le guide officiel indique le PPA ppa:avengemedia/danklinux."
                ask_strict "    Ajouter ce PPA (depot tiers) puis installer quickshell ?"; or return 1
                as_root apt-get install -y software-properties-common; or return 1
                as_root add-apt-repository -y ppa:avengemedia/danklinux; or return 1
                as_root apt-get update; or return 1
                as_root apt-get install -y quickshell
            else
                msg "    quickshell n'est pas dans les depots de cette version de Debian (seulement testing et unstable)."
                return 1
            end
        case fedora
            if pkg_available fedora quickshell
                as_root dnf install -y quickshell
            else
                msg "    quickshell n'est pas dans les depots actifs. Le guide officiel indique le COPR errornointernet/quickshell."
                ask_strict "    Activer ce COPR (depot tiers) puis installer quickshell ?"; or return 1
                as_root dnf copr enable -y errornointernet/quickshell; or return 1
                as_root dnf install -y quickshell
            end
        case '*'
            return 1
    end
end

function quickshell_hint --argument-names family
    switch $family
        case suse
            msg "    openSUSE : depot Open Build Service home:AvengeMedia:danklinux (paquet quickshell), voir https://quickshell.org/docs/v0.3.0/guide/install-setup"
        case gentoo
            msg "    Gentoo (en root) : emerge eselect-repository ; eselect repository enable guru ; emerge --sync guru ; emerge gui-apps/quickshell"
        case nixos
            msg "    NixOS : ajoute quickshell (nixpkgs) a ta configuration ou a ton profil"
        case ostree
            msg "    Systeme immuable : installe quickshell dans une couche (rpm-ostree) ou une boite, puis relance setup.fish"
        case '*'
            msg "    Installe Quickshell 0.2 ou plus avec le gestionnaire de ta distribution ou depuis les sources : https://quickshell.org/docs/v0.3.0/guide/install-setup"
    end
end

function missing_items
    for pair in $argv
        set -l parts (string split -m1 : $pair)
        have_any (string split '|' $parts[1]); or echo $parts[2]
    end
end

function refresh_index --argument-names family
    set -q __idx_refreshed; and return 0
    set -g __idx_refreshed 1
    test $family = debian; and as_root apt-get update
    return 0
end

function install_items --argument-names family
    set -l pkgs
    for item in $argv[2..-1]
        for p in (pkg_for $family $item)
            pkg_installed $family $p; and continue
            if pkg_available $family $p
                contains -- $p $pkgs; or set -a pkgs $p
            else
                msg "    indisponible : $p" >&2
            end
        end
    end
    test (count $pkgs) -eq 0; and return 0
    msg "    installation : $pkgs"
    pkg_install $family $pkgs
end

function module_item --argument-names mod
    switch $mod
        case QtGraphs
            echo mod_graphs
        case QtQuick.VectorImage
            echo mod_vectorimage
        case 'Quickshell*'
            echo quickshell
        case '*'
            echo mod_declarative
    end
end

function qml_missing --argument-names bin
    set -l dir (mktemp -d)
    set -l i 0
    for m in $argv[2..-1]
        set i (math $i + 1)
        if test $m = Quickshell
            printf 'import Quickshell\nShellRoot { Component.onCompleted: Qt.quit() }\n' > $dir/$i.qml
        else
            printf 'import %s\nimport Quickshell\nShellRoot { Component.onCompleted: Qt.quit() }\n' $m > $dir/$i.qml
        end
        env QT_QPA_PLATFORM=offscreen timeout 10 $bin -p $dir/$i.qml --no-color > $dir/$i.log 2>&1 &
    end
    wait
    set i 0
    for m in $argv[2..-1]
        set i (math $i + 1)
        grep -qF "module \"$m\"" $dir/$i.log; and echo $m
    end
    rm -rf $dir
end

function backup --argument-names file
    test -e $file; and cp -a $file $file.bak-(date +%Y%m%d-%H%M%S)
end

function ini_get --argument-names file section key
    test -f $file; or return 0
    awk -F= -v s="[$section]" -v k="$key" '$0==s{f=1;next} /^\[/{f=0} f&&$1==k{sub(/^[^=]*=/,"");print;exit}' $file
end

function ini_set --argument-names file section key value
    set -l tmp (mktemp)
    if test -f $file
        awk -v s="[$section]" -v k="$key" -v v="$value" 'BEGIN{FS="="} { if ($0==s) {insec=1; print; next} if ($0 ~ /^\[/) { if (insec && !done) {print k"="v; done=1}; insec=0 } if (insec && $1==k) { if (!done) {print k"="v; done=1}; next } print } END { if (insec && !done) print k"="v; else if (!done) {print ""; print s; print k"="v} }' $file > $tmp
    else
        printf '[%s]\n%s=%s\n' $section $key $value > $tmp
    end
    mkdir -p (dirname $file)
    cat $tmp > $file
    rm -f $tmp
end

function d_ok
    msg "    [ok] $argv"
end

function d_bad
    msg "    [!!] $argv"
    set -g doctor_bad (math $doctor_bad + 1)
end

function d_info
    msg "    [..] $argv"
end

function run_doctor
    set -g doctor_bad 0
    set -l state_dir ~/.local/state/lickintosh
    set -l log $state_dir/shell.log

    say "Session"
    set -l os_id (os_field /etc/os-release ID)
    d_info "distribution : $os_id, famille "(detect_family "$os_id" (os_field /etc/os-release ID_LIKE))
    if test "$XDG_SESSION_TYPE" = wayland
        d_ok "session Wayland"
    else
        d_bad "la session n'est pas Wayland (XDG_SESSION_TYPE=$XDG_SESSION_TYPE)"
    end
    if set -q HYPRLAND_INSTANCE_SIGNATURE
        set -l hv (Hyprland --version 2>/dev/null | head -1 | string match -r '\d+\.\d+\.\d+')
        if test -z "$hv"
            set hv (hyprctl version 2>/dev/null | string match -r '\d+\.\d+\.\d+' | head -1)
        end
        if test -z "$hv"
            d_info "version de Hyprland introuvable"
        else if version_ge $hv 0.57.0
            d_ok "Hyprland $hv"
        else
            d_bad "Hyprland $hv : la configuration Lua demande 0.57 ou plus"
        end
    else
        d_info "pas dans une session Hyprland : verifications de session ignorees"
    end
    if test -f ~/.config/hypr/hyprland.lua
        d_ok "configuration Lua presente (~/.config/hypr/hyprland.lua)"
    else
        d_bad "~/.config/hypr/hyprland.lua est absent : lance setup.fish pour installer la configuration"
    end
    if grep -rqs lickintosh-start ~/.config/hypr
        d_ok "autostart : lickintosh-start"
    else
        d_bad "l'autostart ne lance pas lickintosh-start (le shell ne sera pas relance apres un plantage) : relance setup.fish"
    end

    say "Quickshell"
    set -l qs_bin
    for c in qs quickshell
        if command -q $c
            set qs_bin $c
            break
        end
    end
    if test -z "$qs_bin"
        d_bad "Quickshell est introuvable dans le PATH"
    else
        set -l qv ($qs_bin --version 2>/dev/null | head -1 | string match -r '\d+\.\d+\.\d+')
        if test -n "$qv"; and not version_ge $qv 0.2.0
            d_bad "Quickshell $qv est trop ancien (0.2.0 minimum)"
        else
            d_ok "Quickshell $qv"
        end
        set -l mods QtQuick Quickshell QtQuick.Layouts QtQuick.Controls QtQuick.VectorImage QtQuick.Effects QtQuick.Window QtQuick.Shapes QtGraphs Qt.labs.folderlistmodel Quickshell.Io Quickshell.Wayland Quickshell.Hyprland Quickshell.Widgets Quickshell.Services.UPower Quickshell.Bluetooth Quickshell.Services.Pipewire Quickshell.Services.Notifications Quickshell.Services.SystemTray Quickshell.Services.Pam Quickshell.Services.Mpris
        set -l missing_mods (qml_missing $qs_bin $mods)
        if test (count $missing_mods) -eq 0
            d_ok "tous les modules QML sont disponibles"
        else
            d_bad "modules QML manquants : $missing_mods"
        end
        if test (count (qml_missing $qs_bin QtMultimedia)) -gt 0
            d_info "QtMultimedia absent : les fonds d'ecran video sont indisponibles (paquet qt6-multimedia)"
        end
    end

    say "Outils"
    set -l missing_tools (missing_items $required_tools)
    if test (count $missing_tools) -eq 0
        d_ok "tous les outils requis sont installes"
    else
        d_bad "outils manquants (paquets) : $missing_tools"
    end
    if command -q fish
        d_ok "fish "(fish --version | string match -r '\d+\.\d+\.\d+')
    end

    say "Services"
    for u in NetworkManager bluetooth upower power-profiles-daemon
        if systemctl is-active --quiet $u.service 2>/dev/null
            d_ok "$u actif"
        else if systemctl cat $u.service >/dev/null 2>&1
            d_bad "$u est installe mais inactif : sudo systemctl enable --now $u"
        else
            d_info "$u n'est pas installe"
        end
    end
    set -l doc_conflicts (net_conflict_units)
    if test (count $doc_conflicts) -gt 0
        set -l doc_stop (net_stop_units $doc_conflicts)
        d_bad "gestionnaires reseau en conflit avec NetworkManager : $doc_conflicts (Wi-Fi instable) : sudo systemctl stop $doc_stop; sudo systemctl disable $doc_stop"
    end
    if has_backlight
        if in_group video
            d_ok "utilisateur dans le groupe video (luminosite)"
        else
            d_bad "utilisateur hors du groupe video, brightnessctl peut etre refuse : sudo usermod -aG video $USER"
        end
    end
    for u in pipewire wireplumber
        if systemctl --user is-active --quiet $u.service 2>/dev/null
            d_ok "$u actif"
        else if systemctl --user cat $u.service >/dev/null 2>&1
            d_bad "$u est inactif : systemctl --user enable --now $u"
        else
            d_info "$u n'est pas gere par systemd (ignore)"
        end
    end
    for n in dunst mako swaync
        pgrep -x $n >/dev/null 2>&1; and d_bad "$n tourne et prend le nom D-Bus des notifications : arrete-le (systemctl --user disable --now $n)"
    end

    say "Installation"
    if test -f $qs_dst/shell.qml
        d_ok "shell installe dans $qs_dst"
        set -l changed
        for e in $managed
            test -e $src/$e; or continue
            diff -rq $src/$e $qs_dst/$e >/dev/null 2>&1; or set -a changed $e
        end
        if test (count $changed) -eq 0
            d_ok "l'installation est identique au depot"
        else
            d_info "different du depot : $changed (relance setup.fish pour mettre a jour)"
        end
    else
        d_bad "$qs_dst/shell.qml est absent : lance setup.fish"
    end
    test -f $qs_dst/tools/lickintosh-start; and d_ok "lanceur de demarrage present"; or d_bad "tools/lickintosh-start est absent de l'installation"
    test -f $qs_dst/ui/lockscreen/pam.d/lickintosh-lock; and d_ok "configuration PAM de l'ecran de verrouillage presente"; or d_bad "ui/lockscreen/pam.d/lickintosh-lock est absent"
    if command -q fc-list; and fc-list 2>/dev/null | grep -qi "SF Pro"
        d_ok "police SF Pro installee"
    else
        d_bad "police SF Pro introuvable (fc-list) : lance setup.fish"
    end
    test -d $icons_dst/MacTahoe-dark; and d_ok "theme d'icones MacTahoe-dark"; or d_bad "theme d'icones MacTahoe-dark absent de $icons_dst"
    if test -d $icons_dst/MacTahoe-dark
        test -f $icons_dst/MacTahoe-dark/index.theme; or d_bad "theme d'icones MacTahoe-dark sans index.theme : relance setup.fish"
        set -l xdg_doc (xdg_icons_dir)
        if test "$xdg_doc" != "$icons_dst"
            if test -f $xdg_doc/MacTahoe-dark/index.theme
                d_ok "theme d'icones visible de KDE ($xdg_doc)"
            else
                d_bad "theme d'icones MacTahoe-dark absent de $xdg_doc : KDE ne le trouve pas, relance setup.fish"
            end
        end
        if test (ini_get ~/.config/gtk-3.0/settings.ini Settings gtk-icon-theme-name) = MacTahoe-dark
            d_ok "icones GTK (settings.ini) : MacTahoe-dark"
        else
            d_bad "icones GTK (settings.ini) non reglees sur MacTahoe-dark : relance setup.fish"
        end
        if command -q dconf
            set -l dconf_icons (dconf read /org/gnome/desktop/interface/icon-theme 2>/dev/null)
            if test "$dconf_icons" = "'MacTahoe-dark'"
                d_ok "icones GTK4 et libadwaita (dconf) : MacTahoe-dark"
            else
                d_bad "icones GTK4 et libadwaita (dconf) : $dconf_icons au lieu de MacTahoe-dark : relance setup.fish"
            end
        else
            d_bad "dconf est absent : les applications GTK4 et libadwaita gardent leurs icones par defaut"
        end
        if test (ini_get ~/.config/kdeglobals Icons Theme) = MacTahoe-dark
            d_ok "icones KDE (kdeglobals) : MacTahoe-dark"
        else
            d_bad "icones KDE (kdeglobals) non reglees sur MacTahoe-dark : relance setup.fish"
        end
        if not command -q qt6ct
            d_bad "qt6ct est absent : les applications Qt hors KDE gardent leurs icones par defaut"
        else if test (ini_get ~/.config/qt6ct/qt6ct.conf Appearance icon_theme) != MacTahoe-dark
            d_bad "icones Qt (qt6ct.conf) non reglees sur MacTahoe-dark : relance setup.fish"
        else if test "$QT_QPA_PLATFORMTHEME" != qt6ct
            d_bad "QT_QPA_PLATFORMTHEME n'est pas qt6ct dans cette session : ferme et rouvre ta session Hyprland apres l'installation de la configuration"
        else
            d_ok "icones Qt (qt6ct) : MacTahoe-dark"
        end
    end
    if test -d $icons_dst/MacOS-Tahoe-Cursor/cursors; and test -f $icons_dst/MacOS-Tahoe-Cursor/index.theme
        d_ok "curseur MacOS-Tahoe-Cursor"
    else if test -d $icons_dst/MacOS-Tahoe-Cursor
        d_bad "curseur MacOS-Tahoe-Cursor incomplet dans $icons_dst (pas de cursors/index.theme a la racine) : relance setup.fish"
    else
        d_bad "curseur MacOS-Tahoe-Cursor absent de $icons_dst"
    end

    say "Etat du shell"
    if qs_running
        d_ok "Quickshell tourne"
    else
        d_bad "Quickshell ne tourne pas : sh $qs_dst/tools/lickintosh-start"
    end
    if test -f $log
        set -l session (shell_log_last_session)
        if qs_running; and shell_log_failed "$session"
            d_bad "Quickshell tourne mais le dernier lancement a echoue ou plante en boucle : voir les erreurs ci-dessous"
        end
        set -l errs (printf '%s\n' $session | grep -E 'ERROR|FATAL|invalid object|Segmentation|giving up' | tail -5)
        if test (count $errs) -eq 0
            d_ok "aucune erreur grave dans $log"
        else
            d_bad "erreurs recentes dans $log :"
            for l in $errs
                msg "         $l"
            end
        end
        if printf '%s\n' $session | grep -q 'was built against Qt .* but the system has updated'
            d_bad "Quickshell a ete compile avec une autre version de Qt que celle du systeme (plantages probables) : reinstalle ou recompile le paquet quickshell"
        end
        set -l capture_fails (printf '%s\n' $session | grep -c 'screencopy failure')
        if test "$capture_fails" -gt 20 2>/dev/null
            d_info "$capture_fails echecs de capture d'ecran (screencopy) dans le journal : le verre peut afficher le fond d'ecran seul"
        end
    else
        d_info "pas encore de journal ($log)"
    end
    if command -q lspci
        for l in (lspci 2>/dev/null | grep -Ei 'vga|3d controller|display controller')
            d_info "carte graphique : "(string replace -r '^\S+ ' '' -- $l)
        end
    end

    echo
    if test $doctor_bad -eq 0
        say "Aucun probleme detecte."
    else
        say "$doctor_bad probleme(s) a regler."
        return 1
    end
end

function ini_unset --argument-names file section key
    test -f $file; or return 0
    set -l tmp (mktemp)
    awk -F= -v s="[$section]" -v k="$key" '$0==s{f=1;print;next} /^\[/{f=0} f&&$1==k{next} {print}' $file > $tmp
    cat $tmp > $file
    rm -f $tmp
end

function baks_of --argument-names file
    find (dirname $file) -maxdepth 1 -name (basename $file).bak-'*' 2>/dev/null | sort
end

function restore_or_remove --argument-names file
    set -l baks (baks_of $file)
    if test (count $baks) -gt 0
        cp -f $baks[-1] $file; and rm -f $baks
        msg "    restaure : $file"
    else if test -e $file
        rm -f $file
        msg "    supprime : $file"
    end
end

function unpack_assets
    set -l archives $src/assets/archives/*.tar.xz
    test (count $archives) -gt 0; or return 1
    set -l stamp (cat $archives | cksum | string replace -a ' ' -)
    test -f $unpacked/.stamp; and test (cat $unpacked/.stamp) = "$stamp"; and return 0
    rm -rf $unpacked
    mkdir -p $unpacked
    for a in $archives
        tar -xJf $a -C $unpacked; or return 1
    end
    echo $stamp >$unpacked/.stamp
end

function run_uninstall
    say "Desinstallation de Lickintosh"
    if test -e $qs_dst; and test (realpath $src) = (realpath $qs_dst)
        msg "    le depot est le dossier du shell ($qs_dst) : desinstallation refusee pour ne pas supprimer le depot." >&2
        return 1
    end
    unpack_assets
    sh $src/assets/config/hypr/hyprlua/app-buttons.sh on >/dev/null 2>&1
    if grep -qs lickintosh-logo ~/.config/fastfetch/config.jsonc
        rm -f ~/.config/fastfetch/config.jsonc
        test -e ~/.config/fastfetch/config.jsonc.before-lickintosh; and mv ~/.config/fastfetch/config.jsonc.before-lickintosh ~/.config/fastfetch/config.jsonc
    end
    rm -f ~/.config/fastfetch/lickintosh-logo.txt
    grep -qsx '# lickintosh' ~/.config/khal/config; and rm -f ~/.config/khal/config
    set -l uid (id -u)
    set -l data
    set -a data $qs_dst ~/.config/lickintosh ~/.local/state/lickintosh ~/.cache/lickintosh ~/.local/share/lickintosh ~/.local/lib/lickintosh ~/.config/macos-shell ~/.local/share/quickshell/battery-history.csv ~/.cache/quickshell/wallpaper_thumbs
    set -a data (find ~/.cache/quickshell -maxdepth 1 \( -name 'spotlight_*' -o -name 'clip_*.lock' \) 2>/dev/null)
    set -a data (find /tmp $XDG_RUNTIME_DIR -maxdepth 1 \( -name 'lens.png' -o -name 'qs-ai-stt-*' -o -name 'shell-gemini*' -o -name 'lickintosh-startup-lock*' \) 2>/dev/null)
    set -l themes (basename -a (find $unpacked/icons_desktop -mindepth 1 -maxdepth 1 -type d 2>/dev/null) MacOS-Tahoe-Cursor)
    set -l present
    for p in $data $fonts_dst
        test -e $p; and set -a present $p
    end
    for t in $themes
        test -e $icons_dst/$t; and set -a present $icons_dst/$t
    end
    set -l hypr_src $src/assets/config/hypr
    set -l hypr_rel
    for f in (find $hypr_src -type f 2>/dev/null | sort)
        set -l rel (string replace -- "$hypr_src/" "" $f)
        test -e $hypr_dst/$rel; and set -a hypr_rel $rel
    end
    if test (count $present) -eq 0; and test (count $hypr_rel) -eq 0
        msg "    rien a desinstaller dans $qs_dst"
        return 0
    end
    msg "    sera retire :"
    for p in $present
        msg "      - $p"
    end
    msg "    les reglages systeme ecrits par setup.fish (GTK, Qt, fontconfig) seront aussi restaures, et la configuration Hyprland installee sera retiree (la derniere sauvegarde est restauree si elle existe)"
    msg "    tout est supprime definitivement : tes reglages du shell, le dock, les widgets, les notes et les caches"
    ask "    Continuer ?"; or begin
        msg "    annule"
        return 0
    end
    for f in (find $src/assets/wallpapers -maxdepth 1 -type f 2>/dev/null)
        rm -f $wallpapers_dst/(basename $f)
    end
    rmdir $wallpapers_dst 2>/dev/null
    pkill -f lickintosh-start >/dev/null 2>&1
    command -q qs; and qs -c $qs_name kill >/dev/null 2>&1
    pkill -f spotlight_clip_watch >/dev/null 2>&1
    for p in $present
        rm -rf $p
    end
    set -l xdg_rm (xdg_icons_dir)
    for t in $themes
        test -L $xdg_rm/$t; and rm -f $xdg_rm/$t
    end
    rmdir $qs_root 2>/dev/null
    if command -q hyprpm
        hpm_prepare
        yes | hpm remove lickintosh >/dev/null 2>&1
    end
    msg "    fichiers du shell retires"
    command -q fc-cache; and fc-cache -f
    for f in $hypr_rel
        if test $f = hyprland.lua
            if grep -q -- '-- lickintosh$' $hypr_dst/$f
                sed -i '/-- lickintosh$/d' $hypr_dst/$f
                msg "    $hypr_dst/$f : lignes Lickintosh retirees"
                continue
            end
            if test (count (baks_of $hypr_dst/$f)) -eq 0; and not cmp -s $hypr_src/$f $hypr_dst/$f
                msg "    conserve : $hypr_dst/$f"
                continue
            end
        end
        restore_or_remove $hypr_dst/$f
    end
    for d in (find $hypr_dst -mindepth 1 -type d -empty 2>/dev/null | sort -r)
        rmdir $d 2>/dev/null
    end
    rmdir $hypr_dst 2>/dev/null
    if command -q dconf
        set -l dk icon-theme color-scheme font-name document-font-name cursor-theme cursor-size
        set -l dv "'MacTahoe-dark'" "'prefer-dark'" "'SF Pro Text 10'" "'SF Pro Text 10'" "'MacOS-Tahoe-Cursor'" 24
        for i in (seq (count $dk))
            string match -q -- $dv[$i] (dconf read /org/gnome/desktop/interface/$dk[$i]); and dconf reset /org/gnome/desktop/interface/$dk[$i]
        end
        contains -- (dconf read /org/gnome/desktop/wm/preferences/button-layout) "'close,minimize,maximize:'" "':'"; and dconf reset /org/gnome/desktop/wm/preferences/button-layout
        msg "    reglages GTK (dconf) reinitialises"
    end
    for f in ~/.config/qt6ct/qt6ct.conf ~/.config/kdeglobals
        set -l baks (baks_of $f)
        if test (count $baks) -gt 0
            restore_or_remove $f
        else
            string match -q MacTahoe-dark -- (ini_get $f Appearance icon_theme); and ini_unset $f Appearance icon_theme
            string match -q MacTahoe-dark -- (ini_get $f Icons Theme); and ini_unset $f Icons Theme
            string match -q '*SF Pro Text*' -- (ini_get $f Fonts general); and ini_unset $f Fonts general
        end
    end
    set -l fcf ~/.config/fontconfig/fonts.conf
    set -l fcbaks (baks_of $fcf)
    if test (count $fcbaks) -gt 0; or grep -q "SF Pro Text" $fcf 2>/dev/null
        restore_or_remove $fcf
    end
    rmdir ~/.config/fontconfig 2>/dev/null
    say "Desinstallation terminee."
end

function json_list
    set -l out
    for i in $argv
        set -a out \"$i\"
    end
    set -l joined (string join , $out)
    echo "[$joined]"
end

function run_deps_plan
    set -l os_id (os_field /etc/os-release ID)
    set -l family (detect_family "$os_id" (os_field /etc/os-release ID_LIKE))
    set -l supported false
    contains -- $family arch debian fedora; and set supported true
    set -l have
    set -l repo
    set -l skipped
    for pair in $required_tools
        set -l parts (string split -m1 : $pair)
        set -l item $parts[2]
        if have_any (string split '|' $parts[1])
            set -a have $item
        else if test $supported = true
            set -l ok 1
            for p in (pkg_for $family $item)
                pkg_available $family $p; or set ok 0
            end
            if test $ok -eq 1
                set -a repo $item
            else
                set -a skipped "$item|not available in the repositories"
            end
        else
            set -a repo $item
        end
    end
    set -l qs_present false
    for c in qs quickshell
        command -q $c; and set qs_present true
    end
    if test $qs_present = true
        set -a have quickshell
    else
        set -a repo quickshell
    end
    echo "{\"family\":\"$family\",\"supported\":$supported,\"have\":"(json_list $have)",\"repo\":"(json_list $repo)",\"skipped\":"(json_list $skipped)"}"
end

if set -q _flag_deps_plan
    run_deps_plan
    exit 0
end

mkdir -p ~/.local/share/lickintosh
set -g repo_home ~/.config/lickintosh/repo
set -l repo_real (realpath $repo)
set -l home_real (realpath -m $repo_home)
test $dev_mode -eq 1; and set home_real $repo_real
if test "$repo_real" = "$home_real"
    set -g repo_active $repo_real
else
    set -g repo_active $home_real
    set -l branch (git -C $repo_real rev-parse --abbrev-ref HEAD 2>/dev/null)
    set -l origin (git -C $repo_real remote get-url origin 2>/dev/null)
    if test -d $repo_real/.git
        if not test -d $repo_home/.git
            rm -rf $repo_home
            mkdir -p (dirname $repo_home)
            git clone -q --no-hardlinks $repo_real $repo_home 2>/dev/null
            or begin
                msg "Depot : copie dans $repo_home impossible"
                set -g repo_active $repo_real
            end
        end
        if test -d $repo_home/.git; and test "$repo_active" = "$home_real"
            test -n "$origin"; and git -C $repo_home remote set-url origin $origin
            if test -z "$(git -C $repo_home status --porcelain 2>/dev/null)"
                git -C $repo_home fetch -q $repo_real $branch 2>/dev/null
                and git -C $repo_home checkout -q -B $branch FETCH_HEAD 2>/dev/null
                msg "Depot : $repo_home a jour (branche $branch)"
            else
                msg "Depot : $repo_home contient des modifications locales, conserve tel quel"
            end
        end
    else
        mkdir -p $repo_home
        cp -a $repo_real/. $repo_home/
        msg "Depot : copie (sans .git) dans $repo_home"
    end
end
mkdir -p ~/.local/share/$lk
echo $repo_active >~/.local/share/$lk/repo

set -l want_gui 0
if set -q _flag_gui
    set want_gui 1
else if test (count $orig_argv) -eq 0; and not set -q _flag_cli
    set want_gui 1
end
if test $want_gui -eq 1
    if command -q qs; and test -f $src/installer.qml; and set -q WAYLAND_DISPLAY
        set -lx LICKINTOSH_SETUP $repo/setup.fish
        exec qs -p $src/installer.qml >/dev/null 2>&1
    end
    msg "Installateur graphique indisponible (qs, installer.qml ou session Wayland manquant) : installation en terminal."
end

if set -q _flag_doctor
    run_doctor
    exit $status
end

if set -q _flag_uninstall
    run_uninstall
    exit $status
end

if set -q _flag_rollback
    set -l prev (shell_latest_backup)
    if test -z "$prev"
        msg "aucune sauvegarde du shell dans ~/.local/share/lickintosh/backups" >&2
        exit 1
    end
    msg "restauration de la sauvegarde $prev"
    shell_stop
    shell_restore_backup $prev
    shell_start_and_wait
    if test $launch_verdict = ok
        msg "    Quickshell lance et stable (8 s sans erreur ni plantage)"
        exit 0
    end
    msg "    la sauvegarde ne demarre pas non plus : lis "(shell_log_path) >&2
    shell_report_failure
    exit 1
end

if not test -f $src/shell.qml
    msg "src/shell.qml introuvable dans $repo : setup.fish doit rester a la racine du depot, a cote du dossier src." >&2
    exit 1
end

say "Prerequis"
set -l family unknown
set -l auto 0
set -l qs_bin

if set -q _flag_skip_deps
    msg "    ignores"
    for c in qs quickshell
        if command -q $c
            set qs_bin $c
            break
        end
    end
else
    set -l os_id (os_field /etc/os-release ID)
    set -l os_like (os_field /etc/os-release ID_LIKE)
    set family (detect_family "$os_id" "$os_like")
    contains -- $family arch debian fedora; and set auto 1
    msg "    distribution : $family"

        set -l req $required_tools
    set -l missing_req (missing_items $req)

    if test $auto -eq 1
        if test (count $missing_req) -gt 0
            msg "    outils requis manquants : $missing_req"
            if ask "    Les installer ?"
                refresh_index $family
                install_items $family $missing_req
            else
                set -a warnings "outils requis manquants : $missing_req"
            end
        end
    else
        test (count $missing_req) -gt 0; and set -a warnings "outils requis manquants : $missing_req"
    end


    for c in qs quickshell
        if command -q $c
            set qs_bin $c
            break
        end
    end
    set -l qs_ver
    set -l qs_ok 1
    if test -z "$qs_bin"
        set qs_ok 0
        msg "    Quickshell absent"
    else
        set qs_ver ($qs_bin --version 2>/dev/null | head -1 | string match -r '\d+\.\d+\.\d+')
        if test -n "$qs_ver"; and not version_ge $qs_ver 0.2.0
            set qs_ok 0
            msg "    Quickshell $qs_ver trop ancien : le shell demande 0.2.0 ou plus"
        end
    end
    if test $qs_ok -eq 0
        if test $auto -eq 1; and ask "    Installer ou mettre a jour quickshell ?"
            refresh_index $family
            install_quickshell $family "$os_id" "$os_like"
        else
            quickshell_hint $family
        end
        set qs_bin
        for c in qs quickshell
            if command -q $c
                set qs_bin $c
                break
            end
        end
        set qs_ver
        test -n "$qs_bin"; and set qs_ver ($qs_bin --version 2>/dev/null | head -1 | string match -r '\d+\.\d+\.\d+')
        if test -z "$qs_bin"; or begin; test -n "$qs_ver"; and not version_ge $qs_ver 0.2.0; end
            set -a blocking "quickshell 0.2 ou plus est requis"
        end
    end

    if test -n "$qs_bin"; and not contains -- "quickshell 0.2 ou plus est requis" $blocking
        msg "    Quickshell $qs_ver ok"
        if test "$qs_bin" != qs
            set -a warnings "la commande qs est absente (seulement $qs_bin)"
        end
        set -l mods QtQuick Quickshell QtQuick.Layouts QtQuick.Controls QtQuick.VectorImage QtQuick.Effects QtQuick.Window QtQuick.Shapes QtGraphs Qt.labs.folderlistmodel Quickshell.Io Quickshell.Wayland Quickshell.Hyprland Quickshell.Widgets Quickshell.Services.UPower Quickshell.Bluetooth Quickshell.Services.Pipewire Quickshell.Services.Notifications Quickshell.Services.SystemTray Quickshell.Services.Pam Quickshell.Services.Mpris
        set -l missing_mods (qml_missing $qs_bin $mods)
        if test (count $missing_mods) -gt 0
            msg "    modules QML manquants : $missing_mods"
            set -l items
            set -l builtin
            for m in $missing_mods
                set -l it (module_item $m)
                if test $it = quickshell
                    set -a builtin $m
                else
                    contains -- $it $items; or set -a items $it
                end
            end
            test (count $builtin) -gt 0; and set -a blocking "ton Quickshell est compile sans : $builtin"
            if test (count $items) -gt 0
                if test $auto -eq 1; and ask "    Installer les paquets Qt correspondants ?"
                    refresh_index $family
                    install_items $family $items
                else
                    msg "    paquets manquants : "(for i in $items; pkg_for $family $i; end)
                end
                set -l still
                for m in (qml_missing $qs_bin $mods)
                    contains -- $m $builtin; or set -a still $m
                end
                if test (count $still) -gt 0
                    set -a blocking "modules QML toujours manquants : $still (Qt 6.8 ou plus est necessaire pour QtGraphs et VectorImage)"
                end
            end
        else
            msg "    modules QML : tous presents"
        end
    end

    if test -d /run/systemd/system; and command -q systemctl
        if test $family != nixos
            set -l sys_off
            for u in NetworkManager bluetooth upower power-profiles-daemon
                systemctl cat $u.service >/dev/null 2>&1; or continue
                systemctl is-active --quiet $u.service; or set -a sys_off $u.service
            end
            if test (count $sys_off) -gt 0
                msg "    services systeme inactifs : $sys_off"
                if ask "    Les activer maintenant ?"
                    as_root systemctl enable --now $sys_off
                else
                    set -a warnings "services inactifs : $sys_off"
                end
            end
            set -l usr_off
            for u in pipewire.socket wireplumber.service
                systemctl --user cat $u >/dev/null 2>&1; or continue
                systemctl --user is-active --quiet $u; or set -a usr_off $u
            end
            if test (count $usr_off) -gt 0
                msg "    services utilisateur inactifs : $usr_off"
                if ask "    Les activer maintenant ?"
                    systemctl --user enable --now $usr_off
                else
                    set -a warnings "services utilisateur inactifs : $usr_off"
                end
            end
        end
    end

    set -l hv
    command -q Hyprland; and set hv (Hyprland --version 2>/dev/null | head -1 | string match -r '\d+\.\d+\.\d+')
    if test -z "$hv"
        if command -q Hyprland
            msg "    version de Hyprland illisible"
        else
            set -a warnings "Hyprland est introuvable (la config hyprlua demande 0.57 ou plus)"
        end
    else if version_ge $hv 0.57.0
        msg "    Hyprland $hv ok"
    else
        set -a warnings "Hyprland $hv : la config hyprlua (Lua) demande 0.57 ou plus"
    end
end

if set -q _flag_deps_only
    for b in $blocking
        msg "    manque : $b"
    end
    for w in $warnings
        msg "    a regarder : $w"
    end
    say "Prerequis termines."
    test (count $blocking) -eq 0; and exit 0; or exit 1
end

say "Decompression des polices, icones et curseurs"
if not unpack_assets
    msg "    echec de la decompression des archives de assets/archives" >&2
    exit 1
end

say "Polices"
set -l fonts (find $unpacked/fonts -type f \( -iname '*.otf' -o -iname '*.ttf' \) 2>/dev/null | sort)
if test (count $fonts) -eq 0
    msg "    aucune police dans les archives, etape ignoree"
else
    set -l conflicts
    for f in $fonts
        test -e $fonts_dst/(basename $f); and set -a conflicts (basename $f)
    end
    set -l overwrite 0
    if test (count $conflicts) -gt 0
        msg "    "(count $conflicts)" police(s) existent deja dans $fonts_dst"
        if set -q _flag_reinstall
            set overwrite 1
        else
            ask "    Ecraser les polices existantes ?"; and set overwrite 1
        end
    end
    mkdir -p $fonts_dst
    set -l installed 0
    for f in $fonts
        set -l name (basename $f)
        if test -e $fonts_dst/$name
            test $overwrite -eq 0; and continue
            cmp -s $f $fonts_dst/$name; and continue
        end
        if cp $f $fonts_dst/.$name.tmp; and mv -f $fonts_dst/.$name.tmp $fonts_dst/$name
            set installed (math $installed + 1)
        end
    end
    msg "    $installed police(s) installee(s), "(math (count $fonts) - $installed)" ignoree(s)"
    if test $installed -gt 0
        command -q fc-cache; and fc-cache -f $fonts_dst
    end
end

say "Fonds d'ecran"
set -l wps (find $src/assets/wallpapers -maxdepth 1 -type f 2>/dev/null | sort)
if test (count $wps) -eq 0
    msg "    aucun fond dans assets/wallpapers, etape ignoree"
else
    mkdir -p $wallpapers_dst
    set -l wp_new 0
    for f in $wps
        set -l name (basename $f)
        test -e $wallpapers_dst/$name; and continue
        cp $f $wallpapers_dst/$name; and set wp_new (math $wp_new + 1)
    end
    msg "    $wp_new fond(s) copie(s) dans $wallpapers_dst"
end

say "Icones"
set -l themes (find $unpacked/icons_desktop -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort)
if test (count $themes) -eq 0
    msg "    aucun theme dans les archives, etape ignoree"
else
    mkdir -p $icons_dst
    for t in $themes
        set -l name (basename $t)
        if same_tree $t $icons_dst/$name
            msg "    $name deja a jour"
            continue
        end
        if test -e $icons_dst/$name; or test -L $icons_dst/$name
            if set -q _flag_reinstall; or ask "    $icons_dst/$name existe deja. Le remplacer ?"
            else
                msg "    $name conserve"
                continue
            end
        end
        replace_tree $t $icons_dst/$name; and msg "    $name installe"
        command -q gtk-update-icon-cache; and gtk-update-icon-cache -f -q $icons_dst/$name 2>/dev/null
    end
end

say "Curseur"
set -l cursor_src $unpacked/MacOS-Tahoe-Cursor
test -d $cursor_src/MacOS-Tahoe-Cursor/cursors; and set cursor_src $cursor_src/MacOS-Tahoe-Cursor
if not test -d $cursor_src
    msg "    curseur absent des archives, etape ignoree"
else
    test -d $cursor_src/cursors; or msg "    attention : $cursor_src ne contient pas de dossier cursors"
    set -l cursor_install 1
    if same_tree $cursor_src $icons_dst/MacOS-Tahoe-Cursor
        set cursor_install 0
        msg "    MacOS-Tahoe-Cursor deja a jour"
    else if test -e $icons_dst/MacOS-Tahoe-Cursor; or test -L $icons_dst/MacOS-Tahoe-Cursor
        if not test -d $icons_dst/MacOS-Tahoe-Cursor/cursors
            msg "    $icons_dst/MacOS-Tahoe-Cursor est incomplet (pas de dossier cursors), remplace"
        else if set -q _flag_reinstall; or ask "    $icons_dst/MacOS-Tahoe-Cursor existe deja. Le remplacer ?"
        else
            set cursor_install 0
            msg "    MacOS-Tahoe-Cursor conserve"
        end
    end
    if test $cursor_install -eq 1
        mkdir -p $icons_dst
        replace_tree $cursor_src $icons_dst/MacOS-Tahoe-Cursor; and msg "    MacOS-Tahoe-Cursor installe"
    end
end

say "Shell Quickshell ($qs_dst)"
set -l present
for e in $managed assets
    test -e $qs_dst/$e; and set -a present $e
end

set -l do_shell 1
set -l same_dir 0
test -e $qs_dst; and test (realpath $src) = (realpath $qs_dst); and set same_dir 1
if test $same_dir -eq 1
    set do_shell 0
    if set -q _flag_reinstall
        set shell_replaced 1
        msg "    le depot est le dossier du shell : rien a copier, le shell sera relance"
    else
        msg "    le depot est deja le dossier du shell : copie ignoree"
    end
else if test (count $present) -gt 0
    msg "    deja present : $present"
        if set -q _flag_reinstall; or ask "    Remplacer le code du shell ? Une sauvegarde est faite avant."
        set -l backup ~/.local/share/lickintosh/backups/shell-(date +%Y%m%d-%H%M%S)
        mkdir -p $backup
        set -g shell_backup_dir $backup
        for e in $present
            cp -a $qs_dst/$e $backup/$e
            rm -rf $qs_dst/$e
        end
        msg "    sauvegarde : $backup"
    else
        set do_shell 0
        msg "    shell conserve tel quel"
    end
end

if test $do_shell -eq 1
    mkdir -p $qs_dst
    for e in $managed
        test -e $src/$e; and cp -r $src/$e $qs_dst/$e
    end
    mkdir -p $qs_dst/assets
    for d in $src/assets/*
        test -d $d; or continue
        contains -- (basename $d) $setup_only_assets; and continue
        rm -rf $qs_dst/assets/(basename $d)
        cp -r $d $qs_dst/assets/(basename $d)
    end
    for f in $src/assets/*
        test -f $f; and cp -f $f $qs_dst/assets/
    end
    rm -rf $qs_dst/plugin
    msg "    shell copie dans $qs_dst (le depot complet est dans $repo_active)"
    set shell_replaced 1

    set -l legacy
    for e in $managed assets
        test -e $qs_root/$e; and set -a legacy $e
    end
    if test -f $qs_root/shell.qml; and test -f $qs_root/tools/lickintosh-start; and test (count $legacy) -gt 0
        set -l lbackup ~/.local/share/lickintosh/backups/legacy-(date +%Y%m%d-%H%M%S)
        mkdir -p $lbackup
        for e in $legacy
            cp -a $qs_root/$e $lbackup/$e
            rm -rf $qs_root/$e
        end
        msg "    ancienne installation a la racine de $qs_root deplacee vers $qs_dst (sauvegarde : $lbackup)"
        msg "    les autres dossiers de $qs_root sont intacts et qs -c <nom> les retrouve"
    end
    qs_running; and msg "    Quickshell tourne deja : il sera relance a la fin de l'installation"
end

say "Configuration Hyprland ($hypr_dst)"
set -l hypr_src $src/assets/config/hypr
set -l hypr_files (find $hypr_src -type f 2>/dev/null | sort)
if set -q _flag_no_hypr
    msg "    configuration Hyprland conservee (--no-hypr)"
    set -l user_cfg $hypr_dst/hyprland.lua
    if test $dev_mode -eq 1
    else if not test -f $user_cfg
        set -a warnings "plugins : $user_cfg absent (configuration non Lua ?), ils ne seront pas charges automatiquement"
    else
        mkdir -p $hypr_dst/hyprlua
        for name in plugins bars
            set -l dst $hypr_dst/hyprlua/$name.lua
            if not cmp -s $hypr_src/hyprlua/$name.lua $dst
                backup $dst
                cp -f $hypr_src/hyprlua/$name.lua $dst
            end
            if not grep -qE "^[^-]*require.*hyprlua[./]$name" $user_cfg
                backup $user_cfg
                printf '\nrequire("hyprlua/%s") -- lickintosh\n' $name >>$user_cfg
                msg "    $user_cfg : chargement de hyprlua/$name.lua ajoute"
            end
        end
        sed -i '/require("hyprlua\/extras") -- lickintosh/d' $user_cfg
        cp -f $hypr_src/hyprlua/app-buttons.sh $hypr_dst/hyprlua/app-buttons.sh
        cp -f $hypr_src/hyprlua/close-window.sh $hypr_dst/hyprlua/close-window.sh
    end
else if test (count $hypr_files) -eq 0
    msg "    assets/config/hypr est absent, etape ignoree"
else
    set -l hypr_copied 0
    for f in $hypr_files
        set -l rel (string replace -- "$hypr_src/" "" $f)
        set -l dst $hypr_dst/$rel
        test -f $dst; and cmp -s $f $dst; and continue
        backup $dst
        mkdir -p (dirname $dst)
        cp -f $f $dst; and set hypr_copied (math $hypr_copied + 1)
    end
    msg "    $hypr_copied fichier(s) installe(s)"
    if test $dev_mode -eq 1
        for f in $hypr_dst/hyprlua/programs.lua
            sed -i -e 's|sh ~/.config/quickshell/lickintosh/|LICKINTOSH_NAME=lickintosh-dev sh ~/.config/quickshell/lickintosh-dev/|' $f
        end
        printf '%s\n' '-- version de test : le plugin est charge par lickintosh-dev' >$hypr_dst/hyprlua/plugins.lua
        msg "    chemins adaptes a la version de test"
    end
end

say "Plugin Hyprland (scene du compositeur pour le verre)"
set -g plugin_changed 0
set -l plug_root ~/.local/share/$lk
set -l plug_so $plug_root/plugins/lickintosh_capture.so
set -l plug_qml ~/.local/lib/$lk/qml
function plugin_missing
    for tool in cmake ninja pkg-config
        command -q $tool; or echo $tool
    end
    command -q g++; or command -q c++; or command -q clang++; or echo g++
    if command -q pkg-config
        for mod in hyprland pixman-1 libdrm libinput libudev xkbcommon wayland-server wayland-client egl glesv2 gbm Qt6Qml Qt6Quick
            pkg-config --exists $mod; or echo $mod
        end
        test -e /usr/include/glslang/Include/glslang_c_interface.h; or test -e /usr/local/include/glslang/Include/glslang_c_interface.h; or echo glslang
        set -l has_lua 0
        for mod in lua5.5 lua-5.5 lua5.4 lua-5.4 lua
            pkg-config --exists $mod; and set has_lua 1
        end
        test $has_lua -eq 1; or echo lua
    end
end

if test "$family" = unknown
    set family (detect_family (os_field /etc/os-release ID) (os_field /etc/os-release ID_LIKE))
end
if test $dev_mode -eq 0
    set -l old_pid (pidof Hyprland | string split ' ')[1]
    if test -n "$old_pid"
        for old in (cat /proc/$old_pid/maps 2>/dev/null | string match -r '/\S*lickintosh_blur\S*\.so' | sort -u)
            hyprctl plugin unload $old >/dev/null 2>&1
        end
    end
    command -q hyprpm; and hyprpm disable lickintosh_blur >/dev/null 2>&1
    find $plug_root/plugins $plug_root/live -maxdepth 1 -name 'lickintosh_blur*.so' -delete 2>/dev/null
    find ~/.local/lib ~/.local/share/lickintosh -type d -path '*Lickintosh/Blur' -prune -exec rm -rf '{}' + 2>/dev/null
end

set -l plug_missing (plugin_missing)
if test (count $plug_missing) -gt 0; and test -f $repo/plugin/capture/CMakeLists.txt; and contains -- $family arch debian fedora
    msg "    prerequis de compilation manquants : $plug_missing"
    refresh_index $family
    install_items $family plugin_build
    set plug_missing (plugin_missing)
end
if not test -f $repo/plugin/capture/CMakeLists.txt; or not test -f $repo/plugin/capture/qml/CMakeLists.txt
    msg "    $repo/plugin est absent, etape ignoree"
else if test (count $plug_missing) -gt 0
    msg "    prerequis manquants : $plug_missing"
    msg "    etape ignoree : le verre utilise la capture classique (le plugin se compile avec les en-tetes de Hyprland, par ex. le paquet hyprland et ses dependances de developpement)"
    if test -f $plug_so
        msg "    un plugin deja installe est conserve : $plug_so"
    else
        set -a warnings "plugin du verre absent (prerequis manquants : $plug_missing)"
    end
else
    msg "    hyprpm compile et installe le plugin (en-tetes de ta version de Hyprland), puis le module QML Lickintosh.Capture est compile ici"
    msg "    a refaire apres une mise a jour de Hyprland : le plugin est lie a sa version"
    set -l plug_ok 0
    set -l hpm_ok 0
    hpm_source
    rm -f $plug_root/hyprpm-managed
    set -l use_hpm 1
    if set -q _flag_plugin_local; or test $dev_mode -eq 1
        set use_hpm 0
    else if not set -q _flag_plugin_hyprpm; and not set -q assume_yes
        ask_strict "    Compiler le plugin avec hyprpm (recompilation automatique apres une mise a jour de Hyprland) ? Non : compilation locale"; or set use_hpm 0
    end
    if test $use_hpm -eq 0
        msg "    compilation locale choisie (sans hyprpm)"
    end
    if test $use_hpm -eq 1; and test -n "$hpm_url"; and test -n "$hpm_branch"
        msg "    hyprpm : enregistrement du plugin sur la branche $hpm_branch (recompilation automatique apres une mise a jour de Hyprland)"
        if command -q hyprpm
            msg "    hyprpm present : "(command -s hyprpm)
        else
            msg "    hyprpm absent : installation"
        end
        if contains -- $family arch debian fedora
            install_items $family hyprpm_build
        end
        if command -q hyprpm
            hpm_prepare
            yes | hpm remove lickintosh >/dev/null 2>&1
            run_logged "hyprpm update" timeout 1800 env PATH=$hpm_path sh -c 'yes | hyprpm -v update'
            set -l hpm_up $status
            set -l hpm_add 1
            if test $hpm_up -eq 0
                run_logged "hyprpm add" timeout 900 env PATH=$hpm_path GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new" sh -c 'yes | hyprpm -v add "$0" "$1"' $hpm_url $hpm_branch
                set hpm_add $status
            end
            if test $hpm_up -eq 0; and test $hpm_add -eq 0; and hpm enable lickintosh_capture >/dev/null 2>&1; and hpm list 2>/dev/null | string match -q '*lickintosh_capture*'
                set hpm_ok 1
            end
        end
    end
    if test $hpm_ok -eq 1
        touch $plug_root/hyprpm-managed
        rm -f $plug_so
        msg "    plugin gere par hyprpm : il est recharge a chaque demarrage de Hyprland"
        run_logged "module QML (cmake)" env LICKINTOSH_REPO=$repo_active sh $src/tools/lickintosh-plugin rebuild --qml-only
        test $status -eq 0; and set plug_ok 1
    else if set -q _flag_plugin_hyprpm
        msg "    hyprpm en echec et --plugin-hyprpm demande : pas de compilation locale"
        set -a warnings "plugin du verre : hyprpm en echec (voir ~/.local/state/lickintosh/hyprpm-update.log)"
    else
        test $use_hpm -eq 1; and msg "    hyprpm indisponible ou en echec : compilation locale du plugin"
        set -l load_opt
        test $dev_mode -eq 1; and set load_opt --no-load
        run_logged "plugin (cmake)" env LICKINTOSH_REPO=$repo_active sh $src/tools/lickintosh-plugin rebuild --no-restart $load_opt
        test $status -eq 0; and set plug_ok 1
    end
    if test $plug_ok -eq 1
        set plugin_changed 1
        msg "    le plugin est charge a chaque lancement du shell (lickintosh-start)"
    else
        msg "    echec de la compilation : le verre utilisera la capture classique"
        set -a warnings "plugin du verre : compilation echouee (relance setup.fish apres avoir installe les dependances de developpement de Hyprland)"
    end
end

if test -e ~/.local/bin/lickintosh-finder
    rm -f ~/.local/bin/lickintosh-finder ~/.local/share/applications/lickintosh-finder.desktop
    rm -rf ~/.cache/lickintosh/finder
    test -f ~/.config/lickintosh/dock/dock-state.json; and sed -i 's/"lickintosh-finder"/"dolphin"/g' ~/.config/lickintosh/dock/dock-state.json
end

say "Barres de titre"
if test $dev_mode -eq 1
    msg "    version de test : barres de la version stable inchangees"
else
    if contains -- $family arch debian fedora
        install_items $family hyprpm_build
    end
    if not command -q hyprpm
        set -a warnings "barres de titre : hyprpm introuvable"
    else
        hpm_prepare
        run_logged "hyprpm update" timeout 1800 env PATH=$hpm_path sh -c 'yes | hyprpm -v update'
        if not hpm list 2>/dev/null | string match -q '*lickintosh_bars*'
            hpm_source
            if not git -C $repo_active cat-file -e $hpm_branch:plugin/bars 2>/dev/null
                set hpm_branch (git -C $repo_active rev-parse --abbrev-ref HEAD 2>/dev/null)
            end
            if git -C $repo_active cat-file -e $hpm_branch:plugin/bars 2>/dev/null
                yes | hpm remove lickintosh >/dev/null 2>&1
                run_logged "hyprpm add" timeout 900 env PATH=$hpm_path GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new" sh -c 'yes | hyprpm -v add "$0" "$1"' $hpm_url $hpm_branch
                hpm enable lickintosh_capture >/dev/null 2>&1
            else
                set -a warnings "barres de titre : plugin/bars absent de la branche $hpm_branch"
            end
        end
        hpm disable hyprbars >/dev/null 2>&1
        if hpm enable lickintosh_bars >/dev/null 2>&1
            hyprctl plugin unload /var/cache/hyprpm/(id -un)/lickintosh/lickintosh_bars.so >/dev/null 2>&1
            hpm reload -n >/dev/null 2>&1
            msg "    barres de titre actives"
        else
            set -a warnings "barres de titre : installation echouee (hyprpm)"
        end
    end
end

say "Mission Control (hymission)"
if test $dev_mode -eq 1
    msg "    version de test : hymission de la version stable inchange"
else
    if contains -- $family arch debian fedora
        install_items $family hymission_build
    end
    if run_logged "hymission (cmake)" sh $src/tools/lickintosh-hymission build
        msg "    Mission Control, Spaces et Stage Manager installes, actifs au prochain lancement de Hyprland"
    else
        set -a warnings "Mission Control : compilation de hymission impossible (relance setup.fish apres avoir installe les dependances)"
    end
end

say "Placement des fenetres (hyprsnapedge)"
if test $dev_mode -eq 1
    msg "    version de test : hyprsnapedge de la version stable inchange"
else if run_logged "hyprsnapedge (make)" sh $src/tools/lickintosh-snapedge build
    msg "    apercu de placement installe : glisse une fenetre flottante vers un bord"
else
    set -a warnings "Placement des fenetres : compilation de hyprsnapedge impossible (relance setup.fish apres avoir installe les dependances)"
end

say "Module presse-papiers natif (Lickintosh.Clipboard)"
if not test -f $src/modules/clipboard/CMakeLists.txt
    msg "    module presse-papiers absent, etape ignoree"
else if not command -q cmake; or not command -q ninja; or not command -q wayland-scanner; or not pkg-config --exists wayland-client Qt6Qml
    msg "    prerequis manquants pour le presse-papiers natif, etape ignoree"
else
    set -l clip_build ~/.local/share/lickintosh/build/clipboard
    rm -rf $clip_build
    if run_logged "presse-papiers (cmake)" sh -c 'cmake -S "$1" -B "$2" -G Ninja -DCMAKE_BUILD_TYPE=Release -DLICKINTOSH_QML_INSTALL_DIR="$3" && cmake --build "$2" && cmake --install "$2"' sh $src/modules/clipboard $clip_build $plug_qml
        msg "    module QML installe dans $plug_qml/Lickintosh/Clipboard"
    else
        msg "    echec de la compilation du presse-papiers natif (wl-copy reste utilise)"
    end
end

say "Outils (texte a l'ecran, calendrier)"
if test $dev_mode -eq 0; and contains -- $family arch debian fedora
    if ask "    Installer la lecture de texte a l'ecran et le calendrier (tesseract, khal) ?"
        refresh_index $family
        install_items $family ocr khal
    end
    if not set -q assume_yes
        if ask "    Installer les apps compagnons (LocalSend, scrcpy, KeePassXC, ecrans sans fil, controle parental) ?"
            refresh_index $family
            for app in localsend scrcpy keepassxc gnome-network-displays malcontent
                install_items $family $app
            end
        end
    end
end
if command -q khal; and not test -e ~/.config/khal/config
    mkdir -p ~/.config/khal ~/.local/share/calendars/lickintosh
    printf '%s\n' '# lickintosh' '[calendars]' '[[lickintosh]]' 'path = ~/.local/share/calendars/lickintosh' 'type = calendar' >~/.config/khal/config
    msg "    calendrier local cree"
end

say "Icones teintees (couleur d'accentuation)"
set -l tint_dir ~/.local/share/$lk/tinted
if not test -f $unpacked/tinted/SOURCE
    msg "    icones teintees absentes des archives, etape ignoree"
else if cmp -s $unpacked/tinted/SOURCE $tint_dir/SOURCE
    msg "    icones teintees deja installees"
else
    rm -rf $tint_dir
    mkdir -p (dirname $tint_dir)
    cp -a $unpacked/tinted $tint_dir
    msg "    icones teintees installees : active-les dans Reglages, Apparence"
end

say "Fastfetch Lickintosh"
set -l ff_dir ~/.config/fastfetch
set -l ff_src $src/assets/config/fastfetch
mkdir -p $ff_dir
cp -f $ff_src/lickintosh-logo.txt $ff_dir/lickintosh-logo.txt
if not test -e $ff_dir/config.jsonc; or grep -q lickintosh-logo $ff_dir/config.jsonc
    cp -f $ff_src/config.jsonc $ff_dir/config.jsonc
    msg "    fastfetch configure"
else if ask "    Remplacer ta configuration fastfetch ? (sauvegarde faite avant)"
    cp -a $ff_dir/config.jsonc $ff_dir/config.jsonc.before-lickintosh
    cp --remove-destination $ff_src/config.jsonc $ff_dir/config.jsonc
    msg "    fastfetch configure"
else
    msg "    configuration fastfetch conservee"
end

say "Applications GTK (dconf)"
if not command -q dconf
    msg "    dconf est introuvable, etape ignoree"
else
    set -l dconf_keys /org/gnome/desktop/interface/icon-theme /org/gnome/desktop/interface/color-scheme /org/gnome/desktop/interface/font-name /org/gnome/desktop/interface/document-font-name /org/gnome/desktop/wm/preferences/button-layout /org/gnome/desktop/interface/cursor-theme /org/gnome/desktop/interface/cursor-size
    set -l dconf_vals "'MacTahoe-dark'" "'prefer-dark'" "'SF Pro Text 10'" "'SF Pro Text 10'" "'close,minimize,maximize:'" "'MacOS-Tahoe-Cursor'" 24
    set -l pending
    for i in (seq (count $dconf_keys))
        set -l cur (dconf read $dconf_keys[$i])
        if test "$cur" != "$dconf_vals[$i]"
            set -a pending $i
            msg "    $dconf_keys[$i] : "(test -n "$cur"; and echo $cur; or echo "(non defini)")" -> $dconf_vals[$i]"
        end
    end
    if test (count $pending) -eq 0
        msg "    deja a jour"
    else if ask "    Appliquer ?"
        for i in $pending
            dconf write $dconf_keys[$i] $dconf_vals[$i]
        end
        msg "    applique"
    else
        msg "    non modifie"
    end
end

say "Applications Qt (qt6ct, kdeglobals)"
command -q qt6ct; or msg "    qt6ct n'est pas installe"
set -l qt_files ~/.config/qt6ct/qt6ct.conf ~/.config/qt6ct/qt6ct.conf ~/.config/kdeglobals
set -l qt_sections Appearance Fonts Icons
set -l qt_keys icon_theme general Theme
set -l qt_values MacTahoe-dark '"SF Pro Text,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"' MacTahoe-dark
set -l qt_pending
for i in (seq (count $qt_files))
    set -l cur (ini_get $qt_files[$i] $qt_sections[$i] $qt_keys[$i])
    if test "$cur" != "$qt_values[$i]"
        set -a qt_pending $i
        msg "    $qt_files[$i] [$qt_sections[$i]] $qt_keys[$i] : '$cur' -> '$qt_values[$i]'"
    end
end
if test (count $qt_pending) -eq 0
    msg "    deja a jour"
else if ask "    Appliquer ?"
    set -l saved
    for i in $qt_pending
        set -l f $qt_files[$i]
        if not contains -- $f $saved
            backup $f
            set -a saved $f
        end
        ini_set $f $qt_sections[$i] $qt_keys[$i] $qt_values[$i]
    end
    sh $src/tools/lickintosh-colors dark; and msg "    palette de couleurs KDE appliquee"
    msg "    applique"
else
    msg "    non modifie"
end

say "Icones : dossier XDG (KDE)"
for xdg_name in (basename -a (find $unpacked/icons_desktop -mindepth 1 -maxdepth 1 -type d 2>/dev/null) MacOS-Tahoe-Cursor)
    link_xdg_icon $xdg_name
end

say "Applications GTK (settings.ini)"
set -l gtk_pending
for gtk_file in ~/.config/gtk-3.0/settings.ini ~/.config/gtk-4.0/settings.ini
    for kv in gtk-icon-theme-name=MacTahoe-dark gtk-cursor-theme-name=MacOS-Tahoe-Cursor gtk-cursor-theme-size=24 gtk-application-prefer-dark-theme=1
        set -l kvp (string split -m 1 = -- $kv)
        set -l cur (ini_get $gtk_file Settings $kvp[1])
        if test "$cur" != "$kvp[2]"
            set -a gtk_pending "$gtk_file|$kvp[1]|$kvp[2]"
            msg "    $gtk_file [Settings] $kvp[1] : '$cur' -> '$kvp[2]'"
        end
    end
end
if test (count $gtk_pending) -eq 0
    msg "    deja a jour"
else if ask "    Appliquer ?"
    set -l gtk_saved
    for entry in $gtk_pending
        set -l gp (string split '|' -- $entry)
        if not contains -- $gp[1] $gtk_saved
            backup $gp[1]
            set -a gtk_saved $gp[1]
        end
        ini_set $gp[1] Settings $gp[2] $gp[3]
    end
    msg "    applique"
else
    msg "    non modifie"
end

say "Curseur par defaut (X11, Xwayland)"
set -l cursor_index ~/.icons/default/index.theme
if not test -d $icons_dst/MacOS-Tahoe-Cursor
    msg "    curseur MacOS-Tahoe-Cursor absent, etape ignoree"
else if test -f $cursor_index
    msg "    $cursor_index existe deja, conserve"
else
    mkdir -p (dirname $cursor_index)
    printf '[Icon Theme]\nName=Default\nInherits=MacOS-Tahoe-Cursor\n' > $cursor_index
    msg "    fichier cree : $cursor_index"
end

say "Polices par defaut (fontconfig)"
set -l fc_file ~/.config/fontconfig/fonts.conf
set -l fc_tmp (mktemp)
printf '%s\n' '<?xml version="1.0"?>' '<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">' '<fontconfig>' '  <alias binding="same"><family>sans-serif</family><prefer><family>SF Pro Text</family></prefer></alias>' '  <alias binding="same"><family>system-ui</family><prefer><family>SF Pro Text</family></prefer></alias>' '</fontconfig>' > $fc_tmp
if test -f $fc_file; and cmp -s $fc_file $fc_tmp
    msg "    deja a jour"
else
    if test -f $fc_file
        msg "    $fc_file existe et differe :"
        diff -u $fc_file $fc_tmp | sed 's/^/        /'
    else
        msg "    $fc_file sera cree : sans-serif et system-ui pointent sur SF Pro Text"
    end
    if ask "    Appliquer ?"
        backup $fc_file
        mkdir -p (dirname $fc_file)
        cat $fc_tmp > $fc_file
        command -q fc-cache; and fc-cache -f
        msg "    applique"
    else
        msg "    non modifie"
    end
end
rm -f $fc_tmp

say "Termine."

if test (count $warnings) -gt 0
    msg "    a regarder :"
    for w in $warnings
        msg "      - $w"
    end
end

say "Rechargement de Hyprland"
if test $dev_mode -eq 1
    msg "    version de test : la bascule se fait au lancement (lickintosh-dev start)"
else if set -q _flag_no_hypr
    msg "    ignore (--no-hypr)"
else if test -z "$HYPRLAND_INSTANCE_SIGNATURE"; or not command -q hyprctl
    msg "    pas dans une session Hyprland, ignore"
else
    if hyprctl reload >/dev/null 2>&1
        msg "    configuration Hyprland rechargee"
    else
        msg "    hyprctl reload a echoue : relance Hyprland ou lance hyprctl reload" >&2
    end
end

say "Lancement du shell"
if set -q _flag_no_launch
    msg "    ignore"
else if test -z "$qs_bin"
    msg "    quickshell est introuvable : shell non lance"
else if test (count $blocking) -gt 0
    msg "    shell non lance, il manque :"
    for b in $blocking
        msg "      - $b"
    end
else if test -z "$HYPRLAND_INSTANCE_SIGNATURE"
    msg "    pas dans une session Hyprland : lance $qs_bin -c $qs_name -d -n"
else
    set -l running 0
    qs_running; and set running 1
    if test $running -eq 1
        $qs_bin -c $qs_name kill >/dev/null 2>&1
        for n in 1 2 3 4 5 6
            qs_running; or break
            sleep 0.5
        end
        qs_running; and pkill -u (id -u) -f -- (qs_pattern)
        sleep 0.5
    end
    shell_start_and_wait
    if test $launch_verdict = ok
        msg "    Quickshell lance et stable (8 s sans erreur ni plantage)"
    else if test $launch_verdict = failed
        msg "    Quickshell n'a pas demarre : la configuration ne se charge pas ou le shell plante" >&2
        shell_report_failure
        if test -n "$shell_backup_dir"; and test -d "$shell_backup_dir"
            msg "    retour automatique a la version precedente du shell ($shell_backup_dir)" >&2
            shell_stop
            shell_restore_backup $shell_backup_dir
            shell_start_and_wait
            if test $launch_verdict = ok
                msg "    la version precedente tourne : la nouvelle version du shell est a corriger (journal : "(shell_log_path)")"
                set -a warnings "la nouvelle version du shell ne demarre pas : version precedente restauree"
            else
                msg "    la version precedente ne demarre pas non plus : lis "(shell_log_path) >&2
                set -a warnings "aucune version du shell ne demarre (voir "(shell_log_path)")"
            end
        else
            msg "    pas de sauvegarde a restaurer : pour revenir a une version stable, git -C $repo checkout main puis relance setup.fish --reinstall" >&2
            set -a warnings "Quickshell n'a pas demarre (voir "(shell_log_path)")"
        end
    else
        msg "    Quickshell n'est pas stable apres 24 s : le lancement n'est pas confirme, lis "(shell_log_path) >&2
        set -a warnings "lancement de Quickshell non confirme (voir "(shell_log_path)")"
    end
end

if set -q _flag_agent
    say "Debug agent"
    msg "    depot : $repo (branche "(git -C $repo rev-parse --abbrev-ref HEAD 2>/dev/null)", commit "(git -C $repo rev-parse --short HEAD 2>/dev/null)")"
    msg "    shell : $qs_dst"
    test -n "$shell_backup_dir"; and msg "    sauvegarde : $shell_backup_dir"
    msg "    journal : "(shell_log_path)" (verdict : $launch_verdict)"
    if test -f (shell_log_path)
        msg "    dernier lancement (shell.log) :"
        for l in (shell_log_last_session | tail -n 25)
            msg "      $l"
        end
    end
    if test -n "$HYPRLAND_INSTANCE_SIGNATURE"; and command -q hyprctl
        msg "    plugins Hyprland :"
        for l in (hyprctl plugin list 2>/dev/null | grep -E 'Plugin |no plugins')
            msg "      $l"
        end
    end
    run_doctor
end
