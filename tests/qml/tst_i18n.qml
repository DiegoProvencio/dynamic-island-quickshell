import QtQuick
import QtTest
import "../../qml/i18n.js" as I18n

TestCase {
    name: "I18n"

    function test_resolve() {
        compare(I18n.resolve("auto", "es_ES"), "es")
        compare(I18n.resolve("auto", "es_MX"), "es")
        compare(I18n.resolve("auto", "en_US"), "en")
        // A language the island does not speak, and no locale at all.
        compare(I18n.resolve("auto", "de_DE"), "en")
        compare(I18n.resolve("auto", "C"), "en")
        compare(I18n.resolve(undefined, undefined), "en")
        // Asked for, whatever the system says.
        compare(I18n.resolve("en", "es_ES"), "en")
        compare(I18n.resolve("es", "en_GB"), "es")
        compare(I18n.resolve("xx", "es_ES"), "en")
    }

    function test_translate() {
        compare(I18n.translate("en", "Disconnect", []), "Disconnect")
        compare(I18n.translate("es", "Disconnect", []), "Desconectar")
        compare(I18n.translate("es", "Not in the table", []), "Not in the table")
        compare(I18n.translate("xx", "Disconnect"), "Disconnect")
        compare(I18n.translate("en", "%1%", [62]), "62%")
        compare(I18n.translate("es", "%1%", [62]), "62 %")
        compare(I18n.translate("es", "Left %1% · right %2%", [80, 62]), "Izquierdo 80 % · derecho 62 %")
        // Text that comes from outside is not a pattern.
        compare(I18n.translate("en", "Password for %1", ["a$&b"]), "Password for a$&b")
    }

    function test_dates() {
        compare(I18n.localeName("es", "es_MX"), "es_ES")
        compare(I18n.localeName("en", "en_US"), "en_US")
        compare(I18n.localeName("en", "de_DE"), "en_GB")
        const day = new Date(2026, 11, 12)
        const spell = language => day.toLocaleDateString(Qt.locale(I18n.localeName(language, "")),
            I18n.translate(language, "dddd, d MMMM", []))
        compare(spell("es"), "sábado, 12 de diciembre")
        compare(spell("en"), "Saturday, 12 December")
        for (const language of I18n.languages)
            compare(I18n.weekdays[language].length, 7)
    }
}
