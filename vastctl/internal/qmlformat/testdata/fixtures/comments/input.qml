// Copyright (c) 2026 the qmlformat-rs authors
// SPDX-License-Identifier: MIT

/*
 * A block comment that documents the object below.
 */

import QtQuick

/*
 * Doc-style description of the root object.
 */
Item {
    id: root

    // a comment between members inside one group
    property string title: "hello" // a trailing comment

    /* another
     * multi-line comment
     */
    required property var model

    property int count: 0

    // The comment below mentions property, signal and function as words only.
    property string keywords: "property signal function"

    signal changed // trailing comment on a signal

    function describe(): string {
        // the word property appears here too
        return "property signal function";
    }

    // trailing comment before the closing brace
}