#!/usr/bin/env python3
"""
jac8227l_theme.py - additions to the TWRP 9.0 landscape theme for the Jancar JCAC10003 (AC8227L), the same features
as tools/twrp/ujc201/ujc201_theme.py of the UJC201 TWRP, laid out for the landscape_mdpi theme (800 x 480, scaled by
TWRP to the 1024 x 600 panel):

  - Advanced: "Vehicle / MCU dashboard", MCU info, keys (learn, show / test), USB host / PC mode. The scripts run
    through action_page + terminalcommand, so their output shows in the console.
  - Page "jac_vehicle" (dashboard): CPU temperature, ACC / handbrake / lights, MCU firmware and clock, last key and
    key table. Values = system properties jac.<name> set by /sbin/jacfix, read with %property.jac.<name>%
    (DataManager::GetValue handles "property." in TWRP 9.0: no patch of the TWRP binary).
  - Status bar, right side: %property.jac.car% (ACC, handbrake, lights); /etc/jacfix_carstatus tells jacfix to keep
    the left line to the CPU temperature.
  - Texts in the 19 languages of this TWRP image (gui/theme/common/languages, TW_EXTRA_LANGUAGES false): string ids
    jac_*, English default in the theme ({@id=text}).

Not taken from the UJC201 (no equivalent on the JCAC10003): "Power info (Vin / CPU)" (no input voltage probe known on
this board), the boot 32 MiB zips (BOOTIMG is 16 MiB, the boot image fits).
Idempotent: blocks between markers are replaced on each run.
"""
import os
import re

ADV_ANCHOR = '''			<listbox style="advanced_listbox">
				<placement x="%center_x%" y="%row2_y%" w="%content_half_width%" h="%fileselector_install_height%"/>
'''
BEGIN, END = '<!-- JAC8227L begin -->', '<!-- JAC8227L end -->'
S = '/sbin'

# id -> English; the theme uses {@id=English}, the language files get the translations below
EN = {
    'jac_vehicle_btn': 'Vehicle / MCU dashboard',
    'jac_mcuinfo_btn': 'MCU info (firmware version)',
    'jac_keys_learn_btn': 'Keys: learn (front panel / steering wheel)',
    'jac_keys_show_btn': 'Keys: show / test',
    'jac_usb_host_btn': 'USB: host mode (USB drive)',
    'jac_usb_pc_btn': 'USB: PC mode (ADB / MTP)',
    'jac_vehicle_hdr': 'Vehicle / MCU',
    'jac_vehicle_sub': 'Live data: Jancar MCU (/dev/ttyMT1)',
    'jac_cpu_temp': 'CPU TEMPERATURE',
    'jac_vehicle': 'VEHICLE',
    'jac_ignition': 'Ignition (ACC)',
    'jac_handbrake': 'Handbrake',
    'jac_lights': 'Lights (ILL)',
    'jac_mcu_fw': 'MCU FIRMWARE',
    'jac_mcu_clock': 'MCU clock at boot: %property.jac.mcutime%',
    'jac_frames': 'Frames received: %property.jac.frames%',
    'jac_keys_hdr': 'KEYS',
    'jac_last_key': 'Last key',
    'jac_keymap': 'Keys in the table: %property.jac.keymap%',
    'jac_learn': 'Learn',
    'jac_table': 'Table',
    'jac_keys_toggle_btn': 'Keys: steering wheel on / off',
    'jac_keys_reset_btn': 'Keys: reset to the default table',
}
ORDER = list(EN)

# translations, in the order of ORDER (the TWRP language codes of gui/theme/common/languages)
TR = {
    'cz': ['Vozidlo / přehled MCU', 'Informace o MCU (verze firmwaru)', 'Tlačítka: učení (panel / volant)',
           'Tlačítka: zobrazit / test', 'USB: režim hostitele (USB disk)', 'USB: režim PC (ADB / MTP)',
           'Vozidlo / MCU', 'Živá data: MCU Jancar (/dev/ttyMT1)', 'TEPLOTA CPU', 'VOZIDLO', 'Zapalování (ACC)',
           'Ruční brzda', 'Světla (ILL)', 'FIRMWARE MCU', 'Hodiny MCU při startu: %property.jac.mcutime%',
           'Přijaté rámce: %property.jac.frames%', 'TLAČÍTKA', 'Poslední tlačítko',
           'Tlačítka v tabulce: %property.jac.keymap%', 'Učit', 'Tabulka',
           'Tlačítka: volant zap. / vyp.', 'Tlačítka: obnovit výchozí tabulku'],
    'de': ['Fahrzeug / MCU-Übersicht', 'MCU-Info (Firmware-Version)', 'Tasten: anlernen (Front / Lenkrad)',
           'Tasten: anzeigen / testen', 'USB: Host-Modus (USB-Stick)', 'USB: PC-Modus (ADB / MTP)',
           'Fahrzeug / MCU', 'Live-Daten: Jancar-MCU (/dev/ttyMT1)', 'CPU-TEMPERATUR', 'FAHRZEUG', 'Zündung (ACC)',
           'Handbremse', 'Licht (ILL)', 'MCU-FIRMWARE', 'MCU-Uhr beim Start: %property.jac.mcutime%',
           'Empfangene Frames: %property.jac.frames%', 'TASTEN', 'Letzte Taste',
           'Tasten in der Tabelle: %property.jac.keymap%', 'Anlernen', 'Tabelle',
           'Tasten: Lenkrad ein / aus', 'Tasten: Standardtabelle wiederherstellen'],
    'el': ['Πίνακας οχήματος / MCU', 'Πληροφορίες MCU (έκδοση υλικολογισμικού)', 'Πλήκτρα: εκμάθηση (πρόσοψη / τιμόνι)',
           'Πλήκτρα: προβολή / δοκιμή', 'USB: λειτουργία host (στικάκι USB)', 'USB: λειτουργία PC (ADB / MTP)',
           'Όχημα / MCU', 'Ζωντανά δεδομένα: MCU Jancar (/dev/ttyMT1)', 'ΘΕΡΜΟΚΡΑΣΙΑ CPU', 'ΟΧΗΜΑ', 'Ανάφλεξη (ACC)',
           'Χειρόφρενο', 'Φώτα (ILL)', 'ΥΛΙΚΟΛΟΓΙΣΜΙΚΟ MCU', 'Ρολόι MCU κατά την εκκίνηση: %property.jac.mcutime%',
           'Ληφθέντα πλαίσια: %property.jac.frames%', 'ΠΛΗΚΤΡΑ', 'Τελευταίο πλήκτρο',
           'Πλήκτρα στον πίνακα: %property.jac.keymap%', 'Εκμάθηση', 'Πίνακας',
           'Πλήκτρα: τιμόνι ενεργό / ανενεργό', 'Πλήκτρα: επαναφορά προεπιλεγμένου πίνακα'],
    'es': ['Panel vehículo / MCU', 'Info MCU (versión del firmware)', 'Teclas: aprender (frontal / volante)',
           'Teclas: mostrar / probar', 'USB: modo host (memoria USB)', 'USB: modo PC (ADB / MTP)',
           'Vehículo / MCU', 'Datos en vivo: MCU Jancar (/dev/ttyMT1)', 'TEMPERATURA CPU', 'VEHÍCULO',
           'Contacto (ACC)', 'Freno de mano', 'Luces (ILL)', 'FIRMWARE MCU',
           'Reloj MCU al arrancar: %property.jac.mcutime%', 'Tramas recibidas: %property.jac.frames%', 'TECLAS',
           'Última tecla', 'Teclas en la tabla: %property.jac.keymap%', 'Aprender', 'Tabla',
           'Teclas: volante activado / desactivado', 'Teclas: restablecer la tabla predeterminada'],
    'fr': ['Tableau de bord véhicule / MCU', 'Infos MCU (version du firmware)', 'Touches : apprentissage (façade / volant)',
           'Touches : afficher / tester', 'USB : mode hôte (clé USB)', 'USB : mode PC (ADB / MTP)',
           'Véhicule / MCU', 'Données en direct : MCU Jancar (/dev/ttyMT1)', 'TEMPÉRATURE CPU', 'VÉHICULE',
           'Contact (ACC)', 'Frein à main', 'Feux (ILL)', 'FIRMWARE MCU',
           'Horloge MCU au démarrage : %property.jac.mcutime%', 'Trames reçues : %property.jac.frames%', 'TOUCHES',
           'Dernière touche', 'Touches dans la table : %property.jac.keymap%', 'Apprendre', 'Table',
           'Touches : volant activé / désactivé', 'Touches : revenir à la table par défaut'],
    'hu': ['Jármű / MCU áttekintés', 'MCU-infó (firmware verzió)', 'Gombok: betanítás (előlap / kormány)',
           'Gombok: megjelenítés / teszt', 'USB: gazda mód (pendrive)', 'USB: PC mód (ADB / MTP)',
           'Jármű / MCU', 'Élő adatok: Jancar MCU (/dev/ttyMT1)', 'CPU-HŐMÉRSÉKLET', 'JÁRMŰ', 'Gyújtás (ACC)',
           'Kézifék', 'Világítás (ILL)', 'MCU FIRMWARE', 'MCU óra indításkor: %property.jac.mcutime%',
           'Fogadott keretek: %property.jac.frames%', 'GOMBOK', 'Utolsó gomb',
           'Gombok a táblázatban: %property.jac.keymap%', 'Betanítás', 'Táblázat',
           'Gombok: kormány be / ki', 'Gombok: alapértelmezett táblázat visszaállítása'],
    'id': ['Dasbor kendaraan / MCU', 'Info MCU (versi firmware)', 'Tombol: pelajari (panel depan / setir)',
           'Tombol: tampilkan / uji', 'USB: mode host (flashdisk)', 'USB: mode PC (ADB / MTP)',
           'Kendaraan / MCU', 'Data langsung: MCU Jancar (/dev/ttyMT1)', 'SUHU CPU', 'KENDARAAN', 'Kontak (ACC)',
           'Rem tangan', 'Lampu (ILL)', 'FIRMWARE MCU', 'Jam MCU saat boot: %property.jac.mcutime%',
           'Frame diterima: %property.jac.frames%', 'TOMBOL', 'Tombol terakhir',
           'Tombol dalam tabel: %property.jac.keymap%', 'Pelajari', 'Tabel',
           'Tombol: setir aktif / nonaktif', 'Tombol: kembalikan tabel bawaan'],
    'it': ['Cruscotto veicolo / MCU', 'Info MCU (versione firmware)', 'Tasti: apprendimento (frontale / volante)',
           'Tasti: mostra / prova', 'USB: modalità host (chiavetta USB)', 'USB: modalità PC (ADB / MTP)',
           'Veicolo / MCU', 'Dati in tempo reale: MCU Jancar (/dev/ttyMT1)', 'TEMPERATURA CPU', 'VEICOLO',
           'Accensione (ACC)', 'Freno a mano', 'Luci (ILL)', 'FIRMWARE MCU',
           "Orologio MCU all'avvio: %property.jac.mcutime%", 'Frame ricevuti: %property.jac.frames%', 'TASTI',
           'Ultimo tasto', 'Tasti nella tabella: %property.jac.keymap%', 'Apprendi', 'Tabella',
           'Tasti: volante attivato / disattivato', 'Tasti: ripristina la tabella predefinita'],
    'nl': ['Voertuig / MCU-dashboard', 'MCU-info (firmwareversie)', 'Toetsen: aanleren (front / stuur)',
           'Toetsen: tonen / testen', 'USB: hostmodus (USB-stick)', 'USB: pc-modus (ADB / MTP)',
           'Voertuig / MCU', 'Live gegevens: Jancar-MCU (/dev/ttyMT1)', 'CPU-TEMPERATUUR', 'VOERTUIG',
           'Contact (ACC)', 'Handrem', 'Verlichting (ILL)', 'MCU-FIRMWARE',
           'MCU-klok bij opstarten: %property.jac.mcutime%', 'Ontvangen frames: %property.jac.frames%', 'TOETSEN',
           'Laatste toets', 'Toetsen in de tabel: %property.jac.keymap%', 'Aanleren', 'Tabel',
           'Toetsen: stuur aan / uit', 'Toetsen: standaardtabel herstellen'],
    'pl': ['Pojazd / panel MCU', 'Informacje o MCU (wersja firmware)', 'Przyciski: nauka (panel / kierownica)',
           'Przyciski: pokaż / testuj', 'USB: tryb hosta (pendrive)', 'USB: tryb PC (ADB / MTP)',
           'Pojazd / MCU', 'Dane na żywo: MCU Jancar (/dev/ttyMT1)', 'TEMPERATURA CPU', 'POJAZD', 'Zapłon (ACC)',
           'Hamulec ręczny', 'Światła (ILL)', 'FIRMWARE MCU', 'Zegar MCU przy starcie: %property.jac.mcutime%',
           'Odebrane ramki: %property.jac.frames%', 'PRZYCISKI', 'Ostatni przycisk',
           'Przyciski w tabeli: %property.jac.keymap%', 'Naucz', 'Tabela',
           'Przyciski: kierownica wł. / wył.', 'Przyciski: przywróć domyślną tabelę'],
    'pt_BR': ['Painel veículo / MCU', 'Info MCU (versão do firmware)', 'Teclas: aprender (frontal / volante)',
              'Teclas: mostrar / testar', 'USB: modo host (pendrive)', 'USB: modo PC (ADB / MTP)',
              'Veículo / MCU', 'Dados ao vivo: MCU Jancar (/dev/ttyMT1)', 'TEMPERATURA DA CPU', 'VEÍCULO',
              'Ignição (ACC)', 'Freio de mão', 'Luzes (ILL)', 'FIRMWARE DA MCU',
              'Relógio da MCU na inicialização: %property.jac.mcutime%', 'Quadros recebidos: %property.jac.frames%',
              'TECLAS', 'Última tecla', 'Teclas na tabela: %property.jac.keymap%', 'Aprender', 'Tabela',
           'Teclas: volante ligado / desligado', 'Teclas: restaurar a tabela padrão'],
    'pt_PT': ['Painel veículo / MCU', 'Info MCU (versão do firmware)', 'Teclas: aprender (frontal / volante)',
              'Teclas: mostrar / testar', 'USB: modo anfitrião (pen USB)', 'USB: modo PC (ADB / MTP)',
              'Veículo / MCU', 'Dados em tempo real: MCU Jancar (/dev/ttyMT1)', 'TEMPERATURA DA CPU', 'VEÍCULO',
              'Ignição (ACC)', 'Travão de mão', 'Luzes (ILL)', 'FIRMWARE DA MCU',
              'Relógio da MCU no arranque: %property.jac.mcutime%', 'Tramas recebidas: %property.jac.frames%',
              'TECLAS', 'Última tecla', 'Teclas na tabela: %property.jac.keymap%', 'Aprender', 'Tabela',
           'Teclas: volante ligado / desligado', 'Teclas: repor a tabela predefinida'],
    'ru': ['Автомобиль / панель MCU', 'Сведения о MCU (версия прошивки)', 'Кнопки: обучение (панель / руль)',
           'Кнопки: показать / проверить', 'USB: режим хоста (флешка)', 'USB: режим ПК (ADB / MTP)',
           'Автомобиль / MCU', 'Данные в реальном времени: MCU Jancar (/dev/ttyMT1)', 'ТЕМПЕРАТУРА CPU', 'АВТОМОБИЛЬ',
           'Зажигание (ACC)', 'Стояночный тормоз', 'Фары (ILL)', 'ПРОШИВКА MCU',
           'Часы MCU при запуске: %property.jac.mcutime%', 'Принято кадров: %property.jac.frames%', 'КНОПКИ',
           'Последняя кнопка', 'Кнопок в таблице: %property.jac.keymap%', 'Обучить', 'Таблица',
           'Кнопки: руль вкл. / выкл.', 'Кнопки: вернуть таблицу по умолчанию'],
    'sk': ['Vozidlo / prehľad MCU', 'Informácie o MCU (verzia firmvéru)', 'Tlačidlá: učenie (panel / volant)',
           'Tlačidlá: zobraziť / test', 'USB: režim hostiteľa (USB kľúč)', 'USB: režim PC (ADB / MTP)',
           'Vozidlo / MCU', 'Živé údaje: MCU Jancar (/dev/ttyMT1)', 'TEPLOTA CPU', 'VOZIDLO', 'Zapaľovanie (ACC)',
           'Ručná brzda', 'Svetlá (ILL)', 'FIRMVÉR MCU', 'Hodiny MCU pri štarte: %property.jac.mcutime%',
           'Prijaté rámce: %property.jac.frames%', 'TLAČIDLÁ', 'Posledné tlačidlo',
           'Tlačidlá v tabuľke: %property.jac.keymap%', 'Naučiť', 'Tabuľka',
           'Tlačidlá: volant zap. / vyp.', 'Tlačidlá: obnoviť predvolenú tabuľku'],
    'sl': ['Vozilo / pregled MCU', 'Podatki o MCU (različica vdelane programske opreme)', 'Tipke: učenje (plošča / volan)',
           'Tipke: prikaz / preizkus', 'USB: način gostitelja (ključek USB)', 'USB: način PC (ADB / MTP)',
           'Vozilo / MCU', 'Podatki v živo: MCU Jancar (/dev/ttyMT1)', 'TEMPERATURA CPE', 'VOZILO', 'Kontakt (ACC)',
           'Ročna zavora', 'Luči (ILL)', 'PROGRAMSKA OPREMA MCU', 'Ura MCU ob zagonu: %property.jac.mcutime%',
           'Prejeti okvirji: %property.jac.frames%', 'TIPKE', 'Zadnja tipka',
           'Tipke v tabeli: %property.jac.keymap%', 'Nauči', 'Tabela',
           'Tipke: volan vklop / izklop', 'Tipke: ponastavi privzeto tabelo'],
    'sv': ['Fordon / MCU-översikt', 'MCU-info (firmwareversion)', 'Knappar: lär in (front / ratt)',
           'Knappar: visa / testa', 'USB: värdläge (USB-minne)', 'USB: PC-läge (ADB / MTP)',
           'Fordon / MCU', 'Livedata: Jancar-MCU (/dev/ttyMT1)', 'CPU-TEMPERATUR', 'FORDON', 'Tändning (ACC)',
           'Handbroms', 'Belysning (ILL)', 'MCU-FIRMWARE', 'MCU-klocka vid start: %property.jac.mcutime%',
           'Mottagna ramar: %property.jac.frames%', 'KNAPPAR', 'Senaste knapp',
           'Knappar i tabellen: %property.jac.keymap%', 'Lär in', 'Tabell',
           'Knappar: ratt på / av', 'Knappar: återställ standardtabellen'],
    'tr': ['Araç / MCU paneli', 'MCU bilgisi (yazılım sürümü)', 'Tuşlar: öğret (ön panel / direksiyon)',
           'Tuşlar: göster / test et', 'USB: ana makine modu (USB bellek)', 'USB: PC modu (ADB / MTP)',
           'Araç / MCU', 'Canlı veri: Jancar MCU (/dev/ttyMT1)', 'CPU SICAKLIĞI', 'ARAÇ', 'Kontak (ACC)',
           'El freni', 'Farlar (ILL)', 'MCU YAZILIMI', 'Açılışta MCU saati: %property.jac.mcutime%',
           'Alınan çerçeveler: %property.jac.frames%', 'TUŞLAR', 'Son tuş',
           'Tablodaki tuşlar: %property.jac.keymap%', 'Öğret', 'Tablo',
           'Tuşlar: direksiyon açık / kapalı', 'Tuşlar: varsayılan tabloya sıfırla'],
    'uk': ['Автомобіль / панель MCU', 'Відомості про MCU (версія прошивки)', 'Кнопки: навчання (панель / кермо)',
           'Кнопки: показати / перевірити', 'USB: режим хоста (флешка)', 'USB: режим ПК (ADB / MTP)',
           'Автомобіль / MCU', 'Дані в реальному часі: MCU Jancar (/dev/ttyMT1)', 'ТЕМПЕРАТУРА CPU', 'АВТОМОБІЛЬ',
           'Запалювання (ACC)', 'Стоянкове гальмо', 'Фари (ILL)', 'ПРОШИВКА MCU',
           'Годинник MCU під час запуску: %property.jac.mcutime%', 'Отримано кадрів: %property.jac.frames%', 'КНОПКИ',
           'Остання кнопка', 'Кнопок у таблиці: %property.jac.keymap%', 'Навчити', 'Таблиця',
           'Кнопки: кермо увімк. / вимк.', 'Кнопки: повернути типову таблицю'],
}


def t(i):
    """reference to a translated string in the theme"""
    return '{@%s=%s}' % (i, EN[i])


def term_actions(cmd, title, back, ind):
    """script output in the console: action_page + terminalcommand"""
    p = '\t' * ind
    return ''.join('%s<action function="%s">%s</action>\n' % (p, f, v) for f, v in [
        ('set', 'tw_back=' + back), ('set', 'tw_has_action2=0'), ('set', 'tw_has_cancel=0'),
        ('set', 'tw_action=terminalcommand'), ('set', 'tw_action_param=' + cmd),
        ('set', 'tw_action_text1=' + title), ('set', 'tw_action_text2='),
        ('set', 'tw_complete_text1=' + title), ('page', 'action_page')])


def term_item(sid, cmd):
    return ('\t\t\t\t<listitem name="%s">\n\t\t\t\t\t<actions>\n%s\t\t\t\t\t</actions>\n\t\t\t\t</listitem>\n'
            % (t(sid), term_actions(cmd, t(sid), 'advanced', 6)))


def adv_block():
    s = '\t\t\t\t' + BEGIN + '\n'
    s += ('\t\t\t\t<listitem name="%s">\n\t\t\t\t\t<action function="page">jac_vehicle</action>\n'
          '\t\t\t\t</listitem>\n' % t('jac_vehicle_btn'))
    s += term_item('jac_mcuinfo_btn', S + '/mcuinfo')
    s += term_item('jac_keys_learn_btn', S + '/wheelkeys learn')
    s += term_item('jac_keys_show_btn', S + '/wheelkeys show')
    s += term_item('jac_keys_toggle_btn', S + '/wheelkeys toggle')
    s += term_item('jac_keys_reset_btn', S + '/wheelkeys reset')
    s += term_item('jac_usb_host_btn', S + '/usbmode host')
    s += term_item('jac_usb_pc_btn', S + '/usbmode device')
    return s + '\t\t\t\t' + END + '\n'


# ------------------------------------------------------------------ dashboard page (theme coordinates 800 x 480)
CARD, TRACK, ACC, GREEN, AMBER, RED, GREY, WHITE = '#262626', '#3A3A3A', '#0090CA', '#4CAF50', '#FFB300', '#F44336', '#9E9E9E', '#EEEEEE'


def fill(x, y, w, h, col, cond=''):
    return '\t\t\t<fill color="%s">%s<placement x="%d" y="%d" w="%d" h="%d"/></fill>\n' % (col, cond, x, y, w, h)


def text(x, y, s, font='font_m', col=WHITE, pl=0):
    return ('\t\t\t<text color="%s"><font resource="%s"/><placement x="%d" y="%d" placement="%d"/><text>%s</text></text>\n'
            % (col, font, x, y, pl, s))


def cond(var, val, op=None):
    return '<condition var1="%s"%s var2="%s"/>' % (var, ' op="%s"' % op if op else '', val)


def gauge(x, y, var, colors, labels):
    """10 segments: segment k is lit when property.jac.<var> > k (jacfix writes 0..10)"""
    s = ''
    for k in range(10):
        sx = x + k * 34
        s += fill(sx, y, 30, 16, TRACK)
        s += fill(sx, y, 30, 16, colors[k], cond('property.jac.' + var, k, '&gt;'))
    s += text(x, y + 22, labels[0], 'font_s', GREY)
    s += text(x + 168, y + 22, labels[1], 'font_s', GREY, 5)
    s += text(x + 336, y + 22, labels[2], 'font_s', GREY, 1)
    return s


def pill(x, y, label, var, on_col):
    s = text(x, y + 8, label, 'font_m')
    px = x + 218
    s += fill(px, y, 128, 32, TRACK)
    s += fill(px, y, 128, 32, on_col, cond('property.jac.' + var, 'ON'))
    s += text(px + 64, y + 16, '%property.jac.' + var + '%', 'font_m', WHITE, 4)
    return s


def button(x, y, w, h, label, cmd, title):
    return ('\t\t\t<button>\n\t\t\t\t<placement x="%d" y="%d" w="%d" h="%d"/>\n\t\t\t\t<fill color="%s"/>\n'
            '\t\t\t\t<highlight color="%%highlight_color%%"/>\n\t\t\t\t<font resource="font_m" color="#FFFFFF"/>\n'
            '\t\t\t\t<text>%s</text>\n\t\t\t\t<actions>\n%s\t\t\t\t</actions>\n\t\t\t</button>\n'
            % (x, y, w, h, ACC, label, term_actions(cmd, title, 'jac_vehicle', 5)))


def dash_page():
    p = '\t\t<page name="jac_vehicle">\n\t\t\t<template name="page"/>\n'
    p += text(60, 24, t('jac_vehicle_hdr'), 'font_l')
    p += text(60, 52, t('jac_vehicle_sub'), 'font_s', GREY)
    Y1, H1, Y2, H2, W = 80, 162, 252, 180, 370
    # CPU
    x = 20
    p += fill(x, Y1, W, H1, CARD)
    p += text(x + 12, Y1 + 10, t('jac_cpu_temp'), 'font_s', ACC)
    p += text(x + 12, Y1 + 30, '%property.jac.cpu% °C', 'jac_xl')
    p += text(x + 12, Y1 + 80, 'AC8227L · thermal_zone0', 'font_s', GREY)
    p += gauge(x + 12, Y1 + 106, 'cpuseg', [GREEN] * 5 + [AMBER] * 3 + [RED] * 2, ['30', '60', '90 °C'])
    # vehicle
    x = 410
    p += fill(x, Y1, W, H1, CARD)
    p += text(x + 12, Y1 + 10, t('jac_vehicle'), 'font_s', ACC)
    p += pill(x + 12, Y1 + 34, t('jac_ignition'), 'acc', GREEN)
    p += pill(x + 12, Y1 + 76, t('jac_handbrake'), 'hb', GREEN)
    p += pill(x + 12, Y1 + 118, t('jac_lights'), 'ill', AMBER)
    # MCU
    x = 20
    p += fill(x, Y2, W, H2, CARD)
    p += text(x + 12, Y2 + 10, t('jac_mcu_fw'), 'font_s', ACC)
    p += text(x + 12, Y2 + 30, '%property.jac.mcuver%', 'keylabel')
    p += text(x + 12, Y2 + 66, t('jac_mcu_clock'), 'font_m')
    p += text(x + 12, Y2 + 90, t('jac_frames'), 'font_m')
    p += text(x + 12, Y2 + 128, '/dev/ttyMT1 115200 8N1 · JAC_V1', 'font_s', GREY)
    p += text(x + 12, Y2 + 150, 'PC_READY (1F 01) until the first frame', 'font_s', GREY)
    # keys
    x = 410
    p += fill(x, Y2, W, H2, CARD)
    p += text(x + 12, Y2 + 10, t('jac_keys_hdr'), 'font_s', ACC)
    p += text(x + 12, Y2 + 32, t('jac_last_key'), 'font_s', GREY)
    p += text(x + 12, Y2 + 50, '%property.jac.key%', 'font_l')
    p += text(x + 12, Y2 + 82, t('jac_keymap'), 'font_m', GREY)
    p += button(x + 12, Y2 + 116, 165, 48, t('jac_learn'), S + '/wheelkeys learn', t('jac_keys_learn_btn'))
    p += button(x + 193, Y2 + 116, 165, 48, t('jac_table'), S + '/wheelkeys show', t('jac_keys_show_btn'))
    p += ('\t\t\t<action>\n\t\t\t\t<touch key="home"/>\n\t\t\t\t<action function="page">main</action>\n\t\t\t</action>\n'
          '\t\t\t<action>\n\t\t\t\t<touch key="back"/>\n\t\t\t\t<action function="page">advanced</action>\n\t\t\t</action>\n'
          '\t\t</page>\n')
    return p


CAR_ANCHOR = '''				<text>{@battery_pct=Battery: %tw_battery%}</text>
			</text>
'''
CAR_ITEM = '''
			<text color="%text_color%">
				<font resource="font_m"/>
				<placement x="%indent_right%" y="%row1_header_y%" placement="1"/>
				<text>%property.jac.car%</text>
			</text>
'''
FONT_ANCHOR = '<font name="font_l" filename="RobotoCondensed-Regular.ttf" size="18"/>'
FONT_XL = '\n\t\t<font name="jac_xl" filename="RobotoCondensed-Regular.ttf" size="36"/>'


def esc(s):
    return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def apply(landscape, ui):
    """returns (landscape, ui, log)"""
    out = []
    ui = re.sub(r'\n\t\t\t<text color="%text_color%">\n\t\t\t\t<font resource="font_m"/>\n\t\t\t\t<placement x="%indent_right%" '
                r'y="%row1_header_y%" placement="1"/>\n\t\t\t\t<text>%property\.jac\.car%</text>\n\t\t\t</text>\n', '', ui)
    if CAR_ANCHOR not in ui:
        raise SystemExit('jac8227l_theme: battery anchor not found in ui.xml')
    ui = ui.replace(CAR_ANCHOR, CAR_ANCHOR + CAR_ITEM, 1)
    out.append('status bar: right side')
    if 'name="jac_xl"' not in ui:
        if FONT_ANCHOR not in ui:
            raise SystemExit('jac8227l_theme: font_l anchor not found in ui.xml')
        ui = ui.replace(FONT_ANCHOR, FONT_ANCHOR + FONT_XL, 1)
    landscape = re.sub(r'[ \t]*' + re.escape(BEGIN) + r'.*?' + re.escape(END) + r'\n', '', landscape, flags=re.S)
    if ADV_ANCHOR not in landscape:
        raise SystemExit('jac8227l_theme: Advanced list not found in landscape.xml')
    landscape = landscape.replace(ADV_ANCHOR, ADV_ANCHOR + adv_block(), 1)
    out.append('Advanced: 6 entries')
    landscape = re.sub(r'\t\t<page name="jac_vehicle">.*?</page>\n', '', landscape, flags=re.S)
    i = landscape.rfind('\t</pages>')
    if i < 0:
        raise SystemExit('jac8227l_theme: </pages> not found in landscape.xml')
    landscape = landscape[:i] + dash_page() + landscape[i:]
    out.append('page jac_vehicle')
    return landscape, ui, out


def languages(d):
    """adds the jac_* strings to every language file of gui/theme/common/languages (English for unknown codes)"""
    done = []
    for f in sorted(os.listdir(d)):
        if not f.endswith('.xml'):
            continue
        code = f[:-4]
        p = os.path.join(d, f)
        s = open(p, encoding='utf-8').read()
        s = re.sub(r'[ \t]*<!-- JAC8227L begin -->.*?<!-- JAC8227L end -->\n', '', s, flags=re.S)
        vals = TR.get(code, [EN[k] for k in ORDER])
        assert len(vals) == len(ORDER), code
        blk = '\t\t<!-- JAC8227L begin -->\n' + ''.join(
            '\t\t<string name="%s">%s</string>\n' % (k, esc(v)) for k, v in zip(ORDER, vals)) + '\t\t<!-- JAC8227L end -->\n'
        i = s.rfind('</resources>')
        if i < 0:
            raise SystemExit('jac8227l_theme: </resources> not found in ' + p)
        j = s.rfind('\n', 0, i) + 1
        s = s[:j] + blk + s[j:]
        open(p, 'w', encoding='utf-8').write(s)
        done.append(code if code in TR or code == 'en' else code + '(en)')
    return done
