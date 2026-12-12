import QtQuick

// Rows of an opening panel come up into place, the lower ones from further
// down, so it unfolds with the card instead of appearing on it.
Translate {
    required property var shell
    property int step: 0

    y: (1 - shell.unfold) * (4 + 9 * step)
}
