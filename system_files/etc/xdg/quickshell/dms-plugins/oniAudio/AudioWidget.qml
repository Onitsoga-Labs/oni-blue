import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets

// One Control Center tile for sound. Header: the default output's name and volume; a click
// on it mutes or unmutes. Below (tile 2 rows tall): a volume slider and a cog whose menu
// lists every output and input; picking one makes it the default. All through DMS's own
// AudioService, the same calls as DMS's audio tiles. Nothing is stored here.
PluginComponent {
    id: root

    readonly property var sink: AudioService.sink
    readonly property var audio: sink?.audio ?? null
    readonly property int volumePercent: audio ? Math.round(audio.volume * 100) : 0

    function t(s) {
        return I18n.trFor("oniAudio", s)
    }

    // Same filter as DMS's CcAudioDevices: real devices with audio, minus the ones hidden in Settings.
    function devices(isInput) {
        const hidden = (isInput ? SessionData.hiddenInputDeviceNames : SessionData.hiddenOutputDeviceNames) || []
        return AudioService.allNodes.filter(n => n.audio && n.isSink !== isInput && !n.isStream && !hidden.includes(n.name))
    }

    function section(isInput) {
        const current = isInput ? AudioService.source : AudioService.sink
        const list = devices(isInput)
        const items = [{ label: isInput ? t("Input") : t("Output"), enabled: false }]
        if (list.length === 0)
            items.push({ label: isInput ? t("No input device") : t("No output device"), enabled: false })
        for (const n of list) {
            const name = n.name
            items.push({
                iconName: n === current ? "check" : "",
                label: AudioService.displayName(n),
                action: () => isInput ? AudioService.setDefaultSourceByName(name) : AudioService.setDefaultSinkByName(name)
            })
        }
        return items
    }

    function toggleMute() {
        if (!audio)
            return
        SessionData.suppressOSDTemporarily()
        audio.muted = !audio.muted
    }

    function setVolume(percent) {
        if (!audio)
            return
        SessionData.suppressOSDTemporarily()
        audio.volume = percent / 100
        if (percent > 0 && audio.muted)
            audio.muted = false
        AudioService.playVolumeChangeSoundIfEnabled()
    }

    ccWidgetIcon: AudioService.sinkVolumeIconName
    ccWidgetPrimaryText: sink ? AudioService.displayName(sink) : t("No output device")
    ccWidgetSecondaryText: !audio ? "" : audio.muted ? t("Muted") : volumePercent + "%"
    ccExpandedMinimumHeight: CcMetrics.touchTarget
    onCcWidgetToggled: toggleMute()

    ccExpandedContent: Component {
        CcTileContent {
            id: body

            DSlider {
                id: slider
                anchors.left: parent.left
                anchors.right: cog.left
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                minimum: 0
                maximum: AudioService.sinkMaxVolume
                wheelStep: AudioService.wheelVolumeStep
                valueOverride: root.volumePercent
                enabled: root.audio !== null
                Accessible.name: root.t("Volume")
                onSliderValueChanged: newValue => root.setVolume(newValue)

                Binding on value {
                    value: Math.min(slider.maximum, root.volumePercent)
                    when: !slider.isDragging
                    restoreMode: Binding.RestoreNone
                }
            }

            DActionButton {
                id: cog
                objectName: "oniAudioDevices"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: CcMetrics.touchTarget
                iconName: "settings"
                iconSize: CcMetrics.iconBoxIconSize
                iconColor: body.contentColor
                tooltipText: root.t("Audio Devices")
                Accessible.name: root.t("Audio Devices")
                onClicked: menu.openAt(cog)
            }

            CcMenu {
                id: menu
                items: root.section(false).concat(root.section(true))
                transientSurfaceTracker: PopoutService.controlCenterPopout?.transientSurfaceTracker ?? null
            }
        }
    }
}
