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

function formatYear(item as object) as string
    if item.metadata <> invalid and item.metadata.releaseDate <> invalid then return Left(item.metadata.releaseDate, 4)
    if item.parsedYear <> invalid then return item.parsedYear.ToStr()
    return ""
end function

function formatDate(iso as dynamic) as string
    if iso = invalid or Len(iso) < 10 then return ""
    months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    month = Val(Mid(iso, 6, 2))
    if month < 1 or month > 12 then return ""
    return months[month - 1] + " " + Val(Mid(iso, 9, 2)).ToStr() + ", " + Left(iso, 4)
end function

' ISO 639-2 codes as ffprobe reports them, B and T forms both.
function formatLanguage(code as dynamic) as string
    if code = invalid or code = "" or code = "und" then return "Unknown"
    names = { eng: "English", spa: "Spanish", fre: "French", fra: "French", ger: "German", deu: "German", ita: "Italian", por: "Portuguese", jpn: "Japanese", kor: "Korean", chi: "Chinese", zho: "Chinese", dut: "Dutch", nld: "Dutch", swe: "Swedish", nor: "Norwegian", dan: "Danish", fin: "Finnish", pol: "Polish", rus: "Russian", hin: "Hindi", ara: "Arabic" }
    name = names[LCase(code)]
    if name = invalid then return UCase(code)
    return name
end function

function formatCodec(codec as dynamic) as string
    if codec = invalid then return ""
    name = { h264: "H.264", hevc: "HEVC", av1: "AV1", vp9: "VP9", aac: "AAC", ac3: "Dolby Digital", eac3: "Dolby Digital Plus", truehd: "Dolby TrueHD", dts: "DTS", flac: "FLAC", opus: "Opus", mp3: "MP3" }[codec]
    if name = invalid then return UCase(codec)
    return name
end function

' English · Dolby Atmos 7.1: the track's title when it has one, else its
' codec and channels. A track with no language is only that title, or its
' channels (Stereo), or its codec.
function formatAudio(track as object) as string
    language = formatAudioLanguage(track.language)
    detail = track.title
    channels = { "1": "Mono", "2": "Stereo", "6": "5.1", "8": "7.1" }[apiText(track.channels)]
    if detail = invalid or detail = ""
        detail = formatCodec(track.codec)
        if channels <> invalid
            if language = "" then detail = channels else detail = detail + " " + channels
        end if
    end if
    return formatParts([language, detail])
end function

' The language's name, or "" when the track has none.
function formatAudioLanguage(code as dynamic) as string
    if code = invalid or code = "" or code = "und" then return ""
    return formatLanguage(code)
end function

function formatSubtitle(track as object) as string
    name = formatLanguage(track.language)
    if track.title <> invalid and Instr(1, UCase(track.title), "SDH") > 0 then name = name + " SDH"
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
' default. Atmos only when the track's title or profile says so.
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
    language = formatAudioLanguage(chosen.language)
    layout = ""
    if chosen.channelLayout <> invalid
        layout = chosen.channelLayout
    else if chosen.channels <> invalid
        named = { "1": "Mono", "2": "Stereo", "6": "5.1", "8": "7.1" }[chosen.channels.ToStr()]
        if named <> invalid then layout = named
    end if
    atmos = ""
    described = ""
    if chosen.title <> invalid then described = described + " " + chosen.title
    if chosen.profile <> invalid then described = described + " " + chosen.profile
    if Instr(1, UCase(described), "ATMOS") > 0 then atmos = "Atmos"
    return formatParts([language, layout, atmos])
end function

' Sub-line 2, what Play will use, as [{ icon, text }] in the order screen,
' sun, speaker, subtitles with the missing ones left out.
function formatFormatLine(file as dynamic) as object
    out = []
    if file = invalid then return out
    for each t in file.tracks
        if t.kind = "video"
            out.Push({ icon: "lucide-monitor.png", text: formatPlayResolution(t.width, t.height) })
            if t.hdrFormat <> invalid then out.Push({ icon: "lucide-sun.png", text: formatHdr(t.hdrFormat) })
            exit for
        end if
    end for
    audio = formatPlayAudio(file)
    if audio <> "" then out.Push({ icon: "lucide-volume-2.png", text: audio })
    subs = formatSubtitles(file.tracks)
    if subs <> "" then out.Push({ icon: "lucide-captions.png", text: subs })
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
