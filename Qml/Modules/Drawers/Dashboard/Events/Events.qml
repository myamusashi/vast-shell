pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Components.Input
import qs.Services.Theme
import qs.Core.Utils

WrapperRectangle {
    id: root

    readonly property var  holidayEntries: Configs.generals.showHolidays && root.selectedDate ? HolidayService.getHolidaysForDate(root.selectedDate) : []
    readonly property bool isDayEmpty: holidayEntries.length === 0 && todosForDate.length === 0
    readonly property var  todosForDate: {
        const isoDate = TodoService.isoDate(root.selectedDate);
        return TodoService.todos.filter(todo => todo && todo.date === isoDate);
    }

    property bool          addingTodo: false
    property string        pendingTodoText: ""
    property var           selectedDate: new Date()

    function               addTodo(): void {
        TodoService.add(root.pendingTodoText, root.selectedDate);
        root.pendingTodoText = "";
        root.addingTodo      = false;
    }

    Layout.fillHeight: true
    Layout.fillWidth: true
    color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.1)
    margin: Appearance.margin.normal
    radius: Appearance.rounding.normal
    onAddingTodoChanged: {
        if (!addingTodo)
            pendingTodoText = "";
        GlobalStates.isAddTodoListOpen = addingTodo;
    }

    ColumnLayout {
        id: content

        spacing: Appearance.spacing.normal

        RowLayout {
            Layout.fillWidth: true

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                text: Qt.formatDate(root.selectedDate, "d, MMMM yyyy")
                visible: !root.addingTodo
            }

            Loader {
                Layout.fillWidth: true
                active: root.addingTodo
                visible: active
                sourceComponent: FocusCage {
                    active: root.addingTodo && GlobalStates.keyboardFocusOwner === "addTodoList"
                    defaultFocus: addTodoField
                    implicitHeight: addTodoField.implicitHeight
                    owner: "addTodoList"

                    MaterialTextField {
                        id: addTodoField

                        anchors.fill: parent
                        placeholderText: qsTr("Add todo…")
                        text: root.pendingTodoText
                        Keys.onEscapePressed: root.addingTodo = false
                        onAccepted: root.addTodo()
                        onTextEdited: root.pendingTodoText = text
                    }
                }
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                backgroundRadius: Appearance.rounding.normal
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.name: "add"
                size: "small"
                tooltipText: root.addingTodo ? qsTr("Save todo") : qsTr("Add todo")
                onClicked: {
                    if (root.addingTodo) {
                        root.addTodo();
                        return;
                    }
                    root.addingTodo = true;
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root.holidayEntries.length > 0
            visible: active
            sourceComponent: ColumnLayout {
                spacing: Appearance.spacing.small

                Repeater {
                    model: root.holidayEntries
                    delegate: StyledRect {
                        id: holidayItem

                        required property var    modelData

                        readonly property string label: modelData.type ? `${modelData.name} (${modelData.type})` : modelData.name

                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3SurfaceContainerHigh
                        implicitHeight: holidayLabel.implicitHeight + Appearance.margin.small * 2
                        radius: Appearance.rounding.small

                        StyledText {
                            id: holidayLabel

                            anchors.fill: parent
                            anchors.margins: Appearance.margin.small
                            color: ColorsService.m3Colors.m3OnSurface
                            text: holidayItem.label
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }

        Loader {
            active: root.isDayEmpty
            visible: active
            sourceComponent: RowLayout {

                Icon {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.larger
                    themedIcon: IconMap.calendarMonth
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    text: qsTr("No events")
                }
            }
        }

        ListView {
            id: todoList

            Layout.fillHeight: true
            Layout.fillWidth: true
            cacheBuffer: 120
            clip: true
            spacing: Appearance.spacing.small
            model: ScriptModel {
                objectProp: "id"
                values: root.todosForDate
            }
            delegate: RowLayout {
                id: todoRow

                required property var modelData

                property bool         editing: false

                spacing: Appearance.spacing.small
                width: todoList.width
                Component.onDestruction: {
                    if (editing)
                        GlobalStates.isEditTodoListOpen = false;
                }
                onEditingChanged: GlobalStates.isEditTodoListOpen = editing

                Icon {
                    id: todoCheckbox

                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: todoRow.modelData.done ? IconMap.checkBox : IconMap.checkBoxOutlineBlank

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TodoService.toggle(todoRow.modelData.id)
                    }

                    Tooltip {
                        anchorItem: todoCheckbox
                        text: todoRow.modelData.done ? qsTr("Mark as incomplete") : qsTr("Mark as complete")
                    }
                }

                Loader {
                    Layout.fillWidth: true
                    sourceComponent: todoRow.editing ? editComponent : textComponent

                    Component {
                        id: textComponent

                        StyledText {
                            color: todoRow.modelData.done ? Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.5) : ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            text: todoRow.modelData.text
                            wrapMode: Text.WordWrap
                        }
                    }

                    Component {
                        id: editComponent

                        FocusCage {
                            active: todoRow.editing && GlobalStates.keyboardFocusOwner === "editTodoList"
                            defaultFocus: editTodoField
                            implicitHeight: editTodoField.implicitHeight
                            owner: "editTodoList"

                            MaterialTextField {
                                id: editTodoField

                                anchors.fill: parent
                                placeholderText: qsTr("Edit todo…")
                                text: todoRow.modelData.text
                                Keys.onEscapePressed: todoRow.editing = false
                                onAccepted: {
                                    TodoService.update(todoRow.modelData.id, text);
                                    todoRow.editing = false;
                                }
                            }
                        }
                    }
                }

                FloatingButton {
                    Layout.alignment: Qt.AlignVCenter
                    backgroundRadius: Appearance.rounding.normal
                    icon.color: ColorsService.m3Colors.m3OnSurface
                    icon.name: "edit"
                    size: "small"
                    tooltipText: qsTr("Edit todo")
                    onClicked: todoRow.editing = true
                }

                FloatingButton {
                    Layout.alignment: Qt.AlignVCenter
                    backgroundRadius: Appearance.rounding.normal
                    icon.color: ColorsService.m3Colors.m3OnSurface
                    icon.name: "delete"
                    size: "small"
                    tooltipText: qsTr("Delete todo")
                    onClicked: TodoService.remove(todoRow.modelData.id)
                }
            }
        }
    }
}
