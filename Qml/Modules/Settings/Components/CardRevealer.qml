pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs

Scope {
    id: root

    required property Item      container
    required property Flickable target

    property string             pendingCardKey: ""
    property bool               pendingFlashed: false
    property int                pendingIndex: -1
    property string             pendingOptionKey: ""
    property string             pendingOptionLabel: ""
    property int                pendingRetries: 0
    property string             pendingTitle: ""
    property var                pendingView: null

    function                    clearPending(): void {
        settleTimer.stop();
        retryTimer.stop();
        root.pendingCardKey     = "";
        root.pendingFlashed     = false;
        root.pendingIndex       = -1;
        root.pendingOptionKey   = "";
        root.pendingOptionLabel = "";
        root.pendingRetries     = 0;
        root.pendingTitle       = "";
        root.pendingView        = null;
    }

    function                    findCard(item, cardTitle: string, cardKey: string) {
        if (!item)
            return null;

        if (cardKey !== "" && item.searchKey !== undefined && item.searchKey === cardKey)
            return item;

        if (item.title !== undefined && typeof item.title === "string") {
            if (cardTitle !== "" && item.title === cardTitle)
                return item;
            const normItem  = normalizeText(item.title);
            const normTitle = normalizeText(cardTitle);
            const normKey   = normalizeText(cardKey);
            if ((normTitle !== "" && normItem === normTitle) || (normKey !== "" && normItem === normKey))
                return item;
        }

        const kids = item.children;
        if (!kids)
            return null;

        for (let i = 0; i < kids.length; i++) {
            const found = findCard(kids[i], cardTitle, cardKey);
            if (found)
                return found;
        }
        return null;
    }

    function                    findRow(item, optionLabel: string, optionKey: string) {
        if (!item)
            return null;

        if (optionKey !== "" && item.descriptor !== undefined && item.descriptor?.path === optionKey)
            return item;

        if (optionKey !== "" && item.searchKey !== undefined && item.searchKey === optionKey)
            return item;

        if (item.label !== undefined && typeof item.label === "string" && typeof item.flash === "function") {
            const normItem  = normalizeText(item.label);
            const normLabel = normalizeText(optionLabel);
            const normKey   = normalizeText(optionKey);
            if ((normLabel !== "" && normItem === normLabel) || (normKey !== "" && normItem === normKey))
                return item;

            // Handle .arg(...) dynamic labels like "Lyrics timing offset (0 ms)"
            // matched against cleaned "Lyrics timing offset (ms)".
            const parenIdx = normLabel.indexOf("(");
            if (parenIdx > 2) {
                const prefix = normLabel.substring(0, parenIdx).trim();
                if (prefix !== "" && normItem.startsWith(prefix))
                    return item;
            }
        }

        const kids = item.children;
        if (!kids)
            return null;

        for (let i = 0; i < kids.length; i++) {
            const found = findRow(kids[i], optionLabel, optionKey);
            if (found)
                return found;
        }
        return null;
    }

    function                    normalizeText(value: string): string {
        if (!value)
            return "";
        return value.trim().replace(/:+$/, "").replace(/\s+/g, " ").toLowerCase();
    }

    function                    refreshPending() {
        if (pendingTitle !== "" || pendingCardKey !== "") {
            const targetItem = resolvePendingTarget();
            if (!targetItem)
                return;

            scrollToItem(targetItem);
            if (!pendingFlashed && typeof targetItem.flash === "function") {
                pendingFlashed = true;
                targetItem.flash();
            }
        } else if (pendingView) {
            const entry = pendingItem(pendingView, pendingIndex);
            if (!pendingFlashed && entry instanceof SettingsEntryCard) {
                pendingFlashed = true;
                entry.expanded = true;
            }
            scrollToItem(entry);
        } else {
            return;
        }

        settleTimer.restart();
    }

    function                    resolvePendingTarget() {
        const card = findCard(container, pendingTitle, pendingCardKey);
        if (!card || !card.visible)
            return null;

        if (typeof card.expandForSearch === "function")
            card.expandForSearch();

        if (pendingOptionLabel !== "" || pendingOptionKey !== "") {
            const row = findRow(card, pendingOptionLabel, pendingOptionKey);
            if (row && row.visible)
                return row;
        }
        return card;
    }

    // Repeater exposes itemAt(), ListView exposes itemAtIndex(); probing the
    // view keeps callers from having to care which one they handed over.

    function                    pendingItem(view, index) {
        if (index < 0)
            return null;
        if (typeof view.itemAt === "function")
            return view.itemAt(index);
        if (typeof view.itemAtIndex === "function")
            return view.itemAtIndex(index);
        return null;
    }

    // The page layout may still be settling right after a page switch, or a
    // freshly created row may still report zero height, so the scroll target
    // is re-applied on every contentHeight change until that stays quiet,
    // keeping the target pinned below the top margin.

    function                    reveal(cardTitle: string): bool {
        return revealTarget(cardTitle, "", cardTitle, "");
    }

    function                    revealItem(view, index): void {
        if (!view || index < 0)
            return;

        clearPending();
        pendingView  = view;
        pendingIndex = index;
        refreshPending();
    }

    function                    revealTarget(cardTitle: string, optionLabel: string, cardKey: string, optionKey: string): bool {
        pendingTitle       = cardTitle;
        pendingCardKey     = cardKey;
        pendingOptionLabel = optionLabel;
        pendingOptionKey   = optionKey;
        pendingFlashed     = false;
        pendingView        = null;
        pendingIndex       = -1;

        const targetItem   = resolvePendingTarget();
        if (targetItem) {
            scrollToItem(targetItem);
            if (typeof targetItem.flash === "function") {
                pendingFlashed = true;
                targetItem.flash();
            }
            settleTimer.restart();
            return true;
        }

        // Target may be inside a freshly activated TabLoader or Repeater;
        // keep pending state armed for contentHeight changes and a brief retry.
        pendingRetries = 4;
        retryTimer.restart();
        settleTimer.restart();
        return false;
    }

    function                    scrollToBottom(): void {
        root.clearPending();
        scrollAnim.to = Math.max(0, root.target.contentHeight - root.target.height);
        scrollAnim.restart();
    }

    function                    scrollToItem(item) {
        if (!item || !item.visible)
            return;

        const y       = item.mapToItem(target.contentItem, 0, 0).y - Appearance.margin.large;
        const maxY    = Math.max(0, target.contentHeight - target.height);

        scrollAnim.to = Math.max(0, Math.min(y, maxY));
        scrollAnim.restart();
    }

    function                    scrollToTop(): void {
        root.clearPending();
        scrollAnim.to = 0;
        scrollAnim.restart();
    }

    Connections {

        function onContentHeightChanged() {
            root.refreshPending();
        }

        target: root.target
    }

    Timer {
        id: retryTimer

        interval: 60
        onTriggered: {
            if (root.pendingTitle === "" && root.pendingCardKey === "")
                return;
            const targetItem = root.resolvePendingTarget();
            if (targetItem) {
                root.refreshPending();
                return;
            }
            if (root.pendingRetries > 0) {
                root.pendingRetries--;
                retryTimer.restart();
            }
        }
    }

    Timer {
        id: settleTimer

        interval: 150
        onTriggered: {
            if (root.pendingRetries > 0 && !root.pendingFlashed)
                return;
            root.clearPending();
        }
    }

    NumberAnimation {
        id: scrollAnim

        duration: 350
        easing.type: Easing.OutCubic
        property: "contentY"
        target: root.target
    }
}
