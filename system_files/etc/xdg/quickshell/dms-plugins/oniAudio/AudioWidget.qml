import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets

// One quick settings widget for sound, one row (owner, 2026-12-03): the speaker icon and
// the volume slider of the default output. A click on the speaker drops DMS's detail band
// under the row with every output and input (picking one makes it the default) and the mic's level; a
// right-click mutes. Settings → Plugins → Audio swaps the two. All through DMS's own
// AudioService, the same calls as DMS's audio tiles. Nothing else is stored here.
//
// How it fits in one row: a plugin tile only shows its own content under a header. But in
// quick settings DMS makes this instance inside our tile (PluginInstanceHost in
// PluginTile), so we fill the tile's own bodyContent slot (DMS's CcTile: "Replaces the
// icon and labels inside the body; the chrome, focus and activation stay") with our row.
// No DMS file is changed. Check after a DMS update: PluginInstanceHost's parent,
// CcTile.bodyContent and .bare.
PluginComponent {
    id: root

    readonly property var sink: AudioService.sink
    readonly property var audio: sink?.audio ?? null
    readonly property int volumePercent: audio ? Math.round(audio.volume * 100) : 0
    readonly property bool clickMutes: (pluginData.click ?? "devices") === "mute"

    function t(s) {
        return I18n.trFor("oniAudio", s)
    }

    // Same filter as DMS's CcAudioDevices: real devices with audio, minus the ones hidden in Settings.
    function devices(isInput) {
        const hidden = (isInput ? SessionData.hiddenInputDeviceNames : SessionData.hiddenOutputDeviceNames) || []
        return AudioService.allNodes.filter(n => n.audio && n.isSink !== isInput && !n.isStream && !hidden.includes(n.name))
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

    readonly property var outputs: devices(false)
    readonly property var inputs: devices(true)
    readonly property real labelHeight: CcMetrics.sectionLabelTopGap + CcMetrics.sectionLabelBottomGap + Theme.fontSizeMedium * 1.4
    // The default mic, even one hidden from the list: apps still record from it
    readonly property bool hasMic: !!AudioService.source?.audio && !AudioService.source.isSink
    readonly property real micHeight: hasMic ? CcMetrics.sliderRowHeight + CcMetrics.rowPaddingV * 2 + Theme.groupedListGap : 0
    readonly property real rowsHeight: (Math.max(1, outputs.length) + Math.max(1, inputs.length)) * (CcMetrics.rowHeight + Theme.groupedListGap) + micHeight

    // What Edit mode and the detail band's title show
    ccWidgetIcon: AudioService.volumeIconName(sink)
    ccWidgetPrimaryText: t("Audio Devices")
    ccWidgetSecondaryText: !audio ? "" : audio.muted ? t("Muted") : volumePercent + "%"
    ccWidgetIsToggle: false
    ccDetailHeight: Math.min(420, labelHeight * 2 + rowsHeight + CcMetrics.detailContentGap * 3)

    // Our tile (see the top): our row, without a pill behind it, like DMS's own volume slider
    // Set once, not a binding: filling the tile's slot would make a binding loop
    property Item ccTile: null
    function findTile() {
        const t = parent?.parent
        return t && ("bodyContent" in t) && ("expandClicked" in t) ? t : null
    }
    function attach() {
        const t = findTile()
        if (!t || t === ccTile)
            return
        ccTile = t
        t.bare = true
        t.bodyContent = line
    }
    onParentChanged: attach()
    Component.onCompleted: attach()

    property Component line: Component {
        Item {
            id: row
            property var tile: null
            LayoutMirroring.enabled: I18n.isRtl
            LayoutMirroring.childrenInherit: true

            function showDevices() {
                row.tile?.clicked()
            }

            DActionButton {
                id: speaker
                objectName: "oniAudioSpeaker"
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Math.min(Math.max(CcMetrics.touchTarget, CcMetrics.iconBoxSize), row.height)
                backgroundColor: CcMetrics.tileInactiveColor
                border.width: Theme.layerOutlineWidth
                border.color: Theme.outlineMedium
                iconName: AudioService.volumeIconName(root.sink)
                iconSize: CcMetrics.iconBoxIconSize
                iconColor: CcMetrics.tileInactiveContent
                enabled: root.audio !== null
                tooltipText: root.clickMutes ? root.t("Mute or unmute") : root.t("Show outputs and inputs")
                Accessible.name: root.t("Audio Devices")
                onClicked: root.clickMutes ? root.toggleMute() : row.showDevices()

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: root.clickMutes ? row.showDevices() : root.toggleMute()
                }
            }

            DSlider {
                id: slider
                objectName: "oniAudioSlider"
                anchors.left: speaker.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: "s"
                minimum: 0
                maximum: AudioService.sinkMaxVolume
                wheelStep: AudioService.wheelVolumeStep
                valueOverride: root.volumePercent
                showValue: true
                enabled: root.audio !== null
                Accessible.name: root.t("Volume")
                onSliderValueChanged: newValue => root.setVolume(newValue)

                Binding on value {
                    value: Math.min(slider.maximum, root.volumePercent)
                    when: !slider.isDragging
                    restoreMode: Binding.RestoreNone
                }
            }
        }
    }

    ccDetailContent: Component {
        Item {
            DFlickable {
                anchors.fill: parent
                contentHeight: column.height
                clip: true

                Column {
                    id: column
                    width: parent.width
                    spacing: CcMetrics.detailContentGap

                    Repeater {
                        model: [false, true]

                        Column {
                            id: section
                            required property bool modelData
                            readonly property var list: modelData ? root.inputs : root.outputs
                            readonly property var current: modelData ? AudioService.source : AudioService.sink
                            width: column.width

                            CcSectionLabel {
                                text: section.modelData ? root.t("Input") : root.t("Output")
                            }

                            CcGroup {
                                CcListRow {
                                    visible: section.list.length === 0
                                    title: section.modelData ? root.t("No input device") : root.t("No output device")
                                }

                                // DMS's own mic slider: its icon mutes (owner, 2026-12-25: no mic slider to find)
                                AudioSliderRow {
                                    objectName: "oniAudioMic"
                                    visible: section.modelData && root.hasMic
                                    node: AudioService.source
                                    isInput: true
                                }

                                Repeater {
                                    model: section.list

                                    CcListRow {
                                        required property var modelData
                                        iconName: section.modelData ? "mic" : AudioService.sinkIcon(modelData)
                                        title: AudioService.displayName(modelData)
                                        singleLineTitle: true
                                        active: modelData === section.current
                                        clickable: true
                                        Accessible.role: Accessible.RadioButton
                                        Accessible.checkable: true
                                        Accessible.checked: active
                                        onClicked: {
                                            const name = modelData?.name
                                            if (!name)
                                                return
                                            if (section.modelData)
                                                AudioService.setDefaultSourceByName(name)
                                            else
                                                AudioService.setDefaultSinkByName(name)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
