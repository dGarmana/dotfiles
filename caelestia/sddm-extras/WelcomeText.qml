// sddm-extras weather card: replaces the theme's "Good afternoon <user>" with the last fetched weather.
// Data: ../config/welcome.json, written by /usr/local/bin/sddm-weather (root timer). Falls back to the
// original greeting if the file is missing or unreadable. Re-read every minute so it fills in once Wi-Fi is up.
import QtQuick

Item {
    id: topLeftRect

    property string welcomeString
    property string username
    property string icon: ""
    property string line1: ""
    property string aqiLine: ""
    property string line2: ""

    function greeting() {
        var hour = new Date().getHours();
        if (hour >= 20 || hour < 4)
            welcomeString = "Good night";
        else if (hour >= 4 && hour < 10)
            welcomeString = "Good morning";
        else
            welcomeString = "Good afternoon";
        icon = "";
        line1 = welcomeString;
        aqiLine = "";
        line2 = username;
    }

    function load() {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../config/welcome.json"));
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                var d = JSON.parse(xhr.responseText);
                var when = new Date(d.time * 1000);
                var ageMin = (Date.now() - when.getTime()) / 60000;
                icon = d.icon || "";
                line1 = d.line1;
                aqiLine = d.aqi !== undefined ? "AQI " + d.aqi + "  ·  " + d.aqiLabel : "";
                var stamp = ageMin > 1440 ? Qt.formatDateTime(when, "d MMM") : Qt.formatDateTime(when, "HH:mm");
                line2 = d.place + (ageMin > 60 ? "  ·  as of " + stamp : "");
            } catch (e) {
                greeting();
            }
        };
        xhr.send();
    }

    Component.onCompleted: {
        greeting();
        load();
    }

    Column {
        anchors.centerIn: parent
        spacing: 4

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Text {
                visible: topLeftRect.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: topLeftRect.icon
                color: config.primary
                font.family: "Material Symbols Rounded"
                font.pixelSize: 46
            }

            Text {
                renderType: Text.NativeRendering
                anchors.verticalCenter: parent.verticalCenter
                text: topLeftRect.line1
                color: config.text
                font.family: "Rubik"
                font.pixelSize: topLeftRect.icon !== "" ? 34 : 38
            }
        }

        Text {
            visible: topLeftRect.aqiLine !== ""
            renderType: Text.NativeRendering
            width: 370
            text: topLeftRect.aqiLine
            color: config.text
            opacity: 0.85
            font.family: "Rubik"
            font.pixelSize: 19
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            renderType: Text.NativeRendering
            width: 370
            text: topLeftRect.line2
            color: config.primary
            font.family: "Rubik"
            font.pixelSize: 19
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: topLeftRect.load()
    }
}
