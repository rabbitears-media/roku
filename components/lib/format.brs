' Runtime leads with hours: 2h 46m, 2h, 50m.
function formatRuntime(minutes as dynamic) as string
    if minutes = invalid or minutes <= 0 then return ""
    h = minutes \ 60
    rest = minutes mod 60
    if h = 0 then return rest.ToStr() + "m"
    if rest = 0 then return h.ToStr() + "h"
    return h.ToStr() + "h " + rest.ToStr() + "m"
end function

' A length in milliseconds as a runtime, to the nearest minute.
function formatDuration(ms as dynamic) as string
    if ms = invalid then return ""
    return formatRuntime(Int(ms / 60000 + 0.5))
end function

function formatLeft(runtimeMinutes as dynamic, positionMs as dynamic) as string
    if runtimeMinutes = invalid then return ""
    left = runtimeMinutes - Int(positionMs / 60000)
    if left <= 0 then return ""
    return formatRuntime(left) + " left"
end function

function formatClock(seconds as dynamic) as string
    s = Int(seconds)
    if s < 0 then s = 0
    h = s \ 3600
    mm = (s mod 3600) \ 60
    ss = s mod 60
    if h > 0 then return h.ToStr() + ":" + formatTwo(mm) + ":" + formatTwo(ss)
    return mm.ToStr() + ":" + formatTwo(ss)
end function

function formatTwo(n as integer) as string
    if n < 10 then return "0" + n.ToStr()
    return n.ToStr()
end function

' Whole megabits when the tenth is zero: 38 Mb/s, 1.5 Mb/s.
function formatMbps(bps as dynamic) as string
    tenths = Int(bps / 100000 + 0.5)
    text = (tenths \ 10).ToStr()
    if tenths mod 10 <> 0 then text = text + "." + (tenths mod 10).ToStr()
    return text + " Mb/s"
end function

' The server's quality bands, by width or height, so a wide picture keeps
' its class however short it is.
function formatResolution(width as integer, height as integer) as string
    if width >= 3200 or height >= 2000 then return "4K"
    if height >= 1000 or width >= 1600 then return "1080p"
    if height >= 700 or width >= 1200 then return "720p"
    if height >= 460 then return "480p"
    return height.ToStr() + "p"
end function

' What a library kind is called: TV, Movies, Music or YouTube; "" for a
' kind this build does not know.
function formatLibraryKind(kind as string) as string
    name = { tv: "TV", movies: "Movies", music: "Music", youtube: "YouTube" }[kind]
    if name = invalid then return ""
    return name
end function

' A browse tab's name, from its libraryTabs id.
function formatTabName(id as string) as string
    if id = "home" then return "Home"
    if id = "search" then return "Search"
    return formatLibraryKind(id)
end function

function itemTitle(item as object) as string
    if item.metadata <> invalid and item.metadata.title <> invalid and item.metadata.title <> "" then return item.metadata.title
    return item.parsedTitle
end function

function formatEpisodeCode(item as object) as string
    s = 0
    e = 0
    if item.seasonNumber <> invalid then s = item.seasonNumber
    if item.episodeNumber <> invalid then e = item.episodeNumber
    return "S" + s.ToStr() + " E" + e.ToStr()
end function

' S4 E7 · Title, or S4 E7 alone for an episode without a title: its
' parsedTitle is only its code.
function formatEpisodeLine(item as object) as string
    code = formatEpisodeCode(item)
    if item.metadata = invalid or item.metadata.title = invalid or item.metadata.title = "" then return code
    return code + " · " + item.metadata.title
end function

' The parsed year, else the release date's, as on Apple.
function formatYear(item as object) as string
    if item.parsedYear <> invalid then return item.parsedYear.ToStr()
    if item.metadata <> invalid and item.metadata.releaseDate <> invalid then return Left(item.metadata.releaseDate, 4)
    return ""
end function

function formatDate(iso as dynamic) as string
    if iso = invalid or Len(iso) < 10 then return ""
    months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    month = Val(Mid(iso, 6, 2))
    if month < 1 or month > 12 then return ""
    return months[month - 1] + " " + Val(Mid(iso, 9, 2)).ToStr() + ", " + Left(iso, 4)
end function

' A language code's English name, as web names it: any ISO 639-1 or 639-2
' code, B or T, ignoring case and region; a code none names is itself in
' capitals.
function formatLanguage(code as dynamic) as string
    key = formatLanguageKey(code)
    if key = "und" then return "Unknown"
    if m.formatLanguages = invalid then m.formatLanguages = formatLanguageNames()
    name = m.formatLanguages[key]
    if name = invalid then return UCase(key)
    return name
end function

' Every ISO 639-2 language by its codes, with the name Intl.DisplayNames
' gives in English, else the first ISO 639-2 one, as web's language().
function formatLanguageNames() as object
    return {
        "aa": "Afar", "aar": "Afar"
        "ab": "Abkhazian", "abk": "Abkhazian"
        "ace": "Acehnese"
        "ach": "Acoli"
        "ada": "Adangme"
        "ady": "Adyghe"
        "ae": "Avestan", "ave": "Avestan"
        "af": "Afrikaans", "afr": "Afrikaans"
        "afa": "Afro-Asiatic languages"
        "afh": "Afrihili"
        "ain": "Ainu"
        "ak": "Akan", "aka": "Akan"
        "akk": "Akkadian"
        "ale": "Aleut"
        "alg": "Algonquian languages"
        "alt": "Southern Altai"
        "am": "Amharic", "amh": "Amharic"
        "an": "Aragonese", "arg": "Aragonese"
        "ang": "Old English"
        "anp": "Angika"
        "apa": "Apache languages"
        "ar": "Arabic", "ara": "Arabic"
        "arc": "Aramaic"
        "arn": "Mapuche"
        "arp": "Arapaho"
        "art": "Artificial languages"
        "arw": "Arawak"
        "as": "Assamese", "asm": "Assamese"
        "ast": "Asturian"
        "ath": "Athapascan languages"
        "aus": "Australian languages"
        "av": "Avaric", "ava": "Avaric"
        "awa": "Awadhi"
        "ay": "Aymara", "aym": "Aymara"
        "az": "Azerbaijani", "aze": "Azerbaijani"
        "ba": "Bashkir", "bak": "Bashkir"
        "bad": "Banda languages"
        "bai": "Bamileke languages"
        "bal": "Baluchi"
        "ban": "Balinese"
        "bas": "Basaa"
        "bat": "Baltic languages"
        "be": "Belarusian", "bel": "Belarusian"
        "bej": "Beja"
        "bem": "Bemba"
        "ber": "Berber languages"
        "bg": "Bulgarian", "bul": "Bulgarian"
        "bh": "Bhojpuri", "bih": "Bhojpuri"
        "bho": "Bhojpuri"
        "bi": "Bislama", "bis": "Bislama"
        "bik": "Bikol"
        "bin": "Bini"
        "bla": "Siksiká"
        "bm": "Bambara", "bam": "Bambara"
        "bn": "Bangla", "ben": "Bangla"
        "bnt": "Bantu languages"
        "bo": "Tibetan", "tib": "Tibetan", "bod": "Tibetan"
        "br": "Breton", "bre": "Breton"
        "bra": "Braj"
        "bs": "Bosnian", "bos": "Bosnian"
        "btk": "Batak languages"
        "bua": "Buriat"
        "bug": "Buginese"
        "byn": "Blin"
        "ca": "Catalan", "cat": "Catalan"
        "cad": "Caddo"
        "cai": "Central American Indian languages"
        "car": "Carib"
        "cau": "Caucasian languages"
        "ce": "Chechen", "che": "Chechen"
        "ceb": "Cebuano"
        "cel": "Celtic languages"
        "ch": "Chamorro", "cha": "Chamorro"
        "chb": "Chibcha"
        "chg": "Chagatai"
        "chk": "Chuukese"
        "chm": "Mari"
        "chn": "Chinook Jargon"
        "cho": "Choctaw"
        "chp": "Chipewyan"
        "chr": "Cherokee"
        "chy": "Cheyenne"
        "cmc": "Chamic languages"
        "cnr": "Montenegrin"
        "co": "Corsican", "cos": "Corsican"
        "cop": "Coptic"
        "cpe": "Creoles and pidgins, English based"
        "cpf": "Creoles and pidgins, French-based"
        "cpp": "Creoles and pidgins, Portuguese-based"
        "cr": "Cree", "cre": "Cree"
        "crh": "Crimean Tatar"
        "crp": "Creoles and pidgins"
        "cs": "Czech", "cze": "Czech", "ces": "Czech"
        "csb": "Kashubian"
        "cu": "Church Slavic", "chu": "Church Slavic"
        "cus": "Cushitic languages"
        "cv": "Chuvash", "chv": "Chuvash"
        "cy": "Welsh", "wel": "Welsh", "cym": "Welsh"
        "da": "Danish", "dan": "Danish"
        "dak": "Dakota"
        "dar": "Dargwa"
        "day": "Land Dayak languages"
        "de": "German", "ger": "German", "deu": "German"
        "del": "Delaware"
        "den": "Slave"
        "dgr": "Dogrib"
        "din": "Dinka"
        "doi": "Dogri"
        "dra": "Dravidian languages"
        "dsb": "Lower Sorbian"
        "dua": "Duala"
        "dum": "Middle Dutch"
        "dv": "Divehi", "div": "Divehi"
        "dyu": "Dyula"
        "dz": "Dzongkha", "dzo": "Dzongkha"
        "ee": "Ewe", "ewe": "Ewe"
        "efi": "Efik"
        "egy": "Ancient Egyptian"
        "eka": "Ekajuk"
        "el": "Greek", "gre": "Greek", "ell": "Greek"
        "elx": "Elamite"
        "en": "English", "eng": "English"
        "enm": "Middle English"
        "eo": "Esperanto", "epo": "Esperanto"
        "es": "Spanish", "spa": "Spanish"
        "et": "Estonian", "est": "Estonian"
        "eu": "Basque", "baq": "Basque", "eus": "Basque"
        "ewo": "Ewondo"
        "fa": "Persian", "per": "Persian", "fas": "Persian"
        "fan": "Fang"
        "fat": "Akan"
        "ff": "Fula", "ful": "Fula"
        "fi": "Finnish", "fin": "Finnish"
        "fil": "Filipino"
        "fiu": "Finno-Ugrian languages"
        "fj": "Fijian", "fij": "Fijian"
        "fo": "Faroese", "fao": "Faroese"
        "fon": "Fon"
        "fr": "French", "fre": "French", "fra": "French"
        "frm": "Middle French"
        "fro": "Old French"
        "frr": "Northern Frisian"
        "frs": "Eastern Frisian"
        "fur": "Friulian"
        "fy": "Western Frisian", "fry": "Western Frisian"
        "ga": "Irish", "gle": "Irish"
        "gaa": "Ga"
        "gay": "Gayo"
        "gba": "Gbaya"
        "gd": "Scottish Gaelic", "gla": "Scottish Gaelic"
        "gem": "Germanic languages"
        "gez": "Geez"
        "gil": "Gilbertese"
        "gl": "Galician", "glg": "Galician"
        "gmh": "Middle High German"
        "gn": "Guarani", "grn": "Guarani"
        "goh": "Old High German"
        "gon": "Gondi"
        "gor": "Gorontalo"
        "got": "Gothic"
        "grb": "Grebo"
        "grc": "Ancient Greek"
        "gsw": "Swiss German"
        "gu": "Gujarati", "guj": "Gujarati"
        "gv": "Manx", "glv": "Manx"
        "gwi": "Gwichʼin"
        "ha": "Hausa", "hau": "Hausa"
        "hai": "Haida"
        "haw": "Hawaiian"
        "he": "Hebrew", "heb": "Hebrew"
        "hi": "Hindi", "hin": "Hindi"
        "hil": "Hiligaynon"
        "him": "Himachali languages"
        "hit": "Hittite"
        "hmn": "Hmong"
        "ho": "Hiri Motu", "hmo": "Hiri Motu"
        "hr": "Croatian", "hrv": "Croatian"
        "hsb": "Upper Sorbian"
        "ht": "Haitian Creole", "hat": "Haitian Creole"
        "hu": "Hungarian", "hun": "Hungarian"
        "hup": "Hupa"
        "hy": "Armenian", "arm": "Armenian", "hye": "Armenian"
        "hz": "Herero", "her": "Herero"
        "ia": "Interlingua", "ina": "Interlingua"
        "iba": "Iban"
        "id": "Indonesian", "ind": "Indonesian"
        "ie": "Interlingue", "ile": "Interlingue"
        "ig": "Igbo", "ibo": "Igbo"
        "ii": "Sichuan Yi", "iii": "Sichuan Yi"
        "ijo": "Ijo languages"
        "ik": "Inupiaq", "ipk": "Inupiaq"
        "ilo": "Iloko"
        "inc": "Indic languages"
        "ine": "Indo-European languages"
        "inh": "Ingush"
        "io": "Ido", "ido": "Ido"
        "ira": "Iranian languages"
        "iro": "Iroquoian languages"
        "is": "Icelandic", "ice": "Icelandic", "isl": "Icelandic"
        "it": "Italian", "ita": "Italian"
        "iu": "Inuktitut", "iku": "Inuktitut"
        "ja": "Japanese", "jpn": "Japanese"
        "jbo": "Lojban"
        "jpr": "Judeo-Persian"
        "jrb": "Judeo-Arabic"
        "jv": "Javanese", "jav": "Javanese"
        "ka": "Georgian", "geo": "Georgian", "kat": "Georgian"
        "kaa": "Kara-Kalpak"
        "kab": "Kabyle"
        "kac": "Kachin"
        "kam": "Kamba"
        "kar": "Karen languages"
        "kaw": "Kawi"
        "kbd": "Kabardian"
        "kg": "Kongo", "kon": "Kongo"
        "kha": "Khasi"
        "khi": "Khoisan languages"
        "kho": "Khotanese"
        "ki": "Kikuyu", "kik": "Kikuyu"
        "kj": "Kuanyama", "kua": "Kuanyama"
        "kk": "Kazakh", "kaz": "Kazakh"
        "kl": "Kalaallisut", "kal": "Kalaallisut"
        "km": "Khmer", "khm": "Khmer"
        "kmb": "Kimbundu"
        "kn": "Kannada", "kan": "Kannada"
        "ko": "Korean", "kor": "Korean"
        "kok": "Konkani"
        "kos": "Kosraean"
        "kpe": "Kpelle"
        "kr": "Kanuri", "kau": "Kanuri"
        "krc": "Karachay-Balkar"
        "krl": "Karelian"
        "kro": "Kru languages"
        "kru": "Kurukh"
        "ks": "Kashmiri", "kas": "Kashmiri"
        "ku": "Kurdish", "kur": "Kurdish"
        "kum": "Kumyk"
        "kut": "Kutenai"
        "kv": "Komi", "kom": "Komi"
        "kw": "Cornish", "cor": "Cornish"
        "ky": "Kyrgyz", "kir": "Kyrgyz"
        "la": "Latin", "lat": "Latin"
        "lad": "Ladino"
        "lah": "Western Panjabi"
        "lam": "Lamba"
        "lb": "Luxembourgish", "ltz": "Luxembourgish"
        "lez": "Lezghian"
        "lg": "Ganda", "lug": "Ganda"
        "li": "Limburgish", "lim": "Limburgish"
        "ln": "Lingala", "lin": "Lingala"
        "lo": "Lao", "lao": "Lao"
        "lol": "Mongo"
        "loz": "Lozi"
        "lt": "Lithuanian", "lit": "Lithuanian"
        "lu": "Luba-Katanga", "lub": "Luba-Katanga"
        "lua": "Luba-Lulua"
        "lui": "Luiseno"
        "lun": "Lunda"
        "luo": "Luo"
        "lus": "Mizo"
        "lv": "Latvian", "lav": "Latvian"
        "mad": "Madurese"
        "mag": "Magahi"
        "mai": "Maithili"
        "mak": "Makasar"
        "man": "Mandingo"
        "map": "Austronesian languages"
        "mas": "Masai"
        "mdf": "Moksha"
        "mdr": "Mandar"
        "men": "Mende"
        "mg": "Malagasy", "mlg": "Malagasy"
        "mga": "Middle Irish"
        "mh": "Marshallese", "mah": "Marshallese"
        "mi": "Māori", "mao": "Māori", "mri": "Māori"
        "mic": "Mi'kmaw"
        "min": "Minangkabau"
        "mis": "Uncoded languages"
        "mk": "Macedonian", "mac": "Macedonian", "mkd": "Macedonian"
        "mkh": "Mon-Khmer languages"
        "ml": "Malayalam", "mal": "Malayalam"
        "mn": "Mongolian", "mon": "Mongolian"
        "mnc": "Manchu"
        "mni": "Manipuri"
        "mno": "Manobo languages"
        "moh": "Mohawk"
        "mos": "Mossi"
        "mr": "Marathi", "mar": "Marathi"
        "ms": "Malay", "may": "Malay", "msa": "Malay"
        "mt": "Maltese", "mlt": "Maltese"
        "mul": "Multiple languages"
        "mun": "Munda languages"
        "mus": "Muscogee"
        "mwl": "Mirandese"
        "mwr": "Marwari"
        "my": "Burmese", "bur": "Burmese", "mya": "Burmese"
        "myn": "Mayan languages"
        "myv": "Erzya"
        "na": "Nauru", "nau": "Nauru"
        "nah": "Nahuatl languages"
        "nai": "North American Indian languages"
        "nap": "Neapolitan"
        "nb": "Norwegian Bokmål", "nob": "Norwegian Bokmål"
        "nd": "North Ndebele", "nde": "North Ndebele"
        "nds": "Low German"
        "ne": "Nepali", "nep": "Nepali"
        "new": "Newari"
        "ng": "Ndonga", "ndo": "Ndonga"
        "nia": "Nias"
        "nic": "Niger-Kordofanian languages"
        "niu": "Niuean"
        "nl": "Dutch", "dut": "Dutch", "nld": "Dutch"
        "nn": "Norwegian Nynorsk", "nno": "Norwegian Nynorsk"
        "no": "Norwegian", "nor": "Norwegian"
        "nog": "Nogai"
        "non": "Old Norse"
        "nqo": "N’Ko"
        "nr": "South Ndebele", "nbl": "South Ndebele"
        "nso": "Northern Sotho"
        "nub": "Nubian languages"
        "nv": "Navajo", "nav": "Navajo"
        "nwc": "Classical Newari"
        "ny": "Nyanja", "nya": "Nyanja"
        "nym": "Nyamwezi"
        "nyn": "Nyankole"
        "nyo": "Nyoro"
        "nzi": "Nzima"
        "oc": "Occitan", "oci": "Occitan"
        "oj": "Ojibwa", "oji": "Ojibwa"
        "om": "Oromo", "orm": "Oromo"
        "or": "Odia", "ori": "Odia"
        "os": "Ossetic", "oss": "Ossetic"
        "osa": "Osage"
        "ota": "Ottoman Turkish"
        "oto": "Otomian languages"
        "pa": "Punjabi", "pan": "Punjabi"
        "paa": "Papuan languages"
        "pag": "Pangasinan"
        "pal": "Pahlavi"
        "pam": "Pampanga"
        "pap": "Papiamento"
        "pau": "Palauan"
        "peo": "Old Persian"
        "phi": "Philippine languages"
        "phn": "Phoenician"
        "pi": "Pali", "pli": "Pali"
        "pl": "Polish", "pol": "Polish"
        "pon": "Pohnpeian"
        "pra": "Prakrit languages"
        "pro": "Old Provençal"
        "ps": "Pashto", "pus": "Pashto"
        "pt": "Portuguese", "por": "Portuguese"
        "qu": "Quechua", "que": "Quechua"
        "raj": "Rajasthani"
        "rap": "Rapanui"
        "rar": "Rarotongan"
        "rm": "Romansh", "roh": "Romansh"
        "rn": "Rundi", "run": "Rundi"
        "ro": "Romanian", "rum": "Romanian", "ron": "Romanian"
        "roa": "Romance languages"
        "rom": "Romany"
        "ru": "Russian", "rus": "Russian"
        "rup": "Aromanian"
        "rw": "Kinyarwanda", "kin": "Kinyarwanda"
        "sa": "Sanskrit", "san": "Sanskrit"
        "sad": "Sandawe"
        "sah": "Yakut"
        "sai": "South American Indian languages"
        "sal": "Salishan languages"
        "sam": "Samaritan Aramaic"
        "sas": "Sasak"
        "sat": "Santali"
        "sc": "Sardinian", "srd": "Sardinian"
        "scn": "Sicilian"
        "sco": "Scots"
        "sd": "Sindhi", "snd": "Sindhi"
        "se": "Northern Sami", "sme": "Northern Sami"
        "sel": "Selkup"
        "sem": "Semitic languages"
        "sg": "Sango", "sag": "Sango"
        "sga": "Old Irish"
        "sgn": "Sign Languages"
        "shn": "Shan"
        "si": "Sinhala", "sin": "Sinhala"
        "sid": "Sidamo"
        "sio": "Siouan languages"
        "sit": "Sino-Tibetan languages"
        "sk": "Slovak", "slo": "Slovak", "slk": "Slovak"
        "sl": "Slovenian", "slv": "Slovenian"
        "sla": "Slavic languages"
        "sm": "Samoan", "smo": "Samoan"
        "sma": "Southern Sami"
        "smi": "Sami languages"
        "smj": "Lule Sami"
        "smn": "Inari Sami"
        "sms": "Skolt Sami"
        "sn": "Shona", "sna": "Shona"
        "snk": "Soninke"
        "so": "Somali", "som": "Somali"
        "sog": "Sogdien"
        "son": "Songhai languages"
        "sq": "Albanian", "alb": "Albanian", "sqi": "Albanian"
        "sr": "Serbian", "srp": "Serbian"
        "srn": "Sranan Tongo"
        "srr": "Serer"
        "ss": "Swati", "ssw": "Swati"
        "ssa": "Nilo-Saharan languages"
        "st": "Southern Sotho", "sot": "Southern Sotho"
        "su": "Sundanese", "sun": "Sundanese"
        "suk": "Sukuma"
        "sus": "Susu"
        "sux": "Sumerian"
        "sv": "Swedish", "swe": "Swedish"
        "sw": "Swahili", "swa": "Swahili"
        "syc": "Classical Syriac"
        "syr": "Syriac"
        "ta": "Tamil", "tam": "Tamil"
        "tai": "Tai languages"
        "te": "Telugu", "tel": "Telugu"
        "tem": "Timne"
        "ter": "Tereno"
        "tet": "Tetum"
        "tg": "Tajik", "tgk": "Tajik"
        "th": "Thai", "tha": "Thai"
        "ti": "Tigrinya", "tir": "Tigrinya"
        "tig": "Tigre"
        "tiv": "Tiv"
        "tk": "Turkmen", "tuk": "Turkmen"
        "tkl": "Tokelauan"
        "tl": "Filipino", "tgl": "Filipino"
        "tlh": "Klingon"
        "tli": "Tlingit"
        "tmh": "Tamashek"
        "tn": "Tswana", "tsn": "Tswana"
        "to": "Tongan", "ton": "Tongan"
        "tog": "Nyasa Tonga"
        "tpi": "Tok Pisin"
        "tr": "Turkish", "tur": "Turkish"
        "ts": "Tsonga", "tso": "Tsonga"
        "tsi": "Tsimshian"
        "tt": "Tatar", "tat": "Tatar"
        "tum": "Tumbuka"
        "tup": "Tupi languages"
        "tut": "Altaic languages"
        "tvl": "Tuvalu"
        "tw": "Akan", "twi": "Akan"
        "ty": "Tahitian", "tah": "Tahitian"
        "tyv": "Tuvinian"
        "udm": "Udmurt"
        "ug": "Uyghur", "uig": "Uyghur"
        "uga": "Ugaritic"
        "uk": "Ukrainian", "ukr": "Ukrainian"
        "umb": "Umbundu"
        "ur": "Urdu", "urd": "Urdu"
        "uz": "Uzbek", "uzb": "Uzbek"
        "vai": "Vai"
        "ve": "Venda", "ven": "Venda"
        "vi": "Vietnamese", "vie": "Vietnamese"
        "vo": "Volapük", "vol": "Volapük"
        "vot": "Votic"
        "wa": "Walloon", "wln": "Walloon"
        "wak": "Wakashan languages"
        "wal": "Wolaytta"
        "war": "Waray"
        "was": "Washo"
        "wen": "Sorbian languages"
        "wo": "Wolof", "wol": "Wolof"
        "xal": "Kalmyk"
        "xh": "Xhosa", "xho": "Xhosa"
        "yao": "Yao"
        "yap": "Yapese"
        "yi": "Yiddish", "yid": "Yiddish"
        "yo": "Yoruba", "yor": "Yoruba"
        "ypk": "Yupik languages"
        "za": "Zhuang", "zha": "Zhuang"
        "zap": "Zapotec"
        "zbl": "Blissymbols"
        "zen": "Zenaga"
        "zgh": "Standard Moroccan Tamazight"
        "zh": "Chinese", "chi": "Chinese", "zho": "Chinese"
        "znd": "Zande languages"
        "zu": "Zulu", "zul": "Zulu"
        "zun": "Zuni"
        "zxx": "No linguistic content"
        "zza": "Zaza"
    }
end function

function formatCodec(codec as dynamic) as string
    if codec = invalid then return ""
    name = { h264: "H.264", hevc: "HEVC", av1: "AV1", vp9: "VP9", aac: "AAC", ac3: "Dolby Digital", eac3: "Dolby Digital Plus", truehd: "Dolby TrueHD", dts: "DTS", flac: "FLAC", opus: "Opus", mp3: "MP3" }[codec]
    if name = invalid then return UCase(codec)
    return name
end function

' English · 5.1: the language and the channels, named or as 3 ch, else the
' codec. A track with no language is only its channels.
function formatAudio(track as object) as string
    if track.channels <> invalid
        sound = { "1": "Mono", "2": "Stereo", "6": "5.1", "8": "7.1" }[track.channels.ToStr()]
        if sound = invalid then sound = track.channels.ToStr() + " ch"
    else
        sound = UCase(apiText(track.codec))
    end if
    return formatParts([formatAudioLanguage(track.language), sound])
end function

' The language's name, or "" when the track has none.
function formatAudioLanguage(code as dynamic) as string
    if code = invalid or code = "" or code = "und" then return ""
    return formatLanguage(code)
end function

' English SDH: the language and the track's title, or the title alone when it
' names the language; (forced) on a forced track.
function formatSubtitle(track as object) as string
    name = formatLanguage(track.language)
    title = apiText(track.title)
    if Instr(1, LCase(title), LCase(name)) > 0
        name = title
    else if title <> ""
        name = name + " " + title
    end if
    if track.forced = true then name = name + " (forced)"
    return name
end function

' The Subtitles line of a file's tracks, each label once in track order:
' all of three tracks or fewer; past three, the English labels and
' +N other languages, or N languages when none is English.
function formatSubtitles(tracks as object) as string
    labels = []
    english = []
    seen = {}
    others = {}
    count = 0
    for each t in tracks
        if t.kind = "subtitle"
            count = count + 1
            label = formatSubtitle(t)
            key = formatLanguageKey(t.language)
            isEnglish = key = "eng" or key = "en"
            if not isEnglish then others.AddReplace(key, true)
            if not seen.DoesExist(label)
                seen.AddReplace(label, true)
                labels.Push(label)
                if isEnglish then english.Push(label)
            end if
        end if
    end for
    n = others.Count()
    if count <= 3 or (english.Count() = 0 and n = 1) then return labels.Join(", ")
    if english.Count() = 0 then return n.ToStr() + " languages"
    if n = 1 then english.Push("+1 other language")
    if n > 1 then english.Push("+" + n.ToStr() + " other languages")
    return english.Join(", ")
end function

' A language code without case or region; a missing one is und.
function formatLanguageKey(code as dynamic) as string
    if code = invalid or code = "" then return "und"
    return LCase(code).Split("-")[0].Split("_")[0]
end function

' 4K HDR10 · HEVC · 38 Mb/s, from the file's first video track.
function formatVideo(file as dynamic) as string
    if file = invalid then return ""
    for each t in file.tracks
        if t.kind = "video"
            res = ""
            if t.height <> invalid
                width = t.width
                if width = invalid then width = 0
                res = formatResolution(width, t.height)
            end if
            if t.hdrFormat <> invalid then res = (res + " " + formatHdr(t.hdrFormat)).Trim()
            parts = [res, formatCodec(t.codec)]
            if file.bitrate <> invalid then parts.Push(formatMbps(file.bitrate))
            return formatParts(parts)
        end if
    end for
    return ""
end function

' HDR for a format this build does not name.
function formatHdr(format as string) as string
    name = { hdr10: "HDR10", hdr10plus: "HDR10+", dolby_vision: "Dolby Vision", hlg: "HLG" }[format]
    if name = invalid then return "HDR"
    return name
end function

' A caption's facts in order, the empty ones left out: 2024 · 2h 46m.
function formatParts(parts as object) as string
    out = []
    for each p in parts
        if p <> "" then out.Push(p)
    end for
    return out.Join(" · ")
end function

' Thousands grouped with commas: 1,210.
function formatCount(n as integer) as string
    text = n.ToStr()
    out = ""
    while Len(text) > 3
        out = "," + Right(text, 3) + out
        text = Left(text, Len(text) - 3)
    end while
    return text + out
end function

' 1 song, 1,210 albums: the noun takes an s unless there is exactly one.
' A list with rows still to load counts as more than its n.
function formatCountOf(n as integer, noun as string, partial = false as boolean) as string
    if partial then return formatCount(n) + "+ " + noun + "s"
    if n = 1 then return "1 " + noun
    return formatCount(n) + " " + noun + "s"
end function

' A paged list's count: the server's total once a page has told it, else
' what loaded so far.
function formatCountOfTotal(total as dynamic, shown as integer, noun as string, partial as boolean) as string
    if total <> invalid then return formatCountOf(total, noun)
    return formatCountOf(shown, noun, partial)
end function

' A filtered list's count, 38 of 412 movies: shown, with a + while more
' may load, of all, the list's count unfiltered.
function formatCountOfAll(shown as integer, all as integer, noun as string, partial as boolean) as string
    plus = ""
    if partial then plus = "+"
    return formatCount(shown) + plus + " of " + formatCountOf(all, noun)
end function

' Days since 1970-01-01 of an ISO date's day, by the proleptic Gregorian
' calendar, so date math needs no roDateTime.
function formatDayNumber(iso as string) as integer
    y = Val(Left(iso, 4))
    mo = Val(Mid(iso, 6, 2))
    d = Val(Mid(iso, 9, 2))
    if mo <= 2 then y = y - 1
    era = y \ 400
    yoe = y - era * 400
    mp = (mo + 9) mod 12
    doy = (153 * mp + 2) \ 5 + d - 1
    doe = yoe * 365 + yoe \ 4 - yoe \ 100 + doy
    return era * 146097 + doe - 719468
end function

' How long before today a day was: today, yesterday, 3 days ago, last week,
' 2 weeks ago, last month, 2 months ago.
function formatAgo(iso as dynamic, today as string) as string
    if iso = invalid or Len(iso) < 10 then return ""
    days = formatDayNumber(today) - formatDayNumber(iso)
    if days <= 0 then return "today"
    if days = 1 then return "yesterday"
    if days < 7 then return days.ToStr() + " days ago"
    if days < 14 then return "last week"
    if days < 30 then return (days \ 7).ToStr() + " weeks ago"
    if days < 60 then return "last month"
    if days < 365 then return (days \ 30).ToStr() + " months ago"
    if days < 730 then return "last year"
    return (days \ 365).ToStr() + " years ago"
end function

' A length in milliseconds as hours, minutes and seconds, each left out at
' zero: 1h 2m 3s, 28m 12s, 45s. Under half a second reads as unknown.
function formatLength(ms as dynamic) as string
    if ms = invalid then return ""
    total = Int(ms / 1000 + 0.5)
    parts = []
    if total \ 3600 > 0 then parts.Push((total \ 3600).ToStr() + "h")
    if (total mod 3600) \ 60 > 0 then parts.Push(((total mod 3600) \ 60).ToStr() + "m")
    if total mod 60 > 0 then parts.Push((total mod 60).ToStr() + "s")
    return parts.Join(" ")
end function

' The runtime a title's metadata states, or nothing.
function formatItemRuntime(item as object) as string
    if item.metadata = invalid then return ""
    return formatRuntime(item.metadata.runtimeMinutes)
end function

' The subline standard: a thumbnail's facts in one order, each part left out
' when its data is missing, joined by formatParts.

' A movie's: 2h 46m · 2024.
function formatMovie(item as object) as string
    return formatParts([formatItemRuntime(item), formatYear(item)])
end function

' A show's: 58m · 4 seasons. seasons is invalid when unknown.
function formatShow(item as object, seasons as dynamic) as string
    count = ""
    if seasons <> invalid and seasons > 0 then count = formatCountOf(seasons, "season")
    return formatParts([formatItemRuntime(item), count])
end function

' A season's: 45m · 10 episodes · 2019, its year else its first episode's;
' episodes is invalid when unknown and firstEpisode invalid without one.
function formatSeason(item as object, episodes as dynamic, firstEpisode as dynamic) as string
    count = ""
    if episodes <> invalid and episodes > 0 then count = formatCountOf(episodes, "episode")
    year = formatYear(item)
    if year = "" and firstEpisode <> invalid then year = formatYear(firstEpisode)
    return formatParts([formatItemRuntime(item), count, year])
end function

function formatAired(item as object) as string
    if item.metadata = invalid then return ""
    return formatDate(item.metadata.releaseDate)
end function

' An episode on its show's or season's pages: 28m · Oct 31, 1999. left is
' the in-progress marker, which comes last.
function formatEpisodeIn(item as object, left = "" as string) as string
    return formatParts([formatItemRuntime(item), formatAired(item), left])
end function

' An episode anywhere else: 28m · Show Name. showName is the show's name,
' else the item's own showTitle, else nothing.
function formatEpisodeOut(item as object, showName as dynamic, left = "" as string) as string
    name = ""
    if showName <> invalid
        name = showName
    else if item.showTitle <> invalid
        name = item.showTitle
    end if
    return formatParts([formatItemRuntime(item), name, left])
end function

' A video's: 18m · yesterday · ThePrimeagen, without the channel on its own.
function formatVideoSubline(video as object, today as string, withChannel as boolean) as string
    channel = ""
    if withChannel and video.channelTitle <> invalid then channel = video.channelTitle
    return formatParts([formatLength(video.durationMs), formatAgo(video.publishedOn, today), channel])
end function

' Today on this device's clock, as an ISO date for formatAgo.
function formatToday() as string
    d = CreateObject("roDateTime")
    d.ToLocalTime()
    return Left(d.ToISOString(), 10)
end function

' The server's eight profile and person colors, the first its default.
function formatServerColors() as object
    return ["0x3C4170FF", "0x2E6B5BFF", "0x6B3A2EFF", "0x5B4A8AFF", "0x8A5A2BFF", "0x2E5B8AFF", "0x6B2E5AFF", "0x4A6B2EFF"]
end function

' A profile's color as the server states it, #RRGGBB, for a node's color.
function formatProfileColor(hex as dynamic) as string
    if hex = invalid then return formatServerColors()[0]
    return "0x" + Mid(hex, 2) + "FF"
end function

' A profile's picture at size: its initial on its color, under its Gravatar
' at url, a server-relative address, when it has one; url "" when not.
function formatAvatar(p as object, size as integer) as object
    url = ""
    if p.avatarUrl <> invalid then url = p.avatarUrl
    return { color: formatProfileColor(p.color), initial: UCase(Left(p.name, 1)), letterSize: Int(size * 0.42), url: url }
end function

' A cast member's placeholder disc, one of the server's eight colors.
function formatPersonColor(id as string) as string
    return formatServerColors()[apiIdPick(id, 8)]
end function

' A YouTube channel tile's caption: its unwatched videos while there are
' any, else all of them.
function formatChannelCaption(channel as object) as string
    if channel.unwatchedCount <> invalid and channel.unwatchedCount > 0 then return formatCount(channel.unwatchedCount) + " unwatched"
    return formatCountOf(channel.videoCount, "video")
end function

' The detail page standard's header, from the same shared parts.

' Season 2, or the season's own name when it is not numbered, as Specials.
function formatSeasonName(seasonItem as object) as string
    if seasonItem.seasonNumber <> invalid and seasonItem.seasonNumber > 0 then return "Season " + seasonItem.seasonNumber.ToStr()
    return itemTitle(seasonItem)
end function

' The title line without its rating badge: Heat (1995), Season 2 (2015),
' 6. Bachmanity Insanity. A season without a year of its own takes
' firstEpisode's, when given.
function formatDetailTitle(item as object, firstEpisode = invalid as dynamic) as string
    year = formatYear(item)
    if item.kind = enumKinds().season and year = "" and firstEpisode <> invalid then year = formatYear(firstEpisode)
    if item.kind = enumKinds().episode
        if item.episodeNumber <> invalid then return item.episodeNumber.ToStr() + ". " + itemTitle(item)
        return itemTitle(item)
    end if
    if item.kind = enumKinds().season then name = formatSeasonName(item) else name = itemTitle(item)
    if year <> "" then name = name + " (" + year + ")"
    return name
end function

' The rating badge's text: a season's and an episode's is its show's.
function formatDetailRating(item as object, series as dynamic) as string
    source = item
    if item.kind = enumKinds().season or item.kind = enumKinds().episode then source = series
    if source = invalid or source.metadata = invalid or source.metadata.contentRating = invalid then return ""
    return source.metadata.contentRating
end function

' The links above a season's or an episode's title, [{ ref, text }] with
' ref show or season.
function formatDetailEyebrow(item as object, series as dynamic, seasonItem as dynamic) as object
    out = []
    if series = invalid then return out
    if item.kind = enumKinds().season or item.kind = enumKinds().episode then out.Push({ ref: "show", text: itemTitle(series) })
    if item.kind = enumKinds().episode and seasonItem <> invalid then out.Push({ ref: "season", text: formatSeasonName(seasonItem) })
    return out
end function

' Sub-line 1: D · Crime, Drama for a movie; a show adds its seasons count
' and a season its episodes count; an episode ends in its air date.
function formatDetailLine(item as object, genres as string, seasons as dynamic, episodes as dynamic) as string
    runtime = formatItemRuntime(item)
    if item.kind = enumKinds().show
        count = ""
        if seasons <> invalid and seasons > 0 then count = formatCountOf(seasons, "season")
        return formatParts([runtime, count, genres])
    else if item.kind = enumKinds().season
        count = ""
        if episodes <> invalid and episodes > 0 then count = formatCountOf(episodes, "episode")
        return formatParts([runtime, count])
    else if item.kind = enumKinds().episode
        return formatParts([runtime, formatAired(item)])
    end if
    return formatParts([runtime, genres])
end function

function formatPlayResolution(width as dynamic, height as dynamic) as string
    if height = invalid then return ""
    if width = invalid then width = 0
    name = formatResolution(width, height)
    if name = "4K" or name = "1080p" or name = "720p" then return name
    return "SD"
end function

' The default audio track as English · 5.1 · Atmos; the first when none is
' default. Atmos only when the track's profile says so.
function formatPlayAudio(file as object) as string
    chosen = invalid
    for each t in file.tracks
        if t.kind = "audio"
            if chosen = invalid then chosen = t
            if t.isDefault = true
                chosen = t
                exit for
            end if
        end if
    end for
    if chosen = invalid then return ""
    atmos = ""
    if Instr(1, UCase(apiText(chosen.profile)), "ATMOS") > 0 then atmos = "Atmos"
    return formatParts([formatAudio(chosen), atmos])
end function

' Sub-line 2, what Play will use, as [{ icon, text }] in the order screen,
' sun, speaker, subtitle languages with the missing ones left out.
function formatFormatLine(file as dynamic) as object
    out = []
    if file = invalid then return out
    for each t in file.tracks
        if t.kind = "video"
            if t.height <> invalid and t.height > 0 then out.Push({ icon: "lucide-monitor.png", text: formatPlayResolution(t.width, t.height) })
            if t.hdrFormat <> invalid then out.Push({ icon: "lucide-sun.png", text: formatHdr(t.hdrFormat) })
            exit for
        end if
    end for
    audio = formatPlayAudio(file)
    if audio <> "" then out.Push({ icon: "lucide-volume-2.png", text: audio })
    languages = []
    seen = {}
    for each t in file.tracks
        name = formatLanguage(t.language)
        if t.kind = "subtitle" and not seen.DoesExist(name)
            seen.AddReplace(name, true)
            languages.Push(name)
        end if
    end for
    if languages.Count() > 0 then out.Push({ icon: "lucide-captions.png", text: languages.Join(", ") })
    return out
end function

' The icon of a watch step: the full dot at 0, the ring with a wedge of what
' is left from 5 to 95, the empty ring at 100. A step off the grid of fives
' takes the next one up.
function formatWatchIcon(watchStep as integer) as string
    icons = [
        "lucide-circle-filled.png", "lucide-circle-wedge-5.png", "lucide-circle-wedge-10.png", "lucide-circle-wedge-15.png"
        "lucide-circle-wedge-20.png", "lucide-circle-wedge-25.png", "lucide-circle-wedge-30.png", "lucide-circle-wedge-35.png"
        "lucide-circle-wedge-40.png", "lucide-circle-wedge-45.png", "lucide-circle-wedge-50.png", "lucide-circle-wedge-55.png"
        "lucide-circle-wedge-60.png", "lucide-circle-wedge-65.png", "lucide-circle-wedge-70.png", "lucide-circle-wedge-75.png"
        "lucide-circle-wedge-80.png", "lucide-circle-wedge-85.png", "lucide-circle-wedge-90.png", "lucide-circle-wedge-95.png"
        "lucide-circle-52.png"
    ]
    return icons[(watchStep + 4) \ 5]
end function

' The mark a tile or row draws for a watch step: none once watched, nor for
' -1, which marks nothing.
function formatWatchMark(watchStep as integer) as string
    if watchStep < 0 or watchStep >= 100 then return ""
    return formatWatchIcon(watchStep)
end function
