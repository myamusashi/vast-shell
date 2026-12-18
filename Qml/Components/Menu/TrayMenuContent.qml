pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property real contentHeight: currentPage ? currentPage.contentHeight : 0
    readonly property var  currentPage: stackLayout.currentIndex >= 0 && stackLayout.currentIndex < pages.length ? pages[stackLayout.currentIndex] : null

    property var           activeMenu: null
    property real          maxHeight: 500
    property var           pages: []

    signal                 entered
    signal                 entryActivated(var entry)
    signal                 exited

    function               createPage(handle: var, pageTitle: string): void {
        const page = pageComponent.createObject(stackLayout, {
            handle: handle,
            level: pages.length,
            title: pageTitle
        });
        if (!page)
            return;
        pages = pages.concat(page);
    }

    function               destroyPagesFrom(startIndex: int): void {
        if (startIndex >= pages.length)
            return;
        const remaining = pages.slice(0, startIndex);
        const removed   = pages.slice(startIndex);
        pages           = remaining;
        for (let index = 0; index < removed.length; index++) {
            removed[index].handle = null;
            removed[index].destroy();
        }
    }

    function               openMenu(handle: var): void {
        if (!handle)
            return;
        destroyPagesFrom(1);
        const page = pageAt(0);
        if (!page) {
            createPage(handle, "");
            return;
        }
        page.handle              = handle;
        page.title               = "";
        stackLayout.currentIndex = 0;
    }

    function               pageAt(level: int): var {
        return level >= 0 && level < pages.length ? pages[level] : null;
    }

    function               popSubmenu(): void {
        if (stackLayout.currentIndex <= 0)
            return;
        stackLayout.currentIndex -= 1;
        destroyPagesFrom(stackLayout.currentIndex + 1);
    }

    function               pushSubmenu(entry: var): void {
        if (!entry || !entry.hasChildren)
            return;
        const parentPage = pageAt(stackLayout.currentIndex);
        if (parentPage && parentPage.handle === entry) {
            popSubmenu();
            return;
        }
        const level = stackLayout.currentIndex + 1;
        destroyPagesFrom(level + 1);
        const page = pageAt(level);
        if (page) {
            page.handle = entry;
            page.title  = entry.text ?? "";
        } else {
            createPage(entry, entry.text ?? "");
        }
        stackLayout.currentIndex = level;
    }

    Component.onCompleted: {
        if (root.activeMenu !== null)
            root.openMenu(root.activeMenu);
    }
    onActiveMenuChanged: {
        if (root.activeMenu !== null)
            root.openMenu(root.activeMenu);
    }

    StackLayout {
        id: stackLayout

        anchors.fill: parent
    }

    HoverHandler {
        onHoveredChanged: {
            if (hovered)
                root.entered();
            else
                root.exited();
        }
    }

    Component {
        id: pageComponent

        TrayMenu {
            Layout.fillHeight: true
            Layout.maximumHeight: root.maxHeight
            currentIndex: stackLayout.currentIndex
            onBackRequested: root.popSubmenu()
            onEntryActivated: entry => root.entryActivated(entry)
            onSubmenuRequested: entry => root.pushSubmenu(entry)
        }
    }
}
