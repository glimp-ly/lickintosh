import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import Quickshell.Services.Notifications
import qs.services
import qs.ui.topbar.statusarea
import qs.ui.topbar.statusarea.ai
import qs.ui.topbar.statusarea.battery
import qs.ui.topbar.statusarea.volume
import qs.ui.topbar.statusarea.display
import qs.ui.topbar.statusarea.controlcenter.panels
import qs.ui.topbar.statusarea.notifcenter
import qs.ui.topbar
import qs.ui.topbar.notch
import qs.ui.topbar.statusarea.controlcenter
import qs.ui.topbar.menubar.applemenu
import qs.ui.dock
import qs.components.glass
import qs.ui.screenshot
import qs.ui.osk
import qs.ui.topbar.statusarea.spotlight
import qs.ui.osd
import qs.ui.switcher
import qs.ui.lockscreen
import qs.ui.desktop
import qs.ui.widgets
import qs.ui.hotcorners
import qs.ui.tools
import qs.ui.snap

ShellRoot {
    id: appRoot
    property bool ccOpened:          false
    property bool appleMenuOpened:   false
    property bool aboutOpened:       false
    property bool spotlightOpened:   false
    property bool aiOpened:          false
    property bool notifCenterOpened: false
    property bool wifiOpened:        false
    property bool bluetoothOpened:   false
    property int  wifiX:             0
    property int  bluetoothX:        0
    property bool batteryOpened:     false
    property int  batteryX:          0
    property bool volumeOpened:      false
    property int  volumeX:           0
    property bool displayOpened:     false
    property int  displayX:          0
    property bool mirrorOpened:      false
    property int  mirrorX:           0
    property bool topBarsReady:      true
    property bool interfaceShown:    false
    property bool startupDecided:    false

    function cornerAction(action) {
        switch (action) {
        case "missionControl": Quickshell.execDetached(["hyprctl", "eval", "hl.plugin.hymission.toggle(\"onlycurrentworkspace\")"]); break
        case "allWindows":    Quickshell.execDetached(["hyprctl", "eval", "hl.plugin.hymission.toggle(\"forceall\")"]); break
        case "stageManager":  Quickshell.execDetached(["hyprctl", "eval", "hl.plugin.hymission.stage_toggle()"]); break
        case "desktop":       hotCorners.toggleDesktop(); break
        case "spotlight":     appRoot.spotlightOpened = !appRoot.spotlightOpened; break
        case "launchpad":     LauncherState.openApplications(); break
        case "notifications": appRoot.notifCenterOpened = !appRoot.notifCenterOpened; break
        case "controlCenter": appRoot.ccOpened = !appRoot.ccOpened; break
        case "screenshot":    ScreenshotState.open("region"); break
        case "lock":          lockScreen.lock(); break
        case "screenOff":     Hyprland.dispatch('hl.dsp.dpms({ action = "disable" })'); break
        }
    }

    Connections {
        target: ActionState
        function onAssistantRequested() { appRoot.aiOpened = true }
    }
    ToolsPanels {}
    SnapPreview {}

    HotCorners {
        id: hotCorners
        onRequested: function(action) { appRoot.cornerAction(action) }
    }

    Connections {
        target: WorkspaceWatcher

        function onChanged() {
            appRoot.ccOpened          = false
            appRoot.appleMenuOpened   = false
            appRoot.spotlightOpened   = false
            appRoot.aiOpened          = false
            appRoot.notifCenterOpened = false
            appRoot.wifiOpened        = false
            appRoot.bluetoothOpened   = false
            appRoot.batteryOpened     = false
            appRoot.volumeOpened      = false
            appRoot.displayOpened     = false
            appRoot.mirrorOpened      = false
            NotchState.close()
        }
    }

    readonly property bool anySubmenuOpened: ccOpened || appleMenuOpened || aboutOpened ||
        spotlightOpened || aiOpened || notifCenterOpened || wifiOpened || bluetoothOpened ||
        batteryOpened || volumeOpened || displayOpened || mirrorOpened || NotchState.expanded

    readonly property bool barSubmenuOpened: ccOpened || appleMenuOpened || aboutOpened ||
        aiOpened || notifCenterOpened || wifiOpened || bluetoothOpened ||
        batteryOpened || volumeOpened || displayOpened || mirrorOpened || NotchState.expanded

    property bool _recreatingBars: false
    function recreateBars() {
        if (appRoot._recreatingBars) return
        appRoot._recreatingBars = true
        appRoot.topBarsReady = false
        _barsReloadTimer.restart()
    }
    Timer {
        id: _barsReloadTimer
        interval: 60
        onTriggered: {
            appRoot.topBarsReady = true
            appRoot._recreatingBars = false
        }
    }

    Connections {
        target: StatusLayout
        function onBarPosChanged() { appRoot.recreateBars() }
        function onNotchPosChanged() { appRoot.recreateBars() }
    }

    // One focus grab shared by every top bar. Each screen's bar used to carry its
    // own grab whitelisting only its own window; Hyprland keeps a single grab, so
    // with two screens the second grab evicted the first, whose onCleared closed
    // the notch a few ms after it started opening.
    HyprlandFocusGrab {
        active: NotchState.expanded
        windows: topBars.instances.concat(notchBars.instances)
        onCleared: NotchState.close()
    }

    Variants {
        id: notchBars
        model: (appRoot.interfaceShown && appRoot.topBarsReady && !StatusLayout.notchInBar && (!StatusLayout.notchVerticalInBar || NotchState.expanded || NotchState.visualState === "peek")) ? Quickshell.screens : []

        PanelWindow {
            required property var modelData
            screen: modelData
            anchors {
                top:    true
                bottom: true
                left:   true
                right:  true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell:notch"
            WlrLayershell.keyboardFocus: NotchState.expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: _nh.pill }

            NotchHost {
                id: _nh
                anchors.fill: parent
                hostActive: true
                edge: StatusLayout.notchPos
                topOffset: StatusLayout.notchEdgeOffset
                zoneLeft: 20 + (StatusLayout.isLeftBar ? StatusLayout.edgeInset : 0)
                zoneRight: width - 20 - (StatusLayout.isRightBar ? StatusLayout.edgeInset : 0)
                notifServer: _globalNotifServer
            }
        }
    }

    Variants {
        id: topBars
        model: (appRoot.interfaceShown && appRoot.topBarsReady) ? Quickshell.screens : []
        PanelWindow {
            id: topBarWindow
            required property var modelData
            property bool _revealed: true
            readonly property int barHeight: StatusLayout.barThickness
            readonly property int barTopOffset: StatusLayout.topBarOffset
            screen: modelData
            anchors {
                top:    StatusLayout.isTopBar || StatusLayout.isVerticalBar
                bottom: StatusLayout.isBottomBar || StatusLayout.isVerticalBar
                left:   StatusLayout.isLeftBar || !StatusLayout.isVerticalBar
                right:  StatusLayout.isRightBar || !StatusLayout.isVerticalBar
            }
            implicitWidth:  StatusLayout.isVerticalBar ? (StatusLayout.edgeInset + 10) : screen.width
            implicitHeight: StatusLayout.isVerticalBar ? screen.height : 420
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: ShellConfig.options.menuBar.autoHide ? 0 : StatusLayout.edgeInset
            WlrLayershell.keyboardFocus: NotchState.expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            readonly property bool barHiddenAuto: ShellConfig.options.menuBar.autoHide && !topBarWindow._revealed
            readonly property bool notchFollowsHide: (ShellConfig.options.topbar.notchPosition || "auto") === "auto" && topBarWindow.barHiddenAuto && !NotchState.expanded

            Item {
                id: _barHitBox
                visible: !topBarWindow.barHiddenAuto
                anchors {
                    top:    StatusLayout.isBottomBar ? undefined : parent.top
                    bottom: StatusLayout.isTopBar ? undefined : parent.bottom
                    left:   StatusLayout.isRightBar ? undefined : parent.left
                    right:  StatusLayout.isLeftBar ? undefined : parent.right
                }
                width:  StatusLayout.isVerticalBar ? StatusLayout.edgeInset : parent.width
                height: StatusLayout.isVerticalBar ? parent.height : StatusLayout.edgeInset
            }

            mask: topBarWindow.barHiddenAuto
                ? ((StatusLayout.notchInBar && !topBarWindow.notchFollowsHide) ? _hiddenWithNotchMask : _hiddenMask)
                : (StatusLayout.notchInBar ? _barWithNotchMask : _barOnlyMask)

            Region {
                id: _hiddenMask
                item: _topBarTriggerZone
            }

            Region {
                id: _hiddenWithNotchMask
                item: _topBarTriggerZone
                Region { item: _barNotchHost.pill }
            }

            Region {
                id: _barOnlyMask
                item: _barHitBox
                Region { item: _topBarTriggerZone }
            }

            Region {
                id: _barWithNotchMask
                item: _barHitBox
                Region { item: _topBarTriggerZone }
                Region { item: _barNotchHost.pill }
            }

            Connections {
                target: ShellConfig.options.menuBar
                function onAutoHideChanged() {
                    if (ShellConfig.options.menuBar.autoHide) {
                        if (!appRoot.barSubmenuOpened) _topBarHideTimer.restart()
                    } else {
                        _topBarHideTimer.stop()
                        topBarWindow._revealed = true
                    }
                }
            }

            Connections {
                target: appRoot
                function onBarSubmenuOpenedChanged() {
                    if (!ShellConfig.options.menuBar.autoHide) return
                    if (appRoot.barSubmenuOpened) {
                        _topBarHideTimer.stop()
                        topBarWindow._revealed = true
                    } else if (!_topBarLeaveDetector.hovered) {
                        _topBarHideTimer.restart()
                    }
                }
            }

            Component.onCompleted: {
                if (ShellConfig.options.menuBar.autoHide && !appRoot.barSubmenuOpened) _topBarHideTimer.restart()
            }

            MouseArea {
                id: _topBarTriggerZone
                anchors {
                    top:    StatusLayout.isBottomBar ? undefined : parent.top
                    bottom: StatusLayout.isTopBar ? undefined : parent.bottom
                    left:   StatusLayout.isRightBar ? undefined : parent.left
                    right:  StatusLayout.isLeftBar ? undefined : parent.right
                }
                width:  StatusLayout.isVerticalBar ? 4 : parent.width
                height: StatusLayout.isVerticalBar ? parent.height : 4
                hoverEnabled: true
                visible: ShellConfig.options.menuBar.autoHide && !topBarWindow._revealed
                z: 10
                onEntered: {
                    _topBarHideTimer.stop()
                    topBarWindow._revealed = true
                }
            }

            Timer {
                id: _topBarHideTimer
                interval: 700
                onTriggered: {
                    if (ShellConfig.options.menuBar.autoHide && !appRoot.barSubmenuOpened) topBarWindow._revealed = false
                }
            }

            Loader {
                active: ShellConfig.options.topbar.background === "glass"
                sourceComponent: GlassBackdrop { element: "topbar"; gateEnabled: false }
            }

            TopBar {
                id: _topBarItem
                hostWindow:       topBarWindow
                notifServer:      _globalNotifServer
                anchors.topMargin: StatusLayout.isTopBar ? ((ShellConfig.options.menuBar.autoHide && !topBarWindow._revealed) ? -(topBarWindow.barHeight + topBarWindow.barTopOffset) : topBarWindow.barTopOffset) : (StatusLayout.isVerticalBar && StatusLayout.effectiveFloating ? 10 : 0)
                anchors.bottomMargin: StatusLayout.isBottomBar ? ((ShellConfig.options.menuBar.autoHide && !topBarWindow._revealed) ? -(topBarWindow.barHeight + topBarWindow.barTopOffset) : topBarWindow.barTopOffset) : (StatusLayout.isVerticalBar && StatusLayout.effectiveFloating ? 10 : 0)
                anchors.leftMargin: StatusLayout.isLeftBar ? ((ShellConfig.options.menuBar.autoHide && !topBarWindow._revealed) ? -(topBarWindow.barHeight + topBarWindow.barTopOffset) : topBarWindow.barTopOffset) : (!StatusLayout.isVerticalBar && StatusLayout.effectiveFloating ? 10 : 0)
                anchors.rightMargin: StatusLayout.isRightBar ? ((ShellConfig.options.menuBar.autoHide && !topBarWindow._revealed) ? -(topBarWindow.barHeight + topBarWindow.barTopOffset) : topBarWindow.barTopOffset) : (!StatusLayout.isVerticalBar && StatusLayout.effectiveFloating ? 10 : 0)
                Behavior on anchors.topMargin {
                    enabled: ShellConfig.options.menuBar.autoHide && StatusLayout.isTopBar
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
                Behavior on anchors.bottomMargin {
                    enabled: ShellConfig.options.menuBar.autoHide && StatusLayout.isBottomBar
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
                Behavior on anchors.leftMargin {
                    enabled: ShellConfig.options.menuBar.autoHide && StatusLayout.isLeftBar
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
                Behavior on anchors.rightMargin {
                    enabled: ShellConfig.options.menuBar.autoHide && StatusLayout.isRightBar
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }

                HoverHandler {
                    id: _topBarLeaveDetector
                    enabled: ShellConfig.options.menuBar.autoHide
                    onHoveredChanged: {
                        if (!ShellConfig.options.menuBar.autoHide) return
                        if (hovered) {
                            _topBarHideTimer.stop()
                        } else if (!appRoot.barSubmenuOpened) {
                            _topBarHideTimer.restart()
                        }
                    }
                }
                appleMenuOpened:  appRoot.appleMenuOpened
                spotlightOpened:  appRoot.spotlightOpened
                notifUnreadCount: NotifService.trackedCount
                onToggleCC:           appRoot.ccOpened           = !appRoot.ccOpened
                onToggleAppleMenu:    appRoot.appleMenuOpened    = !appRoot.appleMenuOpened
                onToggleSpotlight:    appRoot.spotlightOpened    = !appRoot.spotlightOpened
                onToggleAI:           appRoot.aiOpened           = !appRoot.aiOpened
                onToggleNotifCenter:  appRoot.notifCenterOpened  = !appRoot.notifCenterOpened
                onToggleWifi:         (x) => { appRoot.wifiX = x; appRoot.wifiOpened = !appRoot.wifiOpened }
                onToggleBluetooth:    (x) => { appRoot.bluetoothX = x; appRoot.bluetoothOpened = !appRoot.bluetoothOpened }
                onToggleBattery:      (x) => { appRoot.batteryX = x; appRoot.batteryOpened = !appRoot.batteryOpened }
                onToggleVolume:       (x) => { appRoot.volumeX = x; appRoot.volumeOpened = !appRoot.volumeOpened }
                onToggleDisplay:      (x) => { appRoot.displayX = x; appRoot.displayOpened = !appRoot.displayOpened }
                onToggleMirror:       (x) => { appRoot.mirrorX = x; appRoot.mirrorOpened = !appRoot.mirrorOpened }
            }

            NotchHost {
                id: _barNotchHost
                anchors.fill: parent
                hostActive: StatusLayout.notchInBar
                inBar: true
                zoneLeft: _topBarItem.notchZoneLeft
                zoneRight: _topBarItem.notchZoneRight
                edge: StatusLayout.isBottomBar ? "bottom" : "top"
                topOffset: StatusLayout.topBarOffset + 3
                themeMargin: _topBarItem.themeMargin
                notifServer: _globalNotifServer
                property real hideShift: topBarWindow.notchFollowsHide ? (topBarWindow.barHeight + topBarWindow.barTopOffset + 10) : 0
                Behavior on hideShift {
                    NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve }
                }
                transform: Translate {
                    y: StatusLayout.isBottomBar ? _barNotchHost.hideShift : -_barNotchHost.hideShift
                }
                opacity: topBarWindow.notchFollowsHide ? 0 : 1
                Behavior on opacity {
                    NumberAnimation { duration: ShellMotion.fade(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.effectsCurve }
                }
            }
        }
    }

    AppleMenuWindow {
        opened: appRoot.appleMenuOpened
        onCloseRequested: appRoot.appleMenuOpened = false
        onOpenAbout:      appRoot.aboutOpened     = true
        onLockRequested:  lockScreen.lock()
        onPowerRequested: function(action) { PowerState.request(action) }
    }
    PowerConfirmWindow {
        action: PowerState.action
        onCancelled: PowerState.clear()
        onConfirmed: function(action) {
            PowerState.clear()
            var cmd = ""
            if (action === "poweroff")
                cmd = "hyprshutdown -t 'Extinction...' --post-cmd 'systemctl poweroff' || systemctl poweroff"
            else if (action === "reboot")
                cmd = "hyprshutdown -t 'Redémarrage...' --post-cmd 'systemctl reboot' || systemctl reboot"
            else if (action === "bios")
                cmd = "hyprshutdown -t 'Redémarrage vers le BIOS...' --post-cmd 'systemctl reboot --firmware-setup' || systemctl reboot --firmware-setup"
            else if (action === "logout")
                cmd = "hyprshutdown -t 'Déconnexion...' || hyprctl dispatch 'hl.dsp.exit()'"
            if (cmd.length > 0)
                Quickshell.execDetached(["sh", "-c", cmd])
        }
    }
    AboutWindow {
        opened: appRoot.aboutOpened
        onCloseRequested: appRoot.aboutOpened = false
    }
    ControlCenter {
        opened: appRoot.ccOpened
        onClosing: appRoot.ccOpened = false
    }
    ControlGallery {}
    LazyLoader { active: appRoot.interfaceShown && !GameMode.enabled; DesktopLayer {} }
    LazyLoader { active: appRoot.interfaceShown && ScreenshotState.active; ScreenshotOverlay {} }
    LazyLoader { active: ScreenshotState.thumbVisible; ScreenshotThumb {} }
    LazyLoader { active: appRoot.interfaceShown && ScreenshotState.annotateOpen; ScreenshotAnnotate {} }
    LazyLoader { active: appRoot.interfaceShown && OskState.opened; OskWindow {} }
    WidgetGallery {}
    LazyLoader { active: appRoot.interfaceShown && ShellConfig.options.dockAppearance.enabled; Dock {} }
    WindowSwitcher {}
    SpotlightWindow {
        opened: appRoot.spotlightOpened
        onCloseRequested: appRoot.spotlightOpened = false
    	onOpenRequested:  appRoot.spotlightOpened = true
    }
    AiWindow {
        opened: appRoot.aiOpened
        onClosing: appRoot.aiOpened = false
    }
    NotifCenter {
        opened:      appRoot.notifCenterOpened
        notifServer: _globalNotifServer
        onClosing:   appRoot.notifCenterOpened = false
    }
    NotifPopup {
        notifServer: _globalNotifServer
    }

    OSD {
        id: _osd
        blocked: appRoot.ccOpened
                 || appRoot.wifiOpened
                 || appRoot.bluetoothOpened
                 || appRoot.aiOpened
                 || appRoot.notifCenterOpened
                 || appRoot.spotlightOpened
        batteryShowing: _batteryOSD.isShowing
    }

    BatteryOSD {
        id: _batteryOSD
    }

    NotificationServer {
        id: _globalNotifServer
        keepOnReload:        true
        bodyMarkupSupported: true
        actionsSupported:    true
        imageSupported:      true
    }

    LockScreen {
        id: lockScreen
    }

    Process {
        id: startupLockCheck
        command: ["sh", "-c", "m=\"${XDG_RUNTIME_DIR:-/tmp}/lickintosh-startup-lock\"; if [ -e \"$m\" ]; then echo skip; else : > \"$m\"; echo lock; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "lock") lockScreen.lock()
                else appRoot.interfaceShown = true
            }
        }
    }

    function decideStartup() {
        if (startupDecided || !ShellConfig.ready) return
        startupDecided = true
        if (ShellConfig.options.lockscreen.lockAtStartup) startupLockCheck.running = true
        else interfaceShown = true
    }

    Connections {
        target: ShellConfig
        function onReadyChanged() { appRoot.decideStartup() }
    }

    Connections {
        target: lockScreen
        function onLockedChanged() {
            if (!lockScreen.locked && appRoot.startupDecided) appRoot.interfaceShown = true
        }
    }

    Timer {
        interval: 6000
        running: true
        onTriggered: {
            if (!appRoot.interfaceShown && !lockScreen.locked) appRoot.interfaceShown = true
        }
    }

    readonly property bool closeEffects: WindowFx.closeHooked

    Component.onCompleted: {
        void ResourcesState.cpuPercent
        appRoot.decideStartup()
    }

    StatusSubMenuWindow {
        opened: appRoot.wifiOpened
        xPos: appRoot.wifiX
        onCloseRequested: appRoot.wifiOpened = false
        contentComponent: Component {
            CCWifiPanel {}
        }
    }

    StatusSubMenuWindow {
        opened: appRoot.bluetoothOpened
        xPos: appRoot.bluetoothX
        onCloseRequested: appRoot.bluetoothOpened = false
        contentComponent: Component {
            CCBluetoothPanel {}
        }
    }

    StatusSubMenuWindow {
        opened: appRoot.batteryOpened
        xPos: appRoot.batteryX
        onCloseRequested: appRoot.batteryOpened = false
        contentComponent: Component {
            BatteryPanel {}
        }
    }

    StatusSubMenuWindow {
        opened: appRoot.volumeOpened
        xPos: appRoot.volumeX
        onCloseRequested: appRoot.volumeOpened = false
        contentComponent: Component {
            VolumePanel {}
        }
    }

    StatusSubMenuWindow {
        opened: appRoot.displayOpened
        xPos: appRoot.displayX
        onCloseRequested: appRoot.displayOpened = false
        contentComponent: Component {
            DisplayPanel {}
        }
    }

    StatusSubMenuWindow {
        opened: appRoot.mirrorOpened
        xPos: appRoot.mirrorX
        onCloseRequested: appRoot.mirrorOpened = false
        contentComponent: Component {
            MirrorPanel {}
        }
    }
}
