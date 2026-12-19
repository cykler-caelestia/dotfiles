import QtQuick

// the shell's own mark, kept beside the installer so the window opens before
// the shell checkout does
Item {
    id: root

    readonly property real designWidth: 128
    readonly property real designHeight: 128

    implicitWidth: designWidth
    implicitHeight: designHeight

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("logo.png")
        sourceSize: Qt.size(Math.max(64, Math.round(root.width * 2)), Math.max(64, Math.round(root.height * 2)))
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
    }
}
