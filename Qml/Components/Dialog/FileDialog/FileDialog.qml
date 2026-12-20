pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import QtCore
import Qt.labs.folderlistmodel
import Vast.Search
import Vast.Portal

import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Components.Tooltip
import qs.Components.Dialog.FileDialog.Components
import qs.Components.Input
import qs.Services.Theme

Scope {
    id: root

    property string currentFolder: "file:///home"
    property bool   foldersOnly: false
    property var    history: []
    property int    historyIndex: -1
    property var    nameFilters: ["*"]
    property var    searchedEntries: []
    property bool   searchVisible: false
    property bool   selectFolder: false
    property bool   showHidden: false
    property string title: (selectFolder || foldersOnly) ? qsTr("Select Folder") : qsTr("Select File")
    property string walkedCacheKey: ""

    signal          fileSelected(string path)

    function        acceptFallbackSelection(path: string) {
        root.fileSelected(path);
        fallbackLoader.activeAsync = false;
    }

    function        openFallbackDialog() {
        if (fallbackLoader.active)
            fallbackLoader.activeAsync = false;
        else
            fallbackLoader.activeAsync = true;
    }

    function        openFileDialog() {
        if (fallbackLoader.active) {
            fallbackLoader.activeAsync = false;
            return;
        }
        if (portalChooser.busy)
            return;
        portalChooser.open();
    }

    FileChooser {
        id: portalChooser

        nameFilters: root.nameFilters
        selectFolder: root.selectFolder || root.foldersOnly
        title: root.title
        onFailed: reason => {
            console.warn("[FileDialog] Portal FileChooser failed, falling back to built-in dialog:", reason);
            root.openFallbackDialog();
        }
        onFileSelected: path => root.fileSelected(path)
    }

    LazyLoader {
        id: fallbackLoader

        activeAsync: false
        onActiveChanged: {
            if (!active) {
                root.searchedEntries = [];
                root.walkedCacheKey  = "";
                root.history         = [];
                root.historyIndex    = -1;
                root.searchVisible   = false;
                SearchEngine.clearFileResults();
            }
        }
        component: FloatingWindow {
            id: window

            readonly property bool searchMode: root.searchVisible && searchField.text.length > 0

            function               acceptSelection() {
                if (root.selectFolder) {
                    if (fileListView.currentIsFolder)
                        root.acceptFallbackSelection(fileListView.currentFilePath);
                    else if (bottomBar.fileName.length > 0) {
                        const selectedPath = root.currentFolder.toString().replace("file://", "") + "/" + bottomBar.fileName;
                        root.acceptFallbackSelection(selectedPath);
                    } else {
                        root.acceptFallbackSelection(root.currentFolder.toString().replace("file://", ""));
                    }
                } else {
                    if (fileListView.currentIsFolder)
                        window.navigateTo(fileListView.currentFilePath);
                    else if (fileListView.hasSelection && fileListView.currentFilePath !== "")
                        root.acceptFallbackSelection(fileListView.currentFilePath);
                    else if (bottomBar.fileName.length > 0) {
                        const selectedPath = root.currentFolder.toString().replace("file://", "") + "/" + bottomBar.fileName;
                        root.acceptFallbackSelection(selectedPath);
                    }
                }
            }

            function               clearSearch() {
                searchField.text = "";
                SearchEngine.clearFileResults();
            }

            function               goBack() {
                if (root.historyIndex > 0) {
                    root.historyIndex--;
                    root.currentFolder = root.history[root.historyIndex];
                    fileListView.clearSelection();
                }
            }

            function               goForward() {
                if (root.historyIndex < root.history.length - 1) {
                    root.historyIndex++;
                    root.currentFolder = root.history[root.historyIndex];
                    fileListView.clearSelection();
                }
            }

            function               goUp() {
                if (folderModel.parentFolder)
                    navigateTo(folderModel.parentFolder.toString().replace("file://", ""));
            }

            function               navigateTo(path: string): url {
                const url = path.startsWith("file://") ? path : "file://" + path;

                clearSearch();

                // Truncate forward history
                if (root.historyIndex < root.history.length - 1)
                    root.history = root.history.slice(0, root.historyIndex + 1);

                root.history.push(url);
                root.historyIndex  = root.history.length - 1;
                root.currentFolder = url;
                fileListView.clearSelection();
            }

            function               refresh() {
                var temp           = root.currentFolder;
                root.currentFolder = "file:///";
                root.currentFolder = temp;
            }

            function               runFileSearch() {
                const query = searchField.text;
                if (!root.searchVisible || query.length === 0) {
                    SearchEngine.clearFileResults();
                    return;
                }

                const configuredRoots = Configs.search.fileDirs;
                const roots           = configuredRoots && configuredRoots.length > 0 ? configuredRoots : [root.currentFolder.toString().replace("file://", "")];
                const cacheKey        = [roots.join("|"), fileListView.folderHidden, root.nameFilters.join("|")].join("~");

                walker.roots          = roots;
                walker.maxDepth       = Configs.search.maxDepth;
                walker.showHidden     = fileListView.folderHidden;
                walker.nameFilters    = root.nameFilters;

                if (!walker.walking && (cacheKey !== root.walkedCacheKey || root.searchedEntries.length === 0)) {
                    root.walkedCacheKey = cacheKey;
                    walker.requestWalk();
                }

                SearchEngine.searchFilesAsync(root.searchedEntries, query);
            }

            function               toggleSearch() {
                root.searchVisible = !root.searchVisible;
                if (root.searchVisible)
                    searchField.forceActiveFocus();
                else
                    clearSearch();
            }

            color: ColorsService.m3Colors.m3Surface
            implicitHeight: 520
            implicitWidth: 800
            minimumSize: Qt.size(560, 400)
            title: root.title
            Component.onCompleted: {
                var home = StandardPaths.standardLocations(StandardPaths.HomeLocation)[0];
                navigateTo(home);
            }
            onClosed: fallbackLoader.activeAsync = false
            onSearchModeChanged: fileListView.clearSelection()

            TabNavigator {
                id: tabNav

                defaultItem: topAppBar.pathField
                scope: mainLayout
                Component.onCompleted: {
                    Qt.callLater(() => firstFocus());
                }
            }

            FolderListModel {
                id: folderModel

                folder: root.currentFolder
                nameFilters: root.nameFilters
                showDirsFirst: true
                showDotAndDotDot: false
                showFiles: !root.foldersOnly
                showHidden: fileListView.folderHidden
                onStatusChanged: {
                    if (status === FolderListModel.Ready)
                        topAppBar.isLoading = false;
                }
            }

            DirectoryWalker {
                id: walker
            }

            DebouncedValue {
                id: searchDebounce

                interval: 200
                value: root.searchVisible ? searchField.text : ""
                onDebouncedValueChanged: window.runFileSearch()
            }

            Connections {

                function onWalkFinished(entries) {
                    root.searchedEntries = entries;
                    if (root.searchVisible && searchField.text.length > 0)
                        window.runFileSearch();
                }

                target: walker
            }

            ColumnLayout {
                id: mainLayout

                anchors.fill: parent
                spacing: Appearance.spacing.small
                Keys.onBacktabPressed: tabNav.previous()
                Keys.onEnterPressed: window.acceptSelection()
                Keys.onReturnPressed: window.acceptSelection()
                Keys.onTabPressed: tabNav.next()

                TopAppBar {
                    id: topAppBar

                    Layout.fillWidth: true
                    canGoBack: root.historyIndex > 0
                    canGoForward: root.historyIndex < root.history.length - 1
                    canGoUp: root.currentFolder !== "file:///"
                    currentPath: root.currentFolder.toString().replace("file://", "")
                    onBackClicked: window.goBack()
                    onForwardClicked: window.goForward()
                    onPathEntered: path => window.navigateTo(path)
                    onRefreshClicked: {
                        isLoading = true;
                        window.refresh();
                        root.walkedCacheKey = "";
                        if (searchField.text.length > 0)
                            window.runFileSearch();
                    }
                    onSearchToggled: window.toggleSearch()
                    onUpClicked: window.goUp()
                }

                Rectangle {
                    id: searchBar

                    Layout.fillWidth: true
                    clip: true
                    color: ColorsService.m3Colors.m3SurfaceContainer
                    implicitHeight: root.searchVisible ? 52 : 0
                    visible: root.searchVisible
                    Behavior on implicitHeight {
                        NAnim {}
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Appearance.margin.normal
                        anchors.rightMargin: Appearance.margin.normal

                        Icon {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.medium
                            themedIcon: IconMap.search
                        }

                        MaterialTextField {
                            id: searchField

                            Layout.fillWidth: true
                            placeholderText: qsTr("Search files…")
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    event.accepted = true;
                                    window.toggleSearch();
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    spacing: 0

                    PlacesSidebar {
                        id: placesSidebar

                        Layout.fillHeight: true
                        Layout.preferredWidth: 200
                        onPlaceSelected: path => window.navigateTo(path)
                    }

                    FileListView {
                        id: fileListView

                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        folderHidden: root.showHidden
                        model: window.searchMode ? SearchEngine.fileResults : folderModel
                        selectFolder: root.selectFolder
                        onFileDoubleClicked: path => root.acceptFallbackSelection(path)
                        onFolderDoubleClicked: path => window.navigateTo(path)
                        onSelectionChanged: (fileName, filePath, fileSize, fileModified, isImage) => {
                            bottomBar.setFileName(fileName);
                            previewPanel.imageFileSelected = isImage;
                            previewPanel.selectedFilePath  = filePath;
                            previewPanel.fileSize          = fileSize;
                            previewPanel.fileModified      = fileModified;
                            previewPanel.fileName          = fileName;
                        }
                    }

                    Rectangle {
                        id: previewPanel

                        readonly property string fileModifiedText: FormatTimeUtils.formatFileDate(previewPanel.fileModified)

                        property var             fileModified
                        property string          fileName: ""
                        property int             fileSize: 0
                        property bool            imageFileSelected: false
                        property string          selectedFilePath: ""

                        Layout.fillHeight: true
                        Layout.preferredWidth: 200
                        color: ColorsService.m3Colors.m3SurfaceContainerHigh
                        visible: fileListView.hasSelection && !fileListView.currentIsFolder && imageFileSelected

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Appearance.margin.normal
                            spacing: Appearance.spacing.normal

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                color: ColorsService.m3Colors.m3OnSurface
                                font.bold: true
                                font.pixelSize: Appearance.fonts.size.normal
                                text: qsTr("Preview")
                            }

                            Item {
                                Layout.fillHeight: true
                                Layout.fillWidth: true

                                Image {
                                    anchors.centerIn: parent
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectFit
                                    height: Math.min(parent.height, implicitHeight)
                                    source: previewPanel.visible ? "file://" + previewPanel.selectedFilePath : ""
                                    sourceSize: Qt.size(400, 400)
                                    width: Math.min(parent.width, implicitWidth)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.spacing.small

                                StyledText {
                                    id: previewFileName

                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurface
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: previewPanel.fileName

                                    Tooltip {
                                        anchorItem: previewFileName
                                        enabled: previewFileName.truncated
                                        text: previewFileName.text
                                    }
                                }

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: FormatTimeUtils.formatSize(previewPanel.fileSize)
                                }

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: previewPanel.fileModifiedText
                                }
                            }
                        }
                    }
                }

                BottomActionBar {
                    id: bottomBar

                    Layout.fillWidth: true
                    hasSelection: fileListView.hasSelection || fileName.length > 0
                    nameFilters: root.nameFilters
                    selectFolder: root.selectFolder
                    onCancelClicked: fallbackLoader.activeAsync = false
                    onOpenClicked: window.acceptSelection()
                }
            }
        }
    }
}
