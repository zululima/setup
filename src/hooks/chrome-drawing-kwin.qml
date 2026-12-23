// KWin script that chrome-background.sh loads on KDE Plasma and leaves loaded.
// KWin suspends a minimized window, and Chromium and Chrome then draw no page,
// so a screenshot through Claude in Chrome times out. KWin suspends no window
// that a thumbnail shows, with the screens off or locked too, so this holds a
// thumbnail of each minimized Chromium or Chrome window, in a window that is
// never shown.

import QtQuick
import QtQuick.Window
import org.kde.kwin as KWin

Window {
    visible: false

    Repeater {
        model: KWin.WindowModel {}

        Item {
            required property var window

            KWin.WindowThumbnail {
                client: /chrom/i.test(window.resourceClass) && window.minimized ? window : null
            }
        }
    }
}
