// sddm-extras weather card: replaces the theme's "Good afternoon <user>" with the last fetched weather,
// laid out like Caelestia's lock screen weather card (description / big temp + icon / feels like / AQI / high-low).
// Data: ../config/welcome.json, written by /usr/local/bin/sddm-weather (root timer). Falls back to the
// original greeting if the file is missing or unreadable. Re-read every minute so it fills in once Wi-Fi is up.
import QtQuick

Item {
    id: topLeftRect

    property string welcomeString
    property string username
    property var w: null   // parsed welcome.json, null = show the greeting
    property string stamp: ""

    function greeting() {
        var hour = new Date().getHours();
        if (hour >= 20 || hour < 4)
            welcomeString = "Good night";
        else if (hour >= 4 && hour < 10)
            welcomeString = "Good morning";
        else
            welcomeString = "Good afternoon";
    }

    function load() {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../config/welcome.json"));
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                var d = JSON.parse(xhr.responseText);
                if (!d.temp)
                    throw "old format";
                var when = new Date(d.time * 1000);
                var ageMin = (Date.now() - when.getTime()) / 60000;
                stamp = ageMin > 60 ? "as of " + Qt.formatDateTime(when, ageMin > 1440 ? "d MMM" : "HH:mm") : "";
                w = d;
            } catch (e) {
                w = null;
                greeting();
            }
        };
        xhr.send();
    }

    Component.onCompleted: {
        greeting();
        load();
    }

    // Fallback: the theme's original greeting
    Text {
        visible: topLeftRect.w === null
        renderType: Text.NativeRendering
        width: 370
        anchors.centerIn: parent
        text: "<span style='color:" + config.text + ";'>" + topLeftRect.welcomeString + " </span><span style='color:" + config.primary + ";'>" + topLeftRect.username + "</span>"
        textFormat: Text.RichText
        wrapMode: Text.WordWrap
        font.family: "Rubik"
        font.pixelSize: 40
        horizontalAlignment: Text.AlignHCenter
    }

    Column {
        visible: topLeftRect.w !== null
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            renderType: Text.NativeRendering
            text: topLeftRect.w ? topLeftRect.w.desc : ""
            color: config.text
            opacity: 0.8
            font.family: "Rubik"
            font.pixelSize: 18
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12

            Text {
                anchors.verticalCenter: parent.verticalCenter
                renderType: Text.NativeRendering
                text: topLeftRect.w ? topLeftRect.w.temp : ""
                color: config.secondary
                font.family: "Rubik"
                font.pixelSize: 54
                font.weight: Font.DemiBold
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: topLeftRect.w ? topLeftRect.w.icon : ""
                color: config.tertiary
                font.family: "Material Symbols Rounded"
                font.pixelSize: 54
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            renderType: Text.NativeRendering
            text: topLeftRect.w ? "Feels like " + topLeftRect.w.feels : ""
            color: config.text
            opacity: 0.8
            font.family: "Rubik"
            font.pixelSize: 17
        }

        Text {
            visible: topLeftRect.w !== null && topLeftRect.w.aqi !== undefined
            anchors.horizontalCenter: parent.horizontalCenter
            renderType: Text.NativeRendering
            text: topLeftRect.w && topLeftRect.w.aqi !== undefined ? "AQI " + topLeftRect.w.aqi + " • " + topLeftRect.w.aqiLabel : ""
            color: config.text
            opacity: 0.8
            font.family: "Rubik"
            font.pixelSize: 17
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            renderType: Text.NativeRendering
            text: topLeftRect.w ? "High " + topLeftRect.w.high + " • Low " + topLeftRect.w.low + (topLeftRect.stamp ? "  ·  " + topLeftRect.stamp : "") : ""
            color: config.text
            opacity: 0.65
            font.family: "Rubik"
            font.pixelSize: 15
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: topLeftRect.load()
    }
}
