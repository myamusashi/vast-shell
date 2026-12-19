import QtQuick

Item {
    id: root

    Component.onCompleted: {
        root[config.loadingProp] = true;
        const request = new XMLHttpRequest();
        root[config.requestProp] = request;
        request.timeout = 30000;

        root.weatherLoaded = true;
        root.aqiLoaded = true;
        const age = Math.floor((Date.now() - (data.timestamp || 0)) / 60000);
        root.astronomyLoaded = true;

        let total = 0;
        total += 1;
        console.log("total", total);

        // a comment inside the run
        root.firstValue = 1;
        // comments and blank lines do not break the run
        root.secondLongerValue = 2;

        if (ready)
            root.ready = true;

        obj.first = obj.second = 1;

        for (const item of items) {
            item.counter = 0;
            item.longLabel = "x";
        }
    }

    function restoreFromCache(data: object): void {
        root.savedLatitude = data.latitude;
        root.savedLongitude = data.longitude;
        root.savedElevation = data.elevation;

        const restoredAt = Date.now();
        const ageInMinutes = Math.floor((Date.now() - (data.timestamp || 0)) / 60000);
        console.log(restoredAt, ageInMinutes);

        root.savedLatitude = Number(data.latitude);
        root.savedLongitude = Number(data.longitude);
    }
}